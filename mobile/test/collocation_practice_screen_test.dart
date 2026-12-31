import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/features/vocabulary/presentation/collocation_practice_screen.dart';
import 'package:wordmaster/models/study_content.dart';
import 'package:wordmaster/progress_repository.dart';

void main() {
  const words = [
    StudyWord(
      id: 'make',
      word: 'make',
      meaning: 'yapmak',
      example: 'I make a choice.',
      translation: 'Bir seçim yaparım.',
      partOfSpeech: 'verb',
      collocations: ['make a decision', 'make progress'],
    ),
    StudyWord(
      id: 'take',
      word: 'take',
      meaning: 'almak',
      example: 'Take a seat.',
      translation: 'Otur.',
      partOfSpeech: 'verb',
      collocations: ['take a break', 'take responsibility'],
    ),
  ];

  testWidgets('answers a collocation question and advances', (tester) async {
    final repository = InMemoryProgressRepository();
    await tester.pumpWidget(MaterialApp(
      home: CollocationPracticeScreen(
        words: words,
        repository: repository,
        activityId: 'collocation-screen-test',
      ),
    ));

    expect(find.text('Kelime birliktelikleri'), findsOneWidget);
    expect(find.textContaining('“make”'), findsOneWidget);
    expect(find.text('make a decision'), findsOneWidget);

    await tester.tap(find.text('make a decision'));
    await tester.pump();

    expect(find.textContaining('Doğru!'), findsOneWidget);
    expect(find.text('Sonraki soru'), findsOneWidget);

    await tester.tap(find.text('Sonraki soru'));
    await tester.pump();

    expect(find.textContaining('“make”'), findsOneWidget);
  });

  testWidgets('shows a helpful empty state when there are no collocations',
      (tester) async {
    const word = StudyWord(
      id: 'book',
      word: 'book',
      meaning: 'kitap',
      example: 'This is a book.',
      translation: 'Bu bir kitap.',
      partOfSpeech: 'noun',
    );

    await tester.pumpWidget(MaterialApp(
      home: CollocationPracticeScreen(
        words: [word],
        repository: InMemoryProgressRepository(),
        activityId: 'collocation-empty-test',
      ),
    ));

    expect(
      find.textContaining('yeterli sayıda farklı kelime birlikteliği'),
      findsOneWidget,
    );
  });

  testWidgets('awards XP exactly once after the complete practice session',
      (tester) async {
    final repository = InMemoryProgressRepository();
    await tester.pumpWidget(MaterialApp(
      home: CollocationPracticeScreen(
        words: words,
        repository: repository,
        activityId: 'collocation-reward-test',
      ),
    ));

    for (final answer in [
      'make a decision',
      'make progress',
      'take a break',
      'take responsibility',
    ]) {
      await tester.tap(find.text(answer));
      await tester.pump();
      final button = find.text(
        answer == 'take responsibility' ? 'Sonuçları gör' : 'Sonraki soru',
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    expect(find.textContaining('Kazanılan XP: +15'), findsOneWidget);
    final progress = await repository.load();
    expect(progress.totalXp, 15);
    expect(
      progress.completedActivityKeys.where(
        (key) => key.contains('collocationPractice:collocation-reward-test'),
      ),
      hasLength(1),
    );
  });

}
