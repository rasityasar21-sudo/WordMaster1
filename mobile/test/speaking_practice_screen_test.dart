import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wordmaster/features/speaking/presentation/speaking_practice_screen.dart';
import 'package:wordmaster/features/speaking/data/speaking_audio_service.dart';
import 'package:wordmaster/models/speaking_content.dart';
import 'package:wordmaster/progress_repository.dart';

class _FakeSpeakingAudioService implements SpeakingAudioService {
  @override
  bool isRecording = false;
  @override
  bool hasRecording = false;

  @override
  Future<bool> start(String promptId) async {
    isRecording = true;
    return true;
  }

  @override
  Future<void> stop() async {
    isRecording = false;
    hasRecording = true;
  }

  @override
  Future<void> play() async {}

  @override
  Future<void> stopPlayback() async {}

  @override
  Future<void> delete() async {
    hasRecording = false;
  }

  @override
  Future<void> dispose() async {
    isRecording = false;
    hasRecording = false;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  const prompts = [
    SpeakingPrompt(
      id: 'a1-introduction',
      title: 'Introduce yourself',
      level: 'A1',
      instruction: 'Answer the questions aloud using simple sentences.',
      questions: ['What is your name?', 'Where are you from?'],
      usefulPhrases: ['My name is ...', 'I am from ...'],
      sampleAnswer: 'Hello, my name is Alex.',
      answerTips: ['Give a greeting.', 'Add a personal detail.'],
    ),
    SpeakingPrompt(
      id: 'a1-daily-routine',
      title: 'Daily routine',
      level: 'A1',
      instruction: 'Describe a typical day aloud.',
      questions: ['When do you wake up?', 'What do you do after school?'],
      usefulPhrases: ['I usually ...', 'After that, I ...'],
    ),
  ];

  testWidgets('requires a spoken self-check for each prompt before XP completion',
      (tester) async {
    final repository = InMemoryProgressRepository();
    final audioService = _FakeSpeakingAudioService();
    await tester.pumpWidget(MaterialApp(
      home: SpeakingPracticeScreen(
        prompts: prompts,
        repository: repository,
        speakingAudioService: audioService,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Introduce yourself'), findsOneWidget);
    var nextButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Sonraki konu'),
    );
    expect(nextButton.onPressed, isNull);

    await tester.tap(find.text('Bu konuyu sesli olarak cevapladım'));
    await tester.pump();
    nextButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Sonraki konu'),
    );
    expect(nextButton.onPressed, isNotNull);
    await tester.tap(find.text('Sonraki konu'));
    await tester.pumpAndSettle();

    expect(find.text('Daily routine'), findsOneWidget);
    final finishButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Çalışmayı tamamla'),
    );
    expect(finishButton.onPressed, isNull);

    await tester.tap(find.text('Bu konuyu sesli olarak cevapladım'));
    await tester.pump();
    await tester.tap(find.text('Çalışmayı tamamla'));
    await tester.pumpAndSettle();

    expect(find.text('Konuşma pratiğini tamamladın!'), findsOneWidget);
    expect(find.text('+20 XP • Toplam 20 XP'), findsOneWidget);
    final progress = await repository.load();
    expect(progress.totalXp, 20);
    final stats = progress.statsFor(DateTime.now());
    expect(stats.speakingPromptsCompleted, 2);
    expect(stats.speakingPracticesCompleted, 1);
  });
  testWidgets('restores speaking prompt and spoken self-check after reopening',
      (tester) async {
    await SharedPreferences.setMockInitialValues({});
    final repository = InMemoryProgressRepository();
    final audioService = _FakeSpeakingAudioService();

    await tester.pumpWidget(MaterialApp(
      home: SpeakingPracticeScreen(
        prompts: prompts,
        repository: repository,
        speakingAudioService: audioService,
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bu konuyu sesli olarak cevapladım'));
    await tester.pump();
    await tester.tap(find.text('Sonraki konu'));
    await tester.pumpAndSettle();
    expect(find.text('Daily routine'), findsOneWidget);

    await tester.tap(find.text('Bu konuyu sesli olarak cevapladım'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(MaterialApp(
      home: SpeakingPracticeScreen(
        prompts: prompts,
        repository: repository,
        speakingAudioService: audioService,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Daily routine'), findsOneWidget);
    final restoredCheckbox = tester.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, 'Bu konuyu sesli olarak cevapladım'),
    );
    expect(restoredCheckbox.value, isTrue);
  });

}
