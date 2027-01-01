import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../learning_engine.dart';
import '../../../learning_session_clock.dart';
import '../../../models/writing_content.dart';
import '../../../models/writing_draft_analysis.dart';
import '../../../progress_repository.dart';

class WritingPracticeScreen extends StatefulWidget {
  const WritingPracticeScreen({
    super.key,
    required this.task,
    required this.repository,
  });

  final WritingTask task;
  final ProgressRepository repository;

  @override
  State<WritingPracticeScreen> createState() => _WritingPracticeScreenState();
}

class _WritingPracticeScreenState extends State<WritingPracticeScreen>
    with WidgetsBindingObserver {
  final TextEditingController _controller = TextEditingController();
  final Set<int> _checkedReviewItems = <int>{};
  final StudySessionClock _clock = StudySessionClock();
  late String _sessionId;
  bool _loadingDraft = true;
  Future<void> _draftWriteQueue = Future<void>.value();
  int _draftRevision = 0;

  String get _draftKey => 'wordmaster.writing_draft.v1.${widget.task.id}';
  bool _saving = false;
  bool _finished = false;
  int _xp = 0;
  int _totalXp = 0;

  WritingDraftAnalysis get _draftAnalysis =>
      WritingDraftAnalysis.fromText(_controller.text, level: widget.task.level);

  int get _wordCount => _draftAnalysis.wordCount;

  bool get _meetsTarget =>
      _wordCount >= widget.task.minimumWords && _wordCount <= widget.task.maximumWords;

  @override
  void initState() {
    super.initState();
    _sessionId = 'writing:${widget.task.id}:${DateTime.now().microsecondsSinceEpoch}';
    _controller.addListener(_onTextChanged);
    WidgetsBinding.instance.addObserver(this);
    _clock.start();
    _restoreDraft();
  }

  Future<void> _restoreDraft() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(_draftKey);
      if (!mounted) return;
      if (raw != null) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is! Map) throw const FormatException('Invalid draft.');
          final draft = Map<String, dynamic>.from(decoded);
          final text = draft['text'];
          final sessionId = draft['sessionId'];
          final elapsedSeconds = draft['elapsedSeconds'];
          final checked = draft['checkedReviewItems'];
          if (text is! String || sessionId is! String || sessionId.isEmpty ||
              elapsedSeconds is! int || elapsedSeconds < 0 || elapsedSeconds > 86400 ||
              checked is! List || checked.any((value) => value is! int || value < 0 || value >= widget.task.selfReview.length)) {
            throw const FormatException('Invalid draft fields.');
          }
          _sessionId = sessionId;
          _controller.value = TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
          );
          _checkedReviewItems.addAll(checked.cast<int>());
          _clock.pause();
          _clock.restoreElapsed(Duration(seconds: elapsedSeconds));
          _clock.resume();
        } catch (_) {
          await preferences.remove(_draftKey);
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Önceki taslak yüklenemedi. Yeni taslak başlatıldı.')),
        );
      }
    }
    if (!mounted) return;
    setState(() => _loadingDraft = false);
  }

  void _onTextChanged() {
    if (!mounted) return;
    setState(() {});
    if (!_loadingDraft && !_finished) _saveDraft();
  }

  Future<void> _saveDraft() {
    if (_loadingDraft || _finished || !mounted) return Future<void>.value();
    final revision = ++_draftRevision;
    final encoded = jsonEncode({
      'sessionId': _sessionId,
      'text': _controller.text,
      'checkedReviewItems': _checkedReviewItems.toList()..sort(),
      'elapsedSeconds': _clock.elapsed.inSeconds.clamp(0, 86400),
    });
    final write = _draftWriteQueue.then((_) async {
      if (revision != _draftRevision) return;
      final preferences = await SharedPreferences.getInstance();
      if (revision != _draftRevision) return;
      await preferences.setString(_draftKey, encoded);
    });
    _draftWriteQueue = write.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return write.catchError((Object _) {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _clock.resume();
    } else {
      _clock.pause();
      _saveDraft();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock.pause();
    _saveDraft();
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _complete() async {
    if (_saving || _finished || !_meetsTarget) return;
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      await widget.repository.recordLearningResult(
        sessionId: _sessionId,
        activity: LearningActivityType.writingPractice,
        itemsCompleted: _wordCount,
        correctAnswers: _checkedReviewItems.length,
        completedAt: now,
      );
      await widget.repository.recordStudyDuration(
        sessionId: _sessionId,
        duration: _clock.elapsed,
        completedAt: now,
      );
      final completion = await widget.repository.completeActivity(
        activity: LearningActivityType.writingPractice,
        activityId: widget.task.id,
        completedAt: now,
      );
      await _draftWriteQueue;
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove(_draftKey);
      if (!mounted) return;
      setState(() {
        _xp = completion.xpAwarded;
        _totalXp = completion.progress.totalXp;
        _saving = false;
        _finished = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Yazma çalışması kaydedilemedi. Tekrar dene.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingDraft) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_finished) {
      return Scaffold(
        appBar: AppBar(title: const Text('Yazma çalışması tamamlandı')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.edit_note_outlined, size: 60),
                const SizedBox(height: 14),
                const Text('Metnini tamamladın!', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                Text('$_wordCount kelime yazdın.'),
                Text('Kontrol listesinde ${_checkedReviewItems.length} / ${widget.task.selfReview.length} maddeyi işaretledin.'),
                const SizedBox(height: 8),
                Text('+$_xp XP • Toplam $_totalXp XP'),
                const SizedBox(height: 20),
                FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Geri dön')),
              ],
            ),
          ),
        ),
      );
    }

    final countColor = _wordCount == 0
        ? Theme.of(context).colorScheme.onSurfaceVariant
        : _meetsTarget
            ? Colors.green
            : Theme.of(context).colorScheme.error;
    return Scaffold(
      appBar: AppBar(title: Text(widget.task.title)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('${widget.task.level} • WRITING', style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
          )),
          const SizedBox(height: 12),
          Text(widget.task.instruction, style: const TextStyle(fontSize: 16, height: 1.5)),
          const SizedBox(height: 12),
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Yazma görevi', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(widget.task.prompt),
                const SizedBox(height: 8),
                Text('Hedef: ${widget.task.minimumWords}–${widget.task.maximumWords} kelime'),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Metin planı', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          ...widget.task.outline.asMap().entries.map((entry) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${entry.key + 1}. ', style: const TextStyle(fontWeight: FontWeight.w700)),
              Expanded(child: Text(entry.value)),
            ]),
          )),
          if (widget.task.usefulPhrases.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text('İşine yarayabilecek ifadeler', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: widget.task.usefulPhrases.map(
              (phrase) => Chip(label: Text(phrase)),
            ).toList()),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            minLines: 9,
            maxLines: 16,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
              labelText: 'İngilizce metnini buraya yaz',
              hintText: 'Start writing here...',
            ),
          ),
          const SizedBox(height: 12),
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Metin analizi', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 14,
                    runSpacing: 8,
                    children: [
                      Text('Cümle: ${_draftAnalysis.sentenceCount}'),
                      Text('Ort. kelime/cümle: ${_draftAnalysis.averageWordsPerSentence.toStringAsFixed(1)}'),
                      Text('Paragraf: ${_draftAnalysis.paragraphCount}'),
                      Text('Farklı kelime: ${_draftAnalysis.uniqueWordCount}'),
                      Text('Bağlayıcı kullanımı: ${_draftAnalysis.linkingWordCount}'),
                      Text('Kelime çeşitliliği: ${(_draftAnalysis.lexicalVariety * 100).round()}%'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ..._draftAnalysis.suggestions.map((suggestion) => Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('• $suggestion'),
                  )),
                  const SizedBox(height: 6),
                  Text(
                    'Bu göstergeler metnin yapısını inceler; dil bilgisi puanı veya otomatik not değildir.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text('Kendi metnini kontrol et', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text('Her maddeyi metnini gözden geçirdikten sonra işaretle. Bu liste otomatik not vermez.'),
          const SizedBox(height: 8),
          ...widget.task.selfReview.asMap().entries.map((entry) => CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _checkedReviewItems.contains(entry.key),
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(entry.value),
            onChanged: (checked) {
              setState(() {
                if (checked == true) {
                  _checkedReviewItems.add(entry.key);
                } else {
                  _checkedReviewItems.remove(entry.key);
                }
              });
              _saveDraft();
            },
          )),
          const SizedBox(height: 12),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Kelime: $_wordCount / ${widget.task.minimumWords}–${widget.task.maximumWords}',
                  style: TextStyle(color: countColor, fontWeight: FontWeight.w700),
                ),
                if (_wordCount > widget.task.maximumWords)
                  const Text('Hedefi aştın', style: TextStyle(color: Colors.orange)),
              ],
            ),
            if (!_meetsTarget)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _wordCount < widget.task.minimumWords
                      ? 'Tamamlamak için en az ${widget.task.minimumWords} kelime yazmalısın.'
                      : 'En fazla ${widget.task.maximumWords} kelime yazmalısın.',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saving || !_meetsTarget ? null : _complete,
                icon: const Icon(Icons.check_circle_outline),
                label: Text(_saving ? 'Kaydediliyor...' : 'Metni tamamla'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
