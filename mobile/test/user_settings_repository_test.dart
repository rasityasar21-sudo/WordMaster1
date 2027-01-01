import 'dart:convert';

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

    test('saves and restores the four independent language dimensions', () async {
      final preferences = await SharedPreferences.getInstance();
      final repository = SharedPreferencesUserSettingsRepository(preferences);
      const settings = UserLearningSettings(
        interfaceLocale: 'tr',
        learningLanguageCode: 'en',
        explanationLanguageCode: 'de',
        contentLocale: 'en-GB',
        level: 'B1',
        dailyGoalMinutes: 20,
      );

      await repository.save(settings);
      final restored = await repository.load();

      expect(restored?.interfaceLocale, 'tr');
      expect(restored?.learningLanguageCode, 'en');
      expect(restored?.explanationLanguageCode, 'de');
      expect(restored?.contentLocale, 'en-GB');
      expect(restored?.level, 'B1');
      expect(restored?.dailyGoalMinutes, 20);
      expect(restored?.weeklyGoalMinutes, 140);
    });

    test('restores weekly goal from daily goal for older saved settings', () {
      final restored = UserLearningSettings.fromJson({
        'learningLanguageCode': 'en',
        'level': 'B1',
        'dailyGoalMinutes': 15,
      });
      expect(restored.weeklyGoalMinutes, 105);
    });

    test('rejects invalid weekly goals', () {
      expect(
        () => UserLearningSettings.fromJson({
          'learningLanguageCode': 'en',
          'level': 'A1',
          'dailyGoalMinutes': 10,
          'weeklyGoalMinutes': 33,
        }),
        throwsFormatException,
      );
    });

    test('migrates legacy v1 settings and preserves learner choices', () async {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        'wordmaster.user_settings.v1',
        jsonEncode({
          'learningLanguageCode': 'en',
          'level': 'A2',
          'dailyGoalMinutes': 15,
        }),
      );
      final repository = SharedPreferencesUserSettingsRepository(preferences);

      final restored = await repository.load();

      expect(restored?.learningLanguageCode, 'en');
      expect(restored?.interfaceLocale, 'tr');
      expect(restored?.explanationLanguageCode, 'tr');
      expect(restored?.contentLocale, 'en');
      expect(preferences.getString('wordmaster.user_settings.v2'), isNotNull);
    });

    test('returns null when no learner settings exist', () async {
      final preferences = await SharedPreferences.getInstance();
      final repository = SharedPreferencesUserSettingsRepository(preferences);

      expect(await repository.load(), isNull);
    });

    test('rejects unsupported daily goals in stored settings', () async {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        'wordmaster.user_settings.v2',
        '{"interfaceLocale":"tr","learningLanguageCode":"en","explanationLanguageCode":"tr","contentLocale":"en","level":"A1","dailyGoalMinutes":99}',
      );
      final repository = SharedPreferencesUserSettingsRepository(preferences);

      expect(await repository.load(), isNull);
    });

    test('rejects malformed locale tags', () {
      expect(
        () => UserLearningSettings.fromJson({
          'interfaceLocale': 'tr_TR',
          'learningLanguageCode': 'en',
          'explanationLanguageCode': 'tr',
          'contentLocale': 'en',
          'level': 'A1',
          'dailyGoalMinutes': 10,
        }),
        throwsFormatException,
      );
    });
  });
}
