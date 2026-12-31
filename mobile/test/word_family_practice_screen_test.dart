import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/features/vocabulary/presentation/word_family_practice_screen.dart';
import 'package:wordmaster/models/study_content.dart';
import 'package:wordmaster/progress_repository.dart';

void main() {
  const words = [
    StudyWord(
      id: 'decide',
      word: 'decide',
      meaning: 'karar vermek',
      example: 'I decide now.',
      translation: 'Şimdi karar veriyorum.',
      partOfSpeech: 'verb',
      wordFamily: ['decision', 'decisive'],
    ),
    StudyWord(
      id: 'move',
      word: 'move',
      meaning: 'hareket etmek',
      example: 'Move slowly.',
      translation: 'Yavaş hareket et.',
      partOfSpeech: 'verb',
      wordFamily: ['movement', 'movable'],
    ),
  ];

  testWidgets('answers a word-family question and advances', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: WordFamilyPracticeScreen(
        words: words,
        repository: InMemoryProgressRepository(),
        activityId: 'word-family-screen-test',
      ),
    ));

    expect(find.text('Kelime ailesi çalışması'), findsOneWidget);
    expect(find.textContaining('“decide”'), findsOneWidget);
    expect(find.text('decision'), findsOneWidget);

    await tester.tap(find.text('decision'));
    await tester.pump();

    expect(find.textContaining('Doğru!'), findsOneWidget);
    expect(find.text('Sonraki soru'), findsOneWidget);

    await tester.tap(find.text('Sonraki soru'));
    await tester.pump();

    expect(find.textContaining('“decide”'), findsOneWidget);
  });

  testWidgets('awards XP once after all word-family questions',
      (tester) async {
    final repository = InMemoryProgressRepository();
    await tester.pumpWidget(MaterialApp(
      home: WordFamilyPracticeScreen(
        words: words,
        repository: repository,
        activityId: 'word-family-reward-test',
      ),
    ));

    final answers = ['decision', 'decisive', 'movement', 'movable'];
    for (var index = 0; index < answers.length; index++) {
      await tester.tap(find.text(answers[index]));
      await tester.pump();
      await tester.tap(find.text(
        index == answers.length - 1 ? 'Sonuçları gör' : 'Sonraki soru',
      ));
      await tester.pumpAndSettle();
    }

    expect(find.textContaining('Kazanılan XP: +15'), findsOneWidget);
    final progress = await repository.load();
    expect(progress.totalXp, 15);
    expect(
      progress.completedActivityKeys.where(
        (key) => key.contains('wordFamilyPractice:word-family-reward-test'),
      ),
      hasLength(1),
    );
  });

  testWidgets('shows an empty state when curated family data is unavailable',
      (tester) async {
    const word = StudyWord(
      id: 'plain',
      word: 'plain',
      meaning: 'sade',
      example: 'A plain shirt.',
      translation: 'Sade bir gömlek.',
      partOfSpeech: 'adjective',
    );

    await tester.pumpWidget(MaterialApp(
      home: WordFamilyPracticeScreen(
        words: [word],
        repository: InMemoryProgressRepository(),
        activityId: 'word-family-empty-test',
      ),
    ));

    expect(
      find.textContaining('yeterli sayıda kelime ailesi verisi'),
      findsOneWidget,
    );
  });
}
