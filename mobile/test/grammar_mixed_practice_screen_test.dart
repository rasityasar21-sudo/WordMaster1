import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wordmaster/features/grammar/presentation/grammar_mixed_practice_screen.dart';
import 'package:wordmaster/models/grammar_lesson.dart';
import 'package:wordmaster/progress_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  const items = [
    GrammarPracticeItem(
      lessonId: 'present-simple',
      lessonTitle: 'Present Simple',
      level: 'A1',
      question: GrammarQuestion(
        prompt: 'She ___ to school every day.',
        options: ['go', 'goes', 'going'],
        correctIndex: 1,
        explanation: 'Use -s with he, she and it.',
      ),
    ),
    GrammarPracticeItem(
      lessonId: 'past-simple',
      lessonTitle: 'Past Simple',
      level: 'A1',
      question: GrammarQuestion(
        prompt: 'Yesterday, they ___ football.',
        options: ['play', 'played', 'plays'],
        correctIndex: 1,
        explanation: 'Use the past form for a finished past action.',
      ),
    ),
  ];

  testWidgets('restores the retry round and its selected answer after reopening',
      (tester) async {
    final repository = InMemoryProgressRepository();

    await tester.pumpWidget(MaterialApp(
      home: GrammarMixedPracticeScreen(
        level: 'A1',
        items: items,
        repository: repository,
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('go').first);
    await tester.pump();
    await tester.tap(find.text('Sonraki soru'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('played').first);
    await tester.pump();
    await tester.tap(find.text('Yanlışları tekrar et'));
    await tester.pumpAndSettle();

    expect(find.text('HATA TEKRARI • İlk turda yanlış cevaplanan sorular'),
        findsOneWidget);
    expect(find.text('She ___ to school every day.'), findsOneWidget);

    await tester.tap(find.text('goes').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(MaterialApp(
      home: GrammarMixedPracticeScreen(
        level: 'A1',
        items: items,
        repository: repository,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('HATA TEKRARI • İlk turda yanlış cevaplanan sorular'),
        findsOneWidget);
    expect(find.text('She ___ to school every day.'), findsOneWidget);
    expect(find.textContaining('Doğru!'), findsOneWidget);
  });
  testWidgets('saves the selected grammar answer when the app is paused',
      (tester) async {
    final repository = InMemoryProgressRepository();

    await tester.pumpWidget(MaterialApp(
      home: GrammarMixedPracticeScreen(
        level: 'A1',
        items: items,
        repository: repository,
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('go').first);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();

    final preferences = await SharedPreferences.getInstance();
    const key = 'wordmaster.grammar_mixed.v1.A1.'
        'present-simple::She ___ to school every day.|'
        'past-simple::Yesterday, they ___ football.';
    final checkpoint = preferences.getString(key);
    expect(checkpoint, isNotNull);
    expect(checkpoint, contains('"selected":0'));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
  });

  testWidgets('discards a checkpoint with a negative selected answer index',
      (tester) async {
    const key = 'wordmaster.grammar_mixed.v1.A1.'
        'present-simple::She ___ to school every day.|'
        'past-simple::Yesterday, they ___ football.';
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(key, '''
      {"version":1,
       "questionIds":[
         "present-simple::She ___ to school every day.",
         "past-simple::Yesterday, they ___ football."
       ],
       "index":0,
       "selected":-1,
       "isRetryRound":false,
       "sessionId":"invalid-test",
       "correct":0,
       "incorrectQuestionIds":[],
       "retryQuestionIds":[],
       "topicCorrect":{},
       "topicTotal":{}}
    ''');

    await tester.pumpWidget(MaterialApp(
      home: GrammarMixedPracticeScreen(
        level: 'A1',
        items: items,
        repository: InMemoryProgressRepository(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('She ___ to school every day.'), findsOneWidget);
    expect(find.textContaining('Doğru!'), findsNothing);
    expect(preferences.getString(key), isNull);
  });

}
