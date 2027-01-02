import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wordmaster/features/vocabulary/presentation/vocabulary_matching_practice_screen.dart';
import 'package:wordmaster/models/study_content.dart';
import 'package:wordmaster/progress_repository.dart';
import 'support/tall_view.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  const words = [
    StudyWord(id: 'apple', word: 'apple', meaning: 'fruit',
      example: 'I eat an apple.', translation: 'elma',
      partOfSpeech: 'noun', category: 'food_drink'),
    StudyWord(id: 'book', word: 'book', meaning: 'printed work',
      example: 'I read a book.', translation: 'kitap',
      partOfSpeech: 'noun', category: 'education'),
    StudyWord(id: 'run', word: 'run', meaning: 'move quickly',
      example: 'I run every day.', translation: 'koşmak',
      partOfSpeech: 'verb', category: 'daily_actions'),
  ];

  test('planner creates unique English and Turkish pairs', () {
    final pairs = VocabularyMatchingPlanner.build(words);
    expect(pairs, hasLength(3));
    expect(pairs.map((pair) => pair.prompt).toSet(), hasLength(3));
    expect(pairs.map((pair) => pair.answer).toSet(), hasLength(3));
    expect(pairs.first.prompt, 'apple');
    expect(pairs.first.answer, 'elma');
  });

  test('planner expands individual senses and retains their identity', () {
    final multiSense = StudyWord(
      id: 'bank', word: 'bank', meaning: 'financial institution',
      example: 'I went to the bank.', translation: 'banka',
      partOfSpeech: 'noun', category: 'work',
      senses: const [
        StudyWordSense(id: 'bank-finance',
          meaning: 'financial institution', partOfSpeech: 'noun',
          example: 'I went to the bank.', translation: 'banka'),
        StudyWordSense(id: 'bank-river',
          meaning: 'land beside a river', partOfSpeech: 'noun',
          example: 'They sat on the bank.', translation: 'nehir kıyısı'),
      ],
    );
    final pairs = VocabularyMatchingPlanner.build([multiSense]);
    expect(pairs, hasLength(2));
    expect(pairs.map((pair) => pair.id), ['bank-finance', 'bank-river']);
    expect(pairs.last.prompt, 'bank — land beside a river');
  });

  test('planner excludes duplicate prompts and translations', () {
    final duplicate = [
      words[0],
      StudyWord(id: 'apple-copy', word: 'apple', meaning: 'fruit',
        example: 'An apple.', translation: 'elma',
        partOfSpeech: 'noun', category: 'food_drink'),
    ];
    expect(VocabularyMatchingPlanner.build(duplicate), hasLength(1));
  });
  testWidgets('learner can complete a full matching round', (tester) async {
    useTallView(tester);
    final repository = InMemoryProgressRepository();
    await tester.pumpWidget(MaterialApp(
      home: VocabularyMatchingPracticeScreen(
        words: words,
        repository: repository,
        activityId: 'matching-widget-test',
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('apple'));
    await tester.pump();
    await tester.tap(find.text('elma'));
    await tester.pump();
    await tester.tap(find.text('book'));
    await tester.pump();
    await tester.tap(find.text('kitap'));
    await tester.pump();
    await tester.tap(find.text('run'));
    await tester.pump();
    await tester.tap(find.text('koşmak'));
    await tester.pump();
    await tester.pumpAndSettle();

    final check = find.text('Eşleştirmeleri kontrol et');
    expect(check, findsOneWidget);
    await tester.tap(check);
    await tester.pumpAndSettle();
    expect(find.text('Tüm eşleştirmeler doğru!'), findsOneWidget);
    await tester.tap(find.text('Çalışmayı bitir'));
    await tester.pumpAndSettle();
    expect(find.text('Çalışma tamamlandı'), findsOneWidget);
    expect(find.text('Tam doğru turlar: 1 / 1'), findsOneWidget);
    expect(find.textContaining('Kazanılan XP: 10'), findsOneWidget);
    final progress = await repository.load();
    final stats = progress.statsFor(DateTime.now());
    expect(stats.vocabularyWordsReviewed, 3);
    expect(stats.vocabularyKnown, 3);
  });

  testWidgets('restores selected matching word after reopening the session',
      (tester) async {
    final repository = InMemoryProgressRepository();

    Widget screen() => MaterialApp(
      home: VocabularyMatchingPracticeScreen(
        words: words,
        repository: repository,
        activityId: 'matching-restore-test',
      ),
    );

    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
    await tester.tap(find.text('apple'));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    final checkpoint = preferences.getString(
      'vocabulary_matching_v1:matching-restore-test',
    );
    expect(checkpoint, isNotNull);
    expect(checkpoint, contains('"selectedLeft":0'));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();

    await tester.tap(find.text('elma'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('book'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('kitap'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('run'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('koşmak'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Eşleştirmeleri kontrol et'));
    await tester.pumpAndSettle();
    expect(find.text('Tüm eşleştirmeler doğru!'), findsOneWidget);
  });

  testWidgets('persists a reset matching round after reopening',
      (tester) async {
    final repository = InMemoryProgressRepository();

    Widget screen() => MaterialApp(
      home: VocabularyMatchingPracticeScreen(
        words: words,
        repository: repository,
        activityId: 'matching-reset-restore-test',
      ),
    );

    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
    await tester.tap(find.text('apple'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('elma'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Turu sıfırla'));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    final checkpoint = preferences.getString(
      'vocabulary_matching_v1:matching-reset-restore-test',
    );
    expect(checkpoint, isNotNull);
    expect(checkpoint, contains('"matches":[]'));
    expect(checkpoint, contains('"selectedLeft":-1'));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();

    final appleButton = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text('apple'),
        matching: find.byType(OutlinedButton),
      ).first,
    );
    final elmaButton = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text('elma'),
        matching: find.byType(OutlinedButton),
      ).first,
    );
    expect(appleButton.onPressed, isNotNull);
    expect(elmaButton.onPressed, isNotNull);
  });

}
