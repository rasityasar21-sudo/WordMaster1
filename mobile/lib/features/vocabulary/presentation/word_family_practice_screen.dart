import 'package:flutter/material.dart';

import '../../../learning_engine.dart';
import '../../../models/study_content.dart';
import '../../../progress_repository.dart';

class WordFamilyPracticeScreen extends StatefulWidget {
  const WordFamilyPracticeScreen({
    super.key,
    required this.words,
    required this.repository,
    required this.activityId,
  });

  final List<StudyWord> words;
  final ProgressRepository repository;
  final String activityId;

  @override
  State<WordFamilyPracticeScreen> createState() =>
      _WordFamilyPracticeScreenState();
}

class _WordFamilyPracticeScreenState extends State<WordFamilyPracticeScreen> {
  late final List<WordFamilyExercise> _exercises;
  int _index = 0;
  int _correct = 0;
  int _earnedXp = 0;
  int _totalXp = 0;
  String? _selected;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _exercises = WordFamilyExercisePlanner.build(words: widget.words);
  }

  bool get _complete => _index >= _exercises.length;

  void _select(String choice) {
    if (_selected != null) return;
    setState(() {
      _selected = choice;
      if (choice == _exercises[_index].answer) _correct++;
    });
  }

  Future<void> _next() async {
    if (_isSaving) return;
    if (_index < _exercises.length - 1) {
      setState(() {
        _index++;
        _selected = null;
      });
      return;
    }

    setState(() => _isSaving = true);
    try {
      final completion = await widget.repository.completeActivity(
        activity: LearningActivityType.wordFamilyPractice,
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
        const SnackBar(
          content: Text('İlerleme kaydedilemedi. Tekrar deneyebilirsin.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Kelime ailesi çalışması')),
      body: _exercises.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Bu kelimeler için yeterli sayıda kelime ailesi verisi bulunamadı.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : _complete
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.account_tree_outlined, size: 56),
                        const SizedBox(height: 16),
                        Text('Çalışma tamamlandı',
                            style: theme.textTheme.headlineSmall),
                        const SizedBox(height: 8),
                        Text(
                          'Doğru cevap: $_correct / ${_exercises.length}',
                          style: theme.textTheme.titleLarge,
                        ),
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
                          '“${_exercises[_index].headword}” kelimesinin ailesinden olan kelimeyi seç.',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 18),
                        for (final choice in _exercises[_index].choices)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: OutlinedButton(
                              onPressed: _selected == null
                                  ? () => _select(choice)
                                  : null,
                              style: OutlinedButton.styleFrom(
                                alignment: Alignment.centerLeft,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 15,
                                ),
                              ),
                              child: Text(choice),
                            ),
                          ),
                        if (_selected != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _selected == _exercises[_index].answer
                                ? 'Doğru! Bu kelime aynı kelime ailesindendir.'
                                : 'Doğru cevap: ${_exercises[_index].answer}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: _selected == _exercises[_index].answer
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.error,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                        const Spacer(),
                        if (_selected != null)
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
