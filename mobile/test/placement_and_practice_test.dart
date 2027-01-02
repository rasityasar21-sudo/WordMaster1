import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wordmaster/features/achievements/achievements_screen.dart';
import 'package:wordmaster/features/assessment/placement_test.dart';
import 'package:wordmaster/features/assessment/placement_test_screen.dart';
import 'package:wordmaster/features/vocabulary/presentation/typed_recall_practice_screen.dart';
import 'package:wordmaster/main.dart';
import 'package:wordmaster/progress_repository.dart';

const _question =
    PlacementQuestion(prompt: 'Q?', options: ['yes', 'no'], correctIndex: 0);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('placement climbs on a pass and stops at the first failed level', () {
    final session = PlacementSession({
      'A1': [_question, _question],
      'A2': [_question, _question],
      'B1': [_question],
    });
    session
      ..answer(0)
      ..answer(0);
    expect(session.level, 'A2');
    session
      ..answer(0)
      ..answer(1);
    expect(session.recommendedLevel, 'A2');
    expect(session.answered, 4);
  });

  test('bundled content provides a valid placement test for every level',
      () async {
    final questions = await loadPlacementQuestions(random: Random(1));
    for (final level in placementLevels) {
      expect(questions[level], hasLength(5), reason: level);
      for (final question in questions[level]!) {
        expect(question.correctIndex,
            inInclusiveRange(0, question.options.length - 1));
        expect(question.options.toSet(), hasLength(question.options.length),
            reason: question.prompt);
      }
    }
  });

  testWidgets('placement screen returns the recommended level', (tester) async {
    String? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            result = await Navigator.of(context).push<String>(
              MaterialPageRoute(
                builder: (_) => PlacementTestScreen(
                  loader: () async => {
                    'A1': [_question],
                  },
                ),
              ),
            );
          },
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('no'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bu seviyeyi kullan'));
    await tester.pumpAndSettle();
    expect(result, 'A1');
  });

  testWidgets('typed recall schedules right and wrong answers', (tester) async {
    final repository = InMemoryProgressRepository();
    const words = [
      StudyWord(
          id: 'w1',
          word: 'apple',
          meaning: 'elma',
          example: 'An apple.',
          translation: 'Bir elma.',
          partOfSpeech: 'noun'),
      StudyWord(
          id: 'w2',
          word: 'book',
          meaning: 'kitap',
          example: 'A book.',
          translation: 'Bir kitap.',
          partOfSpeech: 'noun'),
    ];
    await tester.pumpWidget(MaterialApp(
      home: TypedRecallPracticeScreen(words: words, repository: repository),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), ' Apple ');
    await tester.tap(find.text('Kontrol et'));
    await tester.pumpAndSettle();
    expect(find.text('Doğru!'), findsOneWidget);
    await tester.tap(find.text('Sonraki'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'cook');
    await tester.tap(find.text('Kontrol et'));
    await tester.pumpAndSettle();
    expect(find.text('Doğru cevap: book'), findsOneWidget);
    await tester.tap(find.text('Bitir'));
    await tester.pumpAndSettle();

    expect(find.text('1 / 2 doğru'), findsOneWidget);
    final progress = await repository.load();
    expect(progress.reviewStates['w1']?.correctCount, 1);
    expect(progress.reviewStates['w2']?.againCount, 1);
    expect(progress.statsFor(DateTime.now()).vocabularyWordsReviewed, 2);
  });

  test('achievements follow stored progress', () {
    final items = buildAchievements(
      const LearnerProgress(totalXp: 600, longestStreak: 8),
    );
    final earned =
        items.where((item) => item.isEarned).map((item) => item.title);
    expect(earned, ['Bir haftalık seri', 'Yükseliş']);
  });

  testWidgets('app follows the system dark theme', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(const WordMasterApp());
    await tester.pump();
    final context = tester.element(find.byType(Scaffold).first);
    expect(Theme.of(context).brightness, Brightness.dark);
  });
}
