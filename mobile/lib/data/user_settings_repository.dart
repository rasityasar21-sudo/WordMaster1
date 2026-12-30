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

  static const _storageKey = 'wordmaster.user_settings.v1';
  final SharedPreferences _preferences;

  @override
  Future<UserLearningSettings?> load() async {
    final raw = _preferences.getString(_storageKey);
    if (raw == null) return null;
    try {
      return UserLearningSettings.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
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
