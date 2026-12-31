import 'package:flutter/material.dart';

import '../../../learning_engine.dart';
import '../../../models/study_content.dart';

/// Sentence-based multiple-choice practice built from curated vocabulary data.
class ContextualVocabularyPracticeScreen extends StatefulWidget {
  const ContextualVocabularyPracticeScreen({
    super.key,
    required this.words,
  });

  final List<StudyWord> words;

  @override
  State<ContextualVocabularyPracticeScreen> createState() =>
      _ContextualVocabularyPracticeScreenState();
}

class _ContextualVocabularyPracticeScreenState
    extends State<ContextualVocabularyPracticeScreen> {
  late final List<ContextualVocabularyExercise> _exercises;
  int _index = 0;
  int _correct = 0;
  String? _selected;

  @override
  void initState() {
    super.initState();
    _exercises = ContextualVocabularyExercisePlanner.build(
      words: widget.words,
      limit: 20,
    );
  }

  ContextualVocabularyExercise get _current => _exercises[_index];
  bool get _isAnswered => _selected != null;
  bool get _isCorrect => _selected == _current.answer;
  bool get _isComplete => _index >= _exercises.length;

  void _select(String choice) {
    if (_isAnswered) return;
    setState(() {
      _selected = choice;
      if (choice == _current.answer) _correct++;
    });
  }

  void _next() {
    setState(() {
      _index++;
      _selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Bağlam alıştırması')),
      body: _exercises.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.menu_book_outlined, size: 48),
                    const SizedBox(height: 12),
                    Text(
                      'Bu kelimeler için henüz uygun örnek cümle bulunamadı.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                  ],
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
                        Text('Alıştırma tamamlandı',
                            style: theme.textTheme.headlineSmall),
                        const SizedBox(height: 8),
                        Text('Doğru cevap: $_correct / ${_exercises.length}',
                            style: theme.textTheme.titleLarge),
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
                        Text('Cümledeki boşluğu tamamla',
                            style: theme.textTheme.titleMedium),
                        const SizedBox(height: 14),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              _current.prompt,
                              style: theme.textTheme.headlineSmall,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        for (final choice in _current.choices)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 9),
                            child: OutlinedButton(
                              onPressed: _isAnswered ? null : () => _select(choice),
                              style: OutlinedButton.styleFrom(
                                alignment: Alignment.centerLeft,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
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
                            _isCorrect ? 'Doğru cevap!' : 'Doğru cevap: ${_current.answer}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: _isCorrect
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.error,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(_current.translation),
                        ],
                        const Spacer(),
                        if (_isAnswered)
                          FilledButton(
                            onPressed: _next,
                            child: Text(_index == _exercises.length - 1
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
