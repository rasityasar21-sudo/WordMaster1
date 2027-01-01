import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/data/user_settings_repository.dart';
import 'package:wordmaster/features/settings/presentation/learning_settings_screen.dart';
import 'package:wordmaster/models/user_learning_settings.dart';

void main() {
  testWidgets('learner can change level and daily goal and persist them',
      (tester) async {
    final repository = InMemoryUserSettingsRepository(
      initial: const UserLearningSettings(
        learningLanguageCode: 'en',
        explanationLanguageCode: 'tr',
        level: 'A1',
        dailyGoalMinutes: 10,
      ),
    );
    await tester.pumpWidget(MaterialApp(
      home: LearningSettingsScreen(
        repository: repository,
        currentSettings: (await repository.load())!,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Öğrenme ayarları'), findsOneWidget);
    expect(find.text('EN'), findsOneWidget);
    expect(find.text('TR'), findsOneWidget);

    await tester.tap(find.text('A1').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('B1').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('10 dakika'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('20 dakika').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButtonFormField<int>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('140 dakika').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('70 dakika').last);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Ayarları kaydet'), 240);
    await tester.tap(find.text('Ayarları kaydet'));
    await tester.pumpAndSettle();

    final saved = await repository.load();
    expect(saved?.level, 'B1');
    expect(saved?.dailyGoalMinutes, 20);
    expect(saved?.weeklyGoalMinutes, 70);
    expect(saved?.learningLanguageCode, 'en');
    expect(saved?.explanationLanguageCode, 'tr');
  });
}
