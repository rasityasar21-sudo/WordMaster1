import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../models/grammar_lesson.dart';
import '../../../learning_engine.dart';
import '../../../progress_repository.dart';

/// A mixed practice session that stores topic accuracy without awarding XP.
class GrammarMixedPracticeScreen extends StatefulWidget {
  const GrammarMixedPracticeScreen({
    super.key,
    required this.level,
    required this.items,
    required this.repository,
  });

  final String level;
  final List<GrammarPracticeItem> items;
  final ProgressRepository repository;

  @override
  State<GrammarMixedPracticeScreen> createState() =>
      _GrammarMixedPracticeScreenState();
}

class _GrammarMixedPracticeScreenState extends State<GrammarMixedPracticeScreen>
    with WidgetsBindingObserver {
  int _index = 0;
  int _correct = 0;
  int _originalItemCount = 0;
  bool _isRetryRound = false;
  late List<GrammarPracticeItem> _sessionItems;
  final List<GrammarPracticeItem> _incorrectItems = [];
  final List<String> _retryQuestionIds = [];
  int? _selected;
  bool _finished = false;
  bool _saving = false;
  String? _saveError;
  late String _sessionId;
  bool _loadingCheckpoint = true;
  Future<void> _checkpointWriteQueue = Future<void>.value();
  int _checkpointRevision = 0;
  String get _checkpointKey => 'wordmaster.grammar_mixed.v1.${widget.level}.${widget.items.map(_questionKey).join('|')}';
  final Map<String, int> _topicCorrect = {};
  final Map<String, int> _topicTotal = {};

  GrammarPracticeItem get _item => _sessionItems[_index];
  String _questionKey(GrammarPracticeItem item) => '${item.lessonId}::${item.question.prompt}';
  bool get _answered => _selected != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sessionItems = List.of(widget.items);
    _originalItemCount = widget.items.length;
    _sessionId = 'grammar-mixed-${DateTime.now().microsecondsSinceEpoch}';
    _restoreCheckpoint();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _saveCheckpoint();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _saveCheckpoint();
    super.dispose();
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
          final questionIds = data['questionIds'];
          final index = data['index'];
          final selected = data['selected'];
          final retry = data['isRetryRound'];
          final sessionId = data['sessionId'];
          final correct = data['correct'];
          final incorrectIds = data['incorrectQuestionIds'];
          final topicCorrect = data['topicCorrect'];
          final topicTotal = data['topicTotal'];
          final expectedIds = widget.items.map(_questionKey).toList();
          if (data['version'] != 1 || questionIds is! List ||
              questionIds.any((id) => id is! String) ||
              jsonEncode(questionIds) != jsonEncode(expectedIds) ||
              index is! int || index < 0 ||
              selected != null && selected is! int ||
              selected is int && selected < 0 ||
              retry is! bool || sessionId is! String || sessionId.isEmpty ||
              correct is! int || correct < 0 || correct > widget.items.length ||
              incorrectIds is! List || incorrectIds.any((id) => id is! String || !expectedIds.contains(id)) ||
              topicCorrect is! Map || topicTotal is! Map) {
            throw const FormatException('Checkpoint fields are inconsistent.');
          }
          final restoredCorrect = Map<String, int>.from(topicCorrect);
          final restoredTotal = Map<String, int>.from(topicTotal);
          if (restoredCorrect.entries.any((entry) => entry.value < 0 || entry.value > (restoredTotal[entry.key] ?? 0)) ||
              restoredTotal.entries.any((entry) => entry.value < 0 || !widget.items.any((item) => item.lessonId == entry.key))) {
            throw const FormatException('Invalid topic statistics.');
          }
          final retryIds = data['retryQuestionIds'];
          if (retryIds is! List || retryIds.any((id) => id is! String || !expectedIds.contains(id))) {
            throw const FormatException('Invalid retry question IDs.');
          }
          final incorrect = List<String>.from(incorrectIds);
          final byId = {for (final item in widget.items) _questionKey(item): item};
          final retryItems = List<String>.from(retryIds).map((id) => byId[id]!).toList();
          final activeItems = retry ? retryItems : widget.items;
          if (retry && retryItems.isEmpty || index >= activeItems.length ||
              selected is int && selected >= activeItems[index].question.options.length) {
            throw const FormatException('Invalid retry checkpoint.');
          }
          _sessionId = sessionId;
          _index = index;
          _selected = selected as int?;
          _isRetryRound = retry;
          _correct = correct;
          _topicCorrect.addAll(restoredCorrect);
          _topicTotal.addAll(restoredTotal);
          _incorrectItems.addAll(retry ? <GrammarPracticeItem>[] : incorrect.map((id) => byId[id]!));
          _retryQuestionIds.addAll(retryIds.cast<String>());
          if (retry) _sessionItems = retryItems;
          final currentQuestion = _sessionItems[index].question;
          if (_selected != null && _selected! >= currentQuestion.options.length) {
            throw const FormatException('Selected answer is outside current question options.');
          }
        } catch (_) {
          await preferences.remove(_checkpointKey);
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Önceki gramer sınavı yüklenemedi. Yeni sınav başlatıldı.')),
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
      'questionIds': widget.items.map(_questionKey).toList(),
      'index': _index,
      'selected': _selected,
      'isRetryRound': _isRetryRound,
      'sessionId': _sessionId,
      'correct': _correct,
      'incorrectQuestionIds': _incorrectItems.map(_questionKey).toList(),
      'retryQuestionIds': _retryQuestionIds,
      'topicCorrect': _topicCorrect,
      'topicTotal': _topicTotal,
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

  void _answer(int index) {
    if (_answered) return;
    setState(() {
      _selected = index;
      if (!_isRetryRound) {
        final lessonId = _item.lessonId;
        _topicTotal[lessonId] = (_topicTotal[lessonId] ?? 0) + 1;
        if (index == _item.question.correctIndex) {
          _correct++;
          _topicCorrect[lessonId] = (_topicCorrect[lessonId] ?? 0) + 1;
        } else {
          _incorrectItems.add(_item);
        }
      }
    });
    _saveCheckpoint();
  }

  Future<void> _finish() async {
    if (_saving || _finished) return;
    setState(() { _saving = true; _saveError = null; });
    try {
      await _checkpointWriteQueue;
      for (final entry in _topicTotal.entries) {
        await widget.repository.recordLearningResult(
          sessionId: '$_sessionId-${entry.key}',
          activity: LearningActivityType.grammarMixedPractice,
          itemsCompleted: entry.value,
          correctAnswers: _topicCorrect[entry.key] ?? 0,
          completedAt: DateTime.now(),
          grammarTopicId: entry.key,
        );
      }
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove(_checkpointKey);
      if (!mounted) return;
      setState(() { _finished = true; _saving = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _saving = false; _saveError = 'Sonuçlar kaydedilemedi. Tekrar deneyebilirsin.'; });
    }
  }

  void _next() {
    if (!_answered) return;
    if (_index + 1 < _sessionItems.length) {
      setState(() {
        _index++;
        _selected = null;
      });
      _saveCheckpoint();
      return;
    }
    if (!_isRetryRound && _incorrectItems.isNotEmpty) {
      setState(() {
        _sessionItems = List.of(_incorrectItems);
        _retryQuestionIds
          ..clear()
          ..addAll(_sessionItems.map(_questionKey));
        _incorrectItems.clear();
        _index = 0;
        _selected = null;
        _isRetryRound = true;
      });
      _saveCheckpoint();
      return;
    }
    _finish();
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingCheckpoint) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (widget.items.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(_isRetryRound ? 'Hata tekrarı' : 'Karma gramer sınavı')),
        body: const Center(child: Text('Bu seviyede açık soru bulunmuyor.')),
      );
    }
    if (_finished) {
      final sessionResult = PracticeSessionResult(
        totalItems: _originalItemCount,
        correctAnswers: _correct,
      );
      final percent = sessionResult.accuracyPercent;
      return Scaffold(
        appBar: AppBar(title: const Text('Sınav sonucu')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.assessment_outlined, size: 58),
                const SizedBox(height: 16),
                Text('$percent%', style: Theme.of(context).textTheme.displaySmall),
                Text(' $_correct / $_originalItemCount doğru cevap'),
                const SizedBox(height: 18),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Konu bazında sonuçlar',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          )),
                ),
                const SizedBox(height: 8),
                ..._topicTotal.entries.map((entry) {
                  final lesson = widget.items.firstWhere(
                    (item) => item.lessonId == entry.key,
                  );
                  final correct = _topicCorrect[entry.key] ?? 0;
                  final ratio = correct / entry.value;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text(lesson.lessonTitle,
                                  style: const TextStyle(fontWeight: FontWeight.w700))),
                              Text('$correct / ${entry.value}'),
                            ],
                          ),
                          const SizedBox(height: 7),
                          LinearProgressIndicator(value: ratio),
                          const SizedBox(height: 4),
                          Text(ratio >= 0.8
                              ? 'İyi düzey'
                              : ratio >= 0.5
                                  ? 'Biraz daha tekrar gerekli'
                                  : 'Bu konuyu yeniden çalış',
                              style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 8),
                const Text('Konu başarıların ilerlemene kaydedildi. Bu çalışma XP veya ders tamamlama kaydı oluşturmaz.'),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Müfredata dön'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final question = _item.question;
    return Scaffold(
      appBar: AppBar(title: const Text('Karma gramer sınavı')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('${widget.level} • ${_item.lessonTitle}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w700,
              )),
          const SizedBox(height: 12),
          if (_isRetryRound)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('HATA TEKRARI • İlk turda yanlış cevaplanan sorular'),
            ),
          Text('Soru ${_index + 1} / ${_sessionItems.length}',
              style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: (_index + (_answered ? 1 : 0)) / _sessionItems.length,
          ),
          const SizedBox(height: 22),
          Text(question.prompt,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  )),
          const SizedBox(height: 14),
          ...List.generate(question.options.length, (index) {
            final correct = index == question.correctIndex;
            final selected = index == _selected;
            return Card(
              color: !_answered
                  ? null
                  : correct
                      ? Theme.of(context).colorScheme.tertiaryContainer
                      : selected
                          ? Theme.of(context).colorScheme.errorContainer
                          : null,
              child: ListTile(
                title: Text(question.options[index]),
                trailing: !_answered
                    ? null
                    : correct
                        ? const Icon(Icons.check_circle_outline)
                        : selected
                            ? const Icon(Icons.close)
                            : null,
                onTap: () => _answer(index),
              ),
            );
          }),
          if (_answered) ...[
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  '${_selected == question.correctIndex ? 'Doğru!' : 'Doğru cevap: ${question.options[question.correctIndex]}'}\n${question.explanation}',
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (_saveError != null) ...[
            const SizedBox(height: 8),
            Text(_saveError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          FilledButton(
            onPressed: _answered && !_saving ? _next : null,
            child: Text(_saving
                ? 'Kaydediliyor...'
                : !_isRetryRound && _index + 1 == _sessionItems.length && _incorrectItems.isNotEmpty
                    ? 'Yanlışları tekrar et'
                    : _index + 1 == _sessionItems.length
                        ? 'Sonucu kaydet ve bitir'
                        : 'Sonraki soru'),
          ),
        ],
      ),
    );
  }
}
