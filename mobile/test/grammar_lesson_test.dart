import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/data/grammar_content_repository.dart';
import 'package:wordmaster/features/grammar/presentation/grammar_lesson_screen.dart';
import 'package:wordmaster/models/grammar_lesson.dart';
import 'package:wordmaster/progress_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('grammar repository loads the A1 Present Simple lesson', () async {
    final lessons = await const GrammarContentRepository().loadLessons();

    expect(lessons, hasLength(1));
    expect(lessons.single.id, 'en-tr-a1-present-simple-v1');
    expect(lessons.single.questions, hasLength(4));
    expect(lessons.single.status, 'prototype_draft');
    expect(lessons.single.reviewRequiredBeforePublication, isTrue);
  });

  testWidgets('learner can answer a grammar question and see feedback',
      (tester) async {
    final lessons = await const GrammarContentRepository().loadLessons();

    await tester.pumpWidget(
      MaterialApp(
        home: GrammarLessonScreen(
          lesson: lessons.single,
          repository: InMemoryProgressRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Present Simple'), findsOneWidget);
    await tester.tap(find.text('goes'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Doğru!'), findsOneWidget);
    expect(find.textContaining('She üçüncü tekil şahıstır.'), findsOneWidget);
    expect(find.text('Sonraki soru'), findsOneWidget);
  });

  testWidgets('completing all grammar questions awards activity XP',
      (tester) async {
    final lessons = await const GrammarContentRepository().loadLessons();
    final repository = InMemoryProgressRepository();
    final studyDay = DateTime.now();

    await tester.pumpWidget(
      MaterialApp(
        home: GrammarLessonScreen(
          lesson: lessons.single,
          repository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final answer in ['goes', 'Do', 'drink', 'boils']) {
      await tester.tap(find.text(answer));
      await tester.pumpAndSettle();
      final button = find.text(
        answer == 'boils' ? 'Dersi tamamla' : 'Sonraki soru',
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    expect(find.text('Dersi tamamladın!'), findsOneWidget);
    expect(find.text('4 / 4 doğru cevap'), findsOneWidget);
    expect(find.text('+25 XP  •  Toplam 25 XP'), findsOneWidget);
    final stats = (await repository.load()).statsFor(studyDay);
    expect(stats.grammarQuestionsAnswered, 4);
    expect(stats.grammarCorrectAnswers, 4);
    expect(stats.grammarAccuracy, 1.0);
  });
}
