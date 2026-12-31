import 'package:flutter/material.dart';

import '../../../learning_engine.dart';
import '../../../models/study_content.dart';
import '../../../progress_repository.dart';

/// Retrieval practice for collocations curated in the vocabulary catalogue.
class CollocationPracticeScreen extends StatefulWidget {
  const CollocationPracticeScreen({
    super.key,
    required this.words,
    required this.repository,
    required this.activityId,
  });

  final List<StudyWord> words;
  final ProgressRepository repository;
  final String activityId;

  @override
  State<CollocationPracticeScreen> createState() =>
      _CollocationPracticeScreenState();
}

class _CollocationPracticeScreenState extends State<CollocationPracticeScreen> {
  late final List<CollocationExercise> _exercises;
  int _index = 0;
  int _correct = 0;
  String? _selected;
  bool _isSaving = false;
  int _earnedXp = 0;
  int _totalXp = 0;

  @override
  void initState() {
    super.initState();
    _exercises = CollocationExercisePlanner.build(words: widget.words);
  }

  bool get _isComplete => _index >= _exercises.length;
  bool get _isAnswered => _selected != null;
  CollocationExercise get _current => _exercises[_index];
  bool get _isCorrect => _selected == _current.answer;

  void _select(String choice) {
    if (_isAnswered) return;
    setState(() {
      _selected = choice;
      if (choice == _current.answer) _correct++;
    });
  }

  Future<void> _next() async {
    if (_isSaving) return;
    if (_index == _exercises.length - 1) {
      setState(() => _isSaving = true);
      try {
        final completion = await widget.repository.completeActivity(
          activity: LearningActivityType.collocationPractice,
          activityId: widget.activityId,
          completedAt: DateTime.now(),
        );
        if (!mounted) return;
        setState(() {
          _earnedXp = completion.xpAwarded;
          _totalXp = completion.progress.totalXp;
          _index++;
          _selected = null;
          _isSaving = false;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('İlerleme kaydedilemedi. Tekrar deneyebilirsin.')),
        );
      }
      return;
    }
    setState(() {
      _index++;
      _selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Kelime birliktelikleri')),
      body: _exercises.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Bu kelimeler için yeterli sayıda farklı kelime birlikteliği bulunamadı.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : _isComplete
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.emoji_events_outlined, size: 56),
                        const SizedBox(height: 16),
                        Text('Çalışma tamamlandı',
                            style: theme.textTheme.headlineSmall),
                        const SizedBox(height: 8),
                        Text('Doğru cevap: $_correct / ${_exercises.length}',
                            style: theme.textTheme.titleLarge),
                        const SizedBox(height: 8),
                        Text('Kazanılan XP: +$_earnedXp • Toplam XP: $_totalXp'),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Kelime kütüphanesine dön'),
                        ),
                      ],
                    ),
                  ),
                )
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LinearProgressIndicator(
                          value: (_index + 1) / _exercises.length,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Soru ${_index + 1} / ${_exercises.length}',
                          style: theme.textTheme.labelLarge,
                        ),
                        const SizedBox(height: 28),
                        Text(
                          '“${_current.headword}” kelimesiyle kullanılan doğal ifadeyi seç.',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 18),
                        for (final choice in _current.choices)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: OutlinedButton(
                              onPressed: _isAnswered ? null : () => _select(choice),
                              style: OutlinedButton.styleFrom(
                                alignment: Alignment.centerLeft,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 15,
                                ),
                                side: BorderSide(
                                  color: _isAnswered && choice == _current.answer
                                      ? theme.colorScheme.primary
                                      : theme.colorScheme.outlineVariant,
                                  width: _isAnswered && choice == _current.answer
                                      ? 2
                                      : 1,
                                ),
                              ),
                              child: Text(choice),
                            ),
                          ),
                        if (_isAnswered) ...[
                          const SizedBox(height: 8),
                          Text(
                            _isCorrect
                                ? 'Doğru! Bu ifade kelimeyle birlikte kullanılır.'
                                : 'Doğru cevap: ${_current.answer}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: _isCorrect
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.error,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                        const Spacer(),
                        if (_isAnswered)
                          FilledButton(
                            onPressed: _isSaving ? null : _next,
                            child: _isSaving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : Text(_index == _exercises.length - 1
                                    ? 'Sonuçları gör'
                                    : 'Sonraki soru'),
                          ),
                      ],
                    ),
                  ),
                ),
    );
  }
}
