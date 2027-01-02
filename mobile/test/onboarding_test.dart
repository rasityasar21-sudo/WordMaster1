import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wordmaster/main.dart';
import 'package:wordmaster/data/user_settings_repository.dart';
import 'package:wordmaster/models/user_learning_settings.dart';
import 'package:wordmaster/progress_repository.dart';
import 'support/tall_view.dart';

Future<void> _pumpOnboardingFrames(WidgetTester tester) async {
  // Onboarding may coexist with an indeterminate progress animation while
  // content assets resolve. Pump a bounded interval instead of waiting for
  // every ticker in the tree to become idle.
  for (var frame = 0; frame < 12; frame++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('onboarding starts with learning language selection',
      (tester) async {
    await tester.pumpWidget(const WordMasterApp());
    await _pumpOnboardingFrames(tester);

    expect(find.text('Hangi dili öğrenmek istiyorsun?'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Devam et'), findsOneWidget);
    expect(find.text('German'), findsNothing);
    expect(find.text('Deutsch'), findsNothing);
  });

  testWidgets('user can move from language selection to level selection',
      (tester) async {
    useTallView(tester);
    await tester.pumpWidget(const WordMasterApp());
    await _pumpOnboardingFrames(tester);

    await tester.tap(find.text('English'));
    await tester.pump();
    await tester.tap(find.text('Devam et'));
    await _pumpOnboardingFrames(tester);

    expect(find.text('Mevcut seviyen nedir?'), findsOneWidget);
    expect(find.text('A1'), findsOneWidget);
    expect(find.text('C2'), findsOneWidget);
  });

  testWidgets('onboarding saves the selected learner preferences',
      (tester) async {
    useTallView(tester);
    final settingsRepository = InMemoryUserSettingsRepository();

    await tester.pumpWidget(
      WordMasterApp(settingsRepository: settingsRepository),
    );
    await _pumpOnboardingFrames(tester);

    await tester.tap(find.text('English'));
    await tester.pump();
    await tester.tap(find.text('Devam et'));
    await _pumpOnboardingFrames(tester);

    await tester.tap(find.text('A1'));
    await tester.pump();
    await tester.tap(find.text('Devam et'));
    await _pumpOnboardingFrames(tester);

    await tester.tap(find.text('20 dakika'));
    await tester.pump();
    await tester.tap(find.text('Öğrenmeye başla'));
    await _pumpOnboardingFrames(tester);

    final saved = await settingsRepository.load();
    expect(saved?.learningLanguageCode, 'en');
    expect(saved?.explanationLanguageCode, 'tr');
    expect(saved?.interfaceLocale, 'tr');
    expect(saved?.level, 'A1');
    expect(saved?.dailyGoalMinutes, 20);
    expect(find.text('Günlük plana göre yeni kelimeleri öğren'), findsOneWidget);
  });

  testWidgets('learner can select B1 and load the B1 vocabulary pack',
      (tester) async {
    useTallView(tester);
    final settingsRepository = InMemoryUserSettingsRepository();

    await tester.pumpWidget(
      WordMasterApp(settingsRepository: settingsRepository),
    );
    await _pumpOnboardingFrames(tester);

    await tester.tap(find.text('English'));
    await tester.pump();
    await tester.tap(find.text('Devam et'));
    await _pumpOnboardingFrames(tester);

    await tester.tap(find.text('B1'));
    await tester.pump();
    await tester.tap(find.text('Devam et'));
    await _pumpOnboardingFrames(tester);

    await tester.tap(find.text('Öğrenmeye başla'));
    await _pumpOnboardingFrames(tester);

    expect(find.text('B1 kelime havuzu'), findsOneWidget);
    expect(find.text('English • B1 • Günde 10 dakika'), findsOneWidget);

    await tester.tap(find.text('Günlük plana göre yeni kelimeleri öğren'));
    await _pumpOnboardingFrames(tester);

    expect(find.text('achieve'), findsOneWidget);
    final saved = await settingsRepository.load();
    expect(saved?.level, 'B1');
  });

  testWidgets('learner can select C2 from the manifest and open its vocabulary pack',
      (tester) async {
    useTallView(tester);
    final settingsRepository = InMemoryUserSettingsRepository();

    await tester.pumpWidget(
      WordMasterApp(settingsRepository: settingsRepository),
    );
    await _pumpOnboardingFrames(tester);

    await tester.tap(find.text('English'));
    await tester.pump();
    await tester.tap(find.text('Devam et'));
    await _pumpOnboardingFrames(tester);

    await tester.tap(find.text('C2'));
    await tester.pump();
    await tester.tap(find.text('Devam et'));
    await _pumpOnboardingFrames(tester);

    await tester.tap(find.text('Öğrenmeye başla'));
    await _pumpOnboardingFrames(tester);

    expect(find.text('C2 kelime havuzu'), findsOneWidget);
    final saved = await settingsRepository.load();
    expect(saved?.level, 'C2');
  });

  testWidgets('home shows progress toward the saved daily study goal',
      (tester) async {
    useTallView(tester);
    final today = DateTime.now();
    final todayKey = '${today.year.toString().padLeft(4, '0')}-'
        '${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';
    final progressRepository = InMemoryProgressRepository(
      initial: LearnerProgress(
        dailyStudySeconds: {todayKey: 600},
        dailyLearningStats: {
          todayKey: const DailyLearningStats(
            vocabularyWordsReviewed: 12,
            grammarQuestionsAnswered: 4,
            grammarCorrectAnswers: 3,
          ),
        },
      ),
    );
    final settingsRepository = InMemoryUserSettingsRepository(
      initial: const UserLearningSettings(
        learningLanguageCode: 'en',
        level: 'A1',
        dailyGoalMinutes: 20,
      ),
    );

    await tester.pumpWidget(
      WordMasterApp(
        progressRepository: progressRepository,
        settingsRepository: settingsRepository,
      ),
    );
    await _pumpOnboardingFrames(tester);

    expect(find.text('Günlük çalışma hedefi'), findsOneWidget);
    expect(find.text('10 / 20 dk'), findsOneWidget);
    expect(find.text('Hedefe ulaşmak için 10 dakika daha çalış.'), findsOneWidget);
    expect(find.text('Bugünkü öğrenme istatistikleri'), findsOneWidget);
    // Shown by both today's statistics and the weekly report.
    expect(find.text('12'), findsNWidgets(2));
    expect(find.text('75%'), findsNWidgets(2));
    expect(find.text('Son 7 gün'), findsOneWidget);
  });

  testWidgets('learner can reveal a word meaning and continue',
      (tester) async {
    useTallView(tester);
    await tester.pumpWidget(const WordMasterApp());
    await _pumpOnboardingFrames(tester);

    await tester.tap(find.text('English'));
    await tester.pump();
    await tester.tap(find.text('Devam et'));
    await _pumpOnboardingFrames(tester);

    await tester.tap(find.text('A1'));
    await tester.pump();
    await tester.tap(find.text('Devam et'));
    await _pumpOnboardingFrames(tester);

    await tester.tap(find.text('Öğrenmeye başla'));
    await _pumpOnboardingFrames(tester);

    await tester.tap(find.text('Günlük plana göre yeni kelimeleri öğren'));
    await _pumpOnboardingFrames(tester);

    expect(find.text('apple'), findsOneWidget);
    await tester.tap(find.text('Anlamını göster'));
    await _pumpOnboardingFrames(tester);

    expect(find.text('elma'), findsOneWidget);
    await tester.tap(find.text('Hatırladım'));
    await _pumpOnboardingFrames(tester);

    expect(find.text('book'), findsOneWidget);
  });
}
