import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_learning_settings.dart';

abstract interface class UserSettingsRepository {
  Future<UserLearningSettings?> load();
  Future<void> save(UserLearningSettings settings);
}

class SharedPreferencesUserSettingsRepository
    implements UserSettingsRepository {
  SharedPreferencesUserSettingsRepository(this._preferences);

  static const _storageKey = 'wordmaster.user_settings.v2';
  static const _legacyStorageKey = 'wordmaster.user_settings.v1';
  final SharedPreferences _preferences;

  @override
  Future<UserLearningSettings?> load() async {
    final current = _preferences.getString(_storageKey);
    if (current != null) {
      try {
        return UserLearningSettings.fromJson(
          jsonDecode(current) as Map<String, dynamic>,
        );
      } on FormatException {
        return null;
      } on TypeError {
        return null;
      }
    }

    // Upgrade existing v1 settings without discarding the learner's choices.
    final legacy = _preferences.getString(_legacyStorageKey);
    if (legacy == null) return null;
    try {
      final settings = UserLearningSettings.fromJson(
        jsonDecode(legacy) as Map<String, dynamic>,
      );
      await save(settings);
      return settings;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  @override
  Future<void> save(UserLearningSettings settings) async {
    await _preferences.setString(_storageKey, jsonEncode(settings.toJson()));
  }
}

class InMemoryUserSettingsRepository implements UserSettingsRepository {
  UserLearningSettings? _settings;

  InMemoryUserSettingsRepository({UserLearningSettings? initial})
      : _settings = initial;

  @override
  Future<UserLearningSettings?> load() async => _settings;

  @override
  Future<void> save(UserLearningSettings settings) async {
    _settings = settings;
  }
}
