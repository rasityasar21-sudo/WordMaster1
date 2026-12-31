// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/data/grammar_content_repository.dart';
import 'package:wordmaster/features/grammar/presentation/grammar_lesson_screen.dart';
import 'package:wordmaster/progress_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('grammar repository loads the A1 Present Simple lesson', () async {
    final lessons = await const GrammarContentRepository().loadLessons();

    expect(lessons.length, greaterThanOrEqualTo(17));
    final lesson = lessons.singleWhere(
      (item) => item.id == 'en-tr-a1-present-simple-v1',
    );
    expect(lesson.questions, hasLength(4));
    expect(lesson.status, 'prototype_draft');
    expect(lesson.reviewRequiredBeforePublication, isTrue);
    expect(
      lessons.map((item) => item.id).toSet(),
      hasLength(lessons.length),
      reason: 'Grammar lesson IDs must be unique.',
    );
    expect(
      lessons.any((item) => item.id == 'en-tr-c1-inversion'),
      isTrue,
    );
    expect(
      lessons.any((item) => item.id == 'en-tr-b2-reported-speech'),
      isTrue,
    );
    for (final item in lessons) {
      expect(item.questions, isNotEmpty, reason: item.id);
      for (final question in item.questions) {
        expect(question.options.length, greaterThanOrEqualTo(2));
        expect(question.correctIndex, inInclusiveRange(0, question.options.length - 1));
      }
    }
  });

  testWidgets('learner can answer a grammar question and see feedback',
      (tester) async {
    final lessons = await const GrammarContentRepository().loadLessons();

    await tester.pumpWidget(
      MaterialApp(
        home: GrammarLessonScreen(
          lesson: lessons.singleWhere((item) => item.id == 'en-tr-a1-present-simple-v1'),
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
          lesson: lessons.singleWhere((item) => item.id == 'en-tr-a1-present-simple-v1'),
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
  testWidgets('repeats only incorrect grammar questions without awarding XP twice',
      (tester) async {
    final lessons = await const GrammarContentRepository().loadLessons();
    final repository = InMemoryProgressRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: GrammarLessonScreen(
          lesson: lessons.singleWhere(
            (item) => item.id == 'en-tr-a1-present-simple-v1',
          ),
          repository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // First question is deliberately answered incorrectly.
    await tester.tap(find.text('Him'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sonraki soru'));
    await tester.pumpAndSettle();

    for (final answer in ['Do', 'drink', 'boils']) {
      await tester.tap(find.text(answer));
      await tester.pumpAndSettle();
      await tester.tap(find.text(
        answer == 'boils' ? 'Dersi tamamla' : 'Sonraki soru',
      ));
      await tester.pumpAndSettle();
    }

    expect(find.textContaining('HATA TEKRARI'), findsOneWidget);
    expect(find.text('1 / 4 doğru cevap'), findsOneWidget);
    expect(find.text('Tom likes Anna. ___ likes her.'), findsOneWidget);

    await tester.tap(find.text('He'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tekrarı bitir'));
    await tester.pumpAndSettle();

    expect(find.text('Dersi tamamladın!'), findsOneWidget);
    expect(find.text('1 yanlış soru tekrar edildi.'), findsOneWidget);
    expect(find.text('+25 XP  •  Toplam 25 XP'), findsOneWidget);
    final progress = await repository.load();
    expect(progress.totalXp, 25);
    expect(progress.statsFor(DateTime.now()).grammarQuestionsAnswered, 4);
  });

}
