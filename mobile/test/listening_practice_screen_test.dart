import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wordmaster/features/listening/presentation/listening_practice_screen.dart';
import 'package:wordmaster/models/listening_content.dart';
import 'package:wordmaster/progress_repository.dart';

Future<void> _pumpUntilVisible(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 50 && finder.evaluate().isEmpty; attempt++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(finder, findsOneWidget);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  ListeningExercise exercise() => ListeningExercise(
        id: 'listening-screen-test',
        title: 'At the cafe',
        level: 'A1',
        audioAsset: 'assets/audio/en/a1/cafe.mp3',
        durationSeconds: 24,
        transcript: 'Hello. I would like a tea, please.',
        questions: const [
          ListeningQuestion(
            id: 'q1',
            prompt: 'What does the customer want?',
            options: [
              ListeningOption(id: 'a', text: 'Coffee'),
              ListeningOption(id: 'b', text: 'Tea'),
            ],
            correctOptionId: 'b',
            explanation: 'The customer asks for tea.',
          ),
          ListeningQuestion(
            id: 'q2',
            prompt: 'Where are they?',
            options: [
              ListeningOption(id: 'a', text: 'At a cafe'),
              ListeningOption(id: 'b', text: 'At a school'),
            ],
            correctOptionId: 'a',
            explanation: 'They are ordering a drink.',
          ),
        ],
      );

  testWidgets('restores an unfinished listening lesson after the screen is reopened',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repository = InMemoryProgressRepository();

    await tester.pumpWidget(MaterialApp(
      home: ListeningPracticeScreen(
        exercise: exercise(),
        repository: repository,
        audioControlsBuilder: (_) => const Text('Audio player test'),
      ),
    ));
    await _pumpUntilVisible(tester, find.text('What does the customer want?'));
    await tester.tap(find.text('Coffee'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pumpAndSettle();

    await tester.pumpWidget(MaterialApp(
      home: ListeningPracticeScreen(
        exercise: exercise(),
        repository: repository,
        audioControlsBuilder: (_) => const Text('Audio player test'),
      ),
    ));
    await _pumpUntilVisible(tester, find.text('What does the customer want?'));

    expect(find.text('What does the customer want?'), findsOneWidget);
    expect(find.textContaining('Doğru cevap: Tea'), findsOneWidget);
    expect(find.text('Coffee'), findsOneWidget);
    expect(find.text('Sonraki soru'), findsOneWidget);
  });

  testWidgets('listening lesson retries mistakes and records first-pass result once',
      (tester) async {
    final repository = InMemoryProgressRepository();
    await tester.pumpWidget(MaterialApp(
      home: ListeningPracticeScreen(
        exercise: exercise(),
        repository: repository,
        audioControlsBuilder: (_) => const Text('Audio player test'),
      ),
    ));
    await _pumpUntilVisible(tester, find.text('Audio player test'));

    expect(find.text('Audio player test'), findsOneWidget);
    await tester.tap(find.text('Coffee'));
    await tester.pump();
    expect(find.textContaining('Doğru cevap: Tea'), findsOneWidget);
    await tester.tap(find.text('Sonraki soru'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('At a cafe'));
    await tester.pump();
    await tester.tap(find.text('Yanlışları tekrar et veya bitir'));
    await tester.pumpAndSettle();

    expect(find.textContaining('HATA TEKRARI'), findsOneWidget);
    await tester.tap(find.text('Tea'));
    await tester.pump();
    await tester.tap(find.text('Dinlemeyi tamamla'));
    await tester.pumpAndSettle();

    expect(find.text('1 / 2 doğru cevap'), findsOneWidget);
    expect(find.text('Başarı oranı: %50'), findsOneWidget);
    final stats = (await repository.load()).statsFor(DateTime.now());
    expect(stats.listeningQuestionsAnswered, 2);
    expect(stats.listeningCorrectAnswers, 1);
    expect(stats.listeningLessonsCompleted, 1);
    expect((await repository.load()).totalXp, 20);
  });
}
