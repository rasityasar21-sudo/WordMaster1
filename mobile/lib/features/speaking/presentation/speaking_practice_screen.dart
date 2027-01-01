import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/speaking_audio_service.dart';
import 'speaking_audio_controls.dart';

import '../../../learning_engine.dart';
import '../../../learning_session_clock.dart';
import '../../../models/speaking_content.dart';
import '../../../progress_repository.dart';

class SpeakingPracticeScreen extends StatefulWidget {
  const SpeakingPracticeScreen({
    super.key,
    required this.prompts,
    required this.repository,
    this.speakingAudioService,
  });

  final List<SpeakingPrompt> prompts;
  final ProgressRepository repository;
  final SpeakingAudioService? speakingAudioService;

  @override
  State<SpeakingPracticeScreen> createState() => _SpeakingPracticeScreenState();
}

class _SpeakingPracticeScreenState extends State<SpeakingPracticeScreen>
    with WidgetsBindingObserver {
  int _index = 0;
  bool _saving = false;
  bool _finished = false;
  bool _spokeCurrentPrompt = false;
  int _xp = 0;
  int _totalXp = 0;
  late String _sessionId;
  bool _loadingCheckpoint = true;
  Future<void> _checkpointWriteQueue = Future<void>.value();
  int _checkpointRevision = 0;
  final StudySessionClock _clock = StudySessionClock();

  String get _checkpointKey => 'wordmaster.speaking_checkpoint.v1.${widget.prompts.map((prompt) => prompt.id).join('|')}';

  SpeakingPrompt get _prompt => widget.prompts[_index];

  @override
  void initState() {
    super.initState();
    _sessionId = 'speaking:${DateTime.now().microsecondsSinceEpoch}';
    WidgetsBinding.instance.addObserver(this);
    _clock.start();
    _restoreCheckpoint();
  }

  Future<void> _restoreCheckpoint() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(_checkpointKey);
      if (!mounted) return;
      if (raw != null) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is! Map) throw const FormatException('Invalid checkpoint.');
          final data = Map<String, dynamic>.from(decoded);
          final promptIds = data['promptIds'];
          final index = data['index'];
          final spoke = data['spokeCurrentPrompt'];
          final sessionId = data['sessionId'];
          final elapsedSeconds = data['elapsedSeconds'];
          final expectedIds = widget.prompts.map((prompt) => prompt.id).toList();
          if (data['version'] != 1 || promptIds is! List ||
              promptIds.length != expectedIds.length ||
              promptIds.any((id) => id is! String) ||
              jsonEncode(promptIds) != jsonEncode(expectedIds) ||
              index is! int || index < 0 || index >= widget.prompts.length ||
              spoke is! bool || sessionId is! String || sessionId.isEmpty ||
              elapsedSeconds is! int || elapsedSeconds < 0 || elapsedSeconds > 86400) {
            throw const FormatException('Checkpoint fields are inconsistent.');
          }
          _sessionId = sessionId;
          _index = index;
          _spokeCurrentPrompt = spoke;
          _clock.pause();
          _clock.restoreElapsed(Duration(seconds: elapsedSeconds));
          _clock.resume();
        } catch (_) {
          await preferences.remove(_checkpointKey);
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Önceki konuşma oturumu yüklenemedi. Yeni oturum başlatıldı.')),
        );
      }
    }
    if (!mounted) return;
    setState(() => _loadingCheckpoint = false);
  }

  Future<void> _saveCheckpoint() {
    if (_loadingCheckpoint || _finished) return Future<void>.value();
    final revision = ++_checkpointRevision;
    final encoded = jsonEncode({
      'version': 1,
      'promptIds': widget.prompts.map((prompt) => prompt.id).toList(),
      'index': _index,
      'spokeCurrentPrompt': _spokeCurrentPrompt,
      'sessionId': _sessionId,
      'elapsedSeconds': _clock.elapsed.inSeconds.clamp(0, 86400),
    });
    final write = _checkpointWriteQueue.then((_) async {
      if (revision != _checkpointRevision) return;
      final preferences = await SharedPreferences.getInstance();
      if (revision != _checkpointRevision) return;
      await preferences.setString(_checkpointKey, encoded);
    });
    _checkpointWriteQueue = write.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return write.catchError((Object _) {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _clock.resume();
    } else {
      _clock.pause();
      _saveCheckpoint();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock.pause();
    _saveCheckpoint();
    super.dispose();
  }

  Future<void> _next() async {
    if (_saving) return;
    if (_index + 1 < widget.prompts.length) {
      setState(() {
        _index++;
        _spokeCurrentPrompt = false;
      });
      _saveCheckpoint();
      return;
    }
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      await widget.repository.recordLearningResult(
        sessionId: _sessionId,
        activity: LearningActivityType.speakingPractice,
        itemsCompleted: widget.prompts.length,
        correctAnswers: 0,
        completedAt: now,
      );
      await widget.repository.recordStudyDuration(
        sessionId: _sessionId,
        duration: _clock.elapsed,
        completedAt: now,
      );
      final completion = await widget.repository.completeActivity(
        activity: LearningActivityType.speakingPractice,
        activityId: _sessionId,
        completedAt: now,
      );
      await _checkpointWriteQueue;
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove(_checkpointKey);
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
        const SnackBar(
          content: Text('Konuşma çalışması kaydedilemedi. Tekrar dene.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingCheckpoint) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_finished) {
      return Scaffold(
        appBar: AppBar(title: const Text('Konuşma çalışması tamamlandı')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.workspace_premium_outlined, size: 62),
                const SizedBox(height: 14),
                const Text(
                  'Konuşma pratiğini tamamladın!',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text('+$_xp XP • Toplam $_totalXp XP'),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Ana ekrana dön'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Speaking practice')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            '${_prompt.level} • KONUŞMA',
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(value: (_index + 1) / widget.prompts.length),
          const SizedBox(height: 8),
          Text('KONU ${_index + 1} / ${widget.prompts.length}'),
          const SizedBox(height: 12),
          Text(
            _prompt.title,
            style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(_prompt.instruction, style: const TextStyle(fontSize: 16)),
          const SizedBox(height: 18),
          const Text(
            'Cevaplarken değinebileceğin sorular',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ..._prompt.questions.map(
            (question) => Card(
              elevation: 0,
              child: ListTile(
                leading: const Icon(Icons.chat_bubble_outline),
                title: Text(question),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'İşine yarayabilecek kalıplar',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: _prompt.usefulPhrases
                    .map((phrase) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Text('• $phrase'),
                        ))
                    .toList(),
              ),
            ),
          ),
          if (_prompt.answerTips.isNotEmpty) ...[
            const SizedBox(height: 14),
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Cevap kontrol listesi',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    ..._prompt.answerTips.map((tip) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text('• $tip'),
                        )),
                  ],
                ),
              ),
            ),
          ],
          if (_prompt.sampleAnswer != null) ...[
            const SizedBox(height: 10),
            Card(
              elevation: 0,
              child: ExpansionTile(
                leading: const Icon(Icons.lightbulb_outline),
                title: const Text('Örnek cevap (istersen incele)'),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(_prompt.sampleAnswer!),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          SpeakingAudioControls(
            key: ValueKey(_prompt.id),
            promptId: _prompt.id,
            audioService: widget.speakingAudioService,
          ),
          const SizedBox(height: 14),
          const Card(
            elevation: 0,
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Soruları İngilizce ve sesli cevapla. Her soruya tam '
                'cümlelerle yanıt vermeye çalış. Ses kaydı isteğe bağlıdır; '
                'telaffuz puanlaması bu sürümde bulunmaz.',
              ),
            ),
          ),
          const SizedBox(height: 18),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _spokeCurrentPrompt,
              onChanged: _saving
                  ? null
                  : (value) {
                      setState(() => _spokeCurrentPrompt = value ?? false);
                      _saveCheckpoint();
                    },
              title: const Text('Bu konuyu sesli olarak cevapladım'),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saving || !_spokeCurrentPrompt ? null : _next,
                icon: const Icon(Icons.check_circle_outline),
                label: Text(
                  _saving
                      ? 'Kaydediliyor...'
                      : _index + 1 == widget.prompts.length
                          ? 'Çalışmayı tamamla'
                          : 'Sonraki konu',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
