import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/features/reading/presentation/reading_lesson_screen.dart';
import 'package:wordmaster/models/reading_content.dart';
import 'package:wordmaster/progress_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('retries incorrect answers without inflating the first-pass score',
      (tester) async {
    final repository = InMemoryProgressRepository();
    final lesson = ReadingLesson.fromJson({
      'id': 'reading-retry-test',
      'title': 'Reading retry test',
      'level': 'A1',
      'passage': 'A short passage for testing.',
      'questions': [
        {
          'prompt': 'Question one?',
          'options': ['Wrong', 'Correct'],
          'correctIndex': 1,
          'explanation': 'The first answer is Correct.',\n          'skill': 'mainIdea',
        },
        {
          'prompt': 'Question two?',
          'options': ['Yes', 'No'],
          'correctIndex': 0,
          'explanation': 'The answer is Yes.',\n          'skill': 'detail',
        },
      ],
    });

    await tester.pumpWidget(MaterialApp(
      home: ReadingLessonScreen(lesson: lesson, repository: repository),
    ));

    await tester.tap(find.text('Wrong'));
    await tester.pump();
    await tester.tap(find.text('Sonraki soru'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Yes'));
    await tester.pump();
    await tester.tap(find.text('Yanlışları tekrar et'));
    await tester.pumpAndSettle();

    expect(find.textContaining('HATA TEKRARI'), findsOneWidget);
    expect(find.text('Question one?'), findsOneWidget);
    await tester.tap(find.text('Correct'));
    await tester.pump();
    await tester.tap(find.text('Okumayı tamamla'));
    await tester.pumpAndSettle();

    expect(find.text('1 / 2 doğru cevap'), findsOneWidget);
    expect(find.text('Başarı oranı: %50'), findsOneWidget);\n    expect(find.text('Okuma becerilerine göre sonuç'), findsOneWidget);\n    expect(find.text('Detay'), findsOneWidget);\n    expect(find.text('Ana fikir'), findsOneWidget);\n    expect(find.text('1/1 • %100'), findsOneWidget);\n    expect(find.text('0/1 • %0'), findsOneWidget);
    final stats = (await repository.load()).statsFor(DateTime.now());
    expect(stats.readingQuestionsAnswered, 2);
    expect(stats.readingCorrectAnswers, 1);
    expect(stats.readingLessonsCompleted, 1);
  });
}
