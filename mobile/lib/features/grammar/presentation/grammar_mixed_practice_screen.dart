import 'package:flutter/material.dart';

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

class _GrammarMixedPracticeScreenState extends State<GrammarMixedPracticeScreen> {
  int _index = 0;
  int _correct = 0;
  int _originalItemCount = 0;
  bool _isRetryRound = false;
  late List<GrammarPracticeItem> _sessionItems;
  final List<GrammarPracticeItem> _incorrectItems = [];
  int? _selected;
  bool _finished = false;
  bool _saving = false;
  String? _saveError;
  late final String _sessionId = 'grammar-mixed-${DateTime.now().microsecondsSinceEpoch}';
  final Map<String, int> _topicCorrect = {};
  final Map<String, int> _topicTotal = {};

  GrammarPracticeItem get _item => _sessionItems[_index];
  bool get _answered => _selected != null;

  @override
  void initState() {
    super.initState();
    _sessionItems = List.of(widget.items);
    _originalItemCount = widget.items.length;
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
  }

  Future<void> _finish() async {
    if (_saving || _finished) return;
    setState(() { _saving = true; _saveError = null; });
    try {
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
      return;
    }
    if (!_isRetryRound && _incorrectItems.isNotEmpty) {
      setState(() {
        _sessionItems = List.of(_incorrectItems);
        _incorrectItems.clear();
        _index = 0;
        _selected = null;
        _isRetryRound = true;
      });
      return;
    }
    _finish();
  }

  @override
  Widget build(BuildContext context) {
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
