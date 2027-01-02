import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wordmaster/features/writing/presentation/writing_practice_screen.dart';
import 'package:wordmaster/models/writing_content.dart';
import 'package:wordmaster/progress_repository.dart';
import 'support/tall_view.dart';

Future<void> _pumpUntilVisible(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 50 && finder.evaluate().isEmpty; attempt++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(finder, findsOneWidget);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));


  testWidgets('prevents completion outside the required word-count range', (tester) async {
    final repository = InMemoryProgressRepository();
    const task = WritingTask(
      id: 'writing-word-boundary-test',
      title: 'Word boundary test',
      level: 'A1',
      instruction: 'Write a paragraph.',
      prompt: 'Describe something.',
      minimumWords: 5,
      maximumWords: 7,
      outline: ['Opening'],
      usefulPhrases: [],
      selfReview: ['Check your work.'],
    );

    await tester.pumpWidget(MaterialApp(
      home: WritingPracticeScreen(task: task, repository: repository),
    ));
    final completeButtonFinder = find.widgetWithText(FilledButton, 'Metni tamamla');
    await _pumpUntilVisible(tester, completeButtonFinder);
    final completeButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Metni tamamla'),
    );
    expect(completeButton.onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'One two three four five six seven eight.');
    await tester.pump();
    final overLimitButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Metni tamamla'),
    );
    expect(overLimitButton.onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'One two three four five.');
    await tester.pump();
    final validButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Metni tamamla'),
    );
    expect(validButton.onPressed, isNotNull);
  });


  testWidgets('uses the same lexical word count for analysis and completion', (tester) async {
    final repository = InMemoryProgressRepository();
    const task = WritingTask(
      id: 'writing-lexical-count-test',
      title: 'Lexical count test',
      level: 'A1',
      instruction: 'Write five words.',
      prompt: 'Write five words.',
      minimumWords: 5,
      maximumWords: 5,
      outline: ['Opening'],
      usefulPhrases: [],
      selfReview: ['Review the text.'],
    );

    await tester.pumpWidget(MaterialApp(
      home: WritingPracticeScreen(task: task, repository: repository),
    ));
    final editor = find.byType(TextField);
    await _pumpUntilVisible(tester, editor);
    await tester.ensureVisible(editor);
    await tester.enterText(editor, '!!! one two three four five.');
    await tester.pump();

    expect(find.text('Kelime: 5 / 5–5'), findsOneWidget);
    final uniqueWordCount = find.text('Farklı kelime: 5');
    await tester.ensureVisible(uniqueWordCount);
    expect(uniqueWordCount, findsOneWidget);
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Metni tamamla'),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('writing practice tracks words, self-review and completion XP', (tester) async {
    useTallView(tester);
    final repository = InMemoryProgressRepository();
    const task = WritingTask(
      id: 'writing-widget-test',
      title: 'Test writing',
      level: 'A1',
      instruction: 'Write a short paragraph.',
      prompt: 'Describe your day.',
      minimumWords: 5,
      maximumWords: 12,
      outline: ['Opening', 'Details', 'Ending'],
      usefulPhrases: ['I usually...'],
      selfReview: ['I checked verbs.', 'I checked punctuation.'],
    );

    await tester.pumpWidget(MaterialApp(
      home: WritingPracticeScreen(task: task, repository: repository),
    ));
    final editor = find.byType(TextField);
    await _pumpUntilVisible(tester, editor);
    await tester.ensureVisible(editor);
    await tester.enterText(editor, 'I usually get up early every day.');
    await tester.pump();
    expect(find.text('Kelime: 7 / 5–12'), findsOneWidget);

    await tester.tap(find.text('I checked verbs.'));
    await tester.pump();
    await tester.tap(find.text('Metni tamamla'));
    await tester.pumpAndSettle();

    expect(find.text('Metnini tamamladın!'), findsOneWidget);
    expect(find.text('7 kelime yazdın.'), findsOneWidget);
    expect(find.text('+20 XP • Toplam 20 XP'), findsOneWidget);
    final progress = await repository.load();
    expect(progress.totalXp, 20);
    final stats = progress.statsFor(DateTime.now());
    expect(stats.writingTasksCompleted, 1);
    expect(stats.writingWordsWritten, 7);
    expect(stats.writingSelfReviewItemsCompleted, 1);
  });
  testWidgets('restores writing text and self-review after reopening', (tester) async {
    useTallView(tester);
    const task = WritingTask(
      id: 'writing-draft-restore-test',
      title: 'Draft restore test',
      level: 'A1',
      instruction: 'Write a paragraph.',
      prompt: 'Describe your day.',
      minimumWords: 5,
      maximumWords: 30,
      outline: ['Opening'],
      usefulPhrases: [],
      selfReview: ['I checked verbs.', 'I checked punctuation.'],
    );
    final repository = InMemoryProgressRepository();

    await tester.pumpWidget(MaterialApp(
      home: WritingPracticeScreen(task: task, repository: repository),
    ));
    await tester.pumpAndSettle();
    final editor = find.byType(TextField);
    await _pumpUntilVisible(tester, editor);
    await tester.ensureVisible(editor);
    await tester.enterText(editor, 'I usually study English after school.');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('I checked verbs.'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(MaterialApp(
      home: WritingPracticeScreen(task: task, repository: repository),
    ));
    await tester.pumpAndSettle();

    expect(find.text('I usually study English after school.'), findsOneWidget);
    final restoredCheckbox = tester.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, 'I checked verbs.'),
    );
    expect(restoredCheckbox.value, isTrue);
  });

}
