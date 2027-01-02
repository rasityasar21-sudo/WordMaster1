import 'package:flutter/material.dart';

import '../../../learning_engine.dart';
import '../../../models/study_content.dart';
import '../../../progress_repository.dart';

/// Active recall: the learner types the English word for a meaning. Every
/// answer feeds the shared spaced-repetition schedule.
class TypedRecallPracticeScreen extends StatefulWidget {
  const TypedRecallPracticeScreen({
    super.key,
    required this.words,
    required this.repository,
    this.limit = 10,
  });

  final List<StudyWord> words;
  final ProgressRepository repository;
  final int limit;

  @override
  State<TypedRecallPracticeScreen> createState() =>
      _TypedRecallPracticeScreenState();
}

class _RecallItem {
  const _RecallItem(this.word, this.reviewId, this.meaning);

  final StudyWord word;
  final String reviewId;
  final String meaning;
}

class _TypedRecallPracticeScreenState extends State<TypedRecallPracticeScreen> {
  final _controller = TextEditingController();
  final _sessionId = 'typed-recall-${DateTime.now().microsecondsSinceEpoch}';
  List<_RecallItem>? _items;
  Map<String, WordReviewState> _states = {};
  int _index = 0;
  int _correct = 0;
  bool? _lastCorrect;
  bool _saving = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final progress = await widget.repository.load();
    if (!mounted) return;
    final now = DateTime.now();
    final all = [
      for (final word in widget.words)
        if (word.senses.isEmpty)
          _RecallItem(word, word.id, word.meaning)
        else
          for (final sense in word.senses)
            _RecallItem(word, sense.id, sense.meaning),
    ];
    // Due reviews first, then new words, then words scheduled for later.
    int rank(_RecallItem item) {
      final state = progress.reviewStates[item.reviewId];
      if (state == null) return 1;
      return state.isDueAt(now) ? 0 : 2;
    }

    final items = [
      for (var wanted = 0; wanted < 3; wanted++)
        ...all.where((item) => rank(item) == wanted),
    ].take(widget.limit).toList();
    setState(() {
      _states = Map.of(progress.reviewStates);
      _items = items;
    });
  }

  Future<void> _check() async {
    final items = _items!;
    if (_saving || _lastCorrect != null || _controller.text.trim().isEmpty) {
      return;
    }
    final item = items[_index];
    final correct = PracticeAnswerEvaluator.text(
      answer: _controller.text,
      acceptedAnswers: [item.word.word],
    );
    setState(() => _saving = true);
    try {
      final next = (_states[item.reviewId] ??
              WordReviewState(wordId: item.reviewId))
          .review(correct ? ReviewRating.good : ReviewRating.again,
              DateTime.now());
      await widget.repository.saveWordReview(next);
      _states[item.reviewId] = next;
      if (!mounted) return;
      setState(() {
        if (correct) _correct++;
        _lastCorrect = correct;
        _saving = false;
      });
    } catch (_) {
      _showSaveError();
    }
  }

  Future<void> _next() async {
    if (_saving) return;
    if (_index + 1 < _items!.length) {
      setState(() {
        _index++;
        _lastCorrect = null;
        _controller.clear();
      });
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.repository.recordLearningResult(
        sessionId: _sessionId,
        activity: LearningActivityType.vocabularyReview,
        itemsCompleted: _items!.length,
        correctAnswers: _correct,
        completedAt: DateTime.now(),
      );
      if (!mounted) return;
      setState(() {
        _finished = true;
        _saving = false;
      });
    } catch (_) {
      _showSaveError();
    }
  }

  void _showSaveError() {
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('İlerleme kaydedilemedi. Tekrar dene.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(title: const Text('Yazarak hatırlama')),
      body: items == null
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
              ? const Center(child: Text('Çalışılacak kelime yok.'))
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: _finished ? _summary(items) : _exercise(items),
                ),
    );
  }

  List<Widget> _summary(List<_RecallItem> items) => [
        Text('$_correct / ${items.length} doğru',
            style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        const Text('Yanlış yazdıkların yakında tekrar karşına çıkacak.'),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Kütüphaneye dön'),
        ),
      ];

  List<Widget> _exercise(List<_RecallItem> items) {
    final item = items[_index];
    return [
      Text('${_index + 1} / ${items.length}'),
      const SizedBox(height: 16),
      Text(item.meaning, style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 4),
      Text('${item.word.partOfSpeech} • ilk harf: '
          '${item.word.word.substring(0, 1)}'),
      const SizedBox(height: 16),
      TextField(
        controller: _controller,
        enabled: _lastCorrect == null,
        autocorrect: false,
        enableSuggestions: false,
        decoration: const InputDecoration(
          labelText: 'İngilizce kelime',
          border: OutlineInputBorder(),
        ),
        onSubmitted: (_) => _check(),
      ),
      const SizedBox(height: 12),
      if (_lastCorrect == null)
        FilledButton(
          onPressed: _saving ? null : _check,
          child: const Text('Kontrol et'),
        )
      else ...[
        Text(_lastCorrect! ? 'Doğru!' : 'Doğru cevap: ${item.word.word}'),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _saving ? null : _next,
          child: Text(_index + 1 < items.length ? 'Sonraki' : 'Bitir'),
        ),
      ],
    ];
  }
}
