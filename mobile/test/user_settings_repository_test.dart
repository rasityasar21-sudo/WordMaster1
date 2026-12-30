import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wordmaster/data/user_settings_repository.dart';
import 'package:wordmaster/models/user_learning_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('User settings persistence', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('saves and restores language, level and daily goal', () async {
      final preferences = await SharedPreferences.getInstance();
      final repository = SharedPreferencesUserSettingsRepository(preferences);
      const settings = UserLearningSettings(
        learningLanguageCode: 'en',
        level: 'B1',
        dailyGoalMinutes: 20,
      );

      await repository.save(settings);
      final restored = await repository.load();

      expect(restored?.learningLanguageCode, 'en');
      expect(restored?.level, 'B1');
      expect(restored?.dailyGoalMinutes, 20);
    });

    test('returns null when no learner settings exist', () async {
      final preferences = await SharedPreferences.getInstance();
      final repository = SharedPreferencesUserSettingsRepository(preferences);

      expect(await repository.load(), isNull);
    });

    test('rejects unsupported daily goals in stored settings', () async {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        'wordmaster.user_settings.v1',
        '{"learningLanguageCode":"en","level":"A1","dailyGoalMinutes":99}',
      );
      final repository = SharedPreferencesUserSettingsRepository(preferences);

      expect(await repository.load(), isNull);
    });
  });
}
