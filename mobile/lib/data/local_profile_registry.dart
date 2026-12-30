import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// A local learning-data boundary. The Supabase user ID is optional for guests
/// and is never used as a database filename.
class LocalLearningProfile {
  const LocalLearningProfile({
    required this.id,
    required this.displayName,
    required this.createdAt,
    required this.lastUsedAt,
    required this.isGuest,
    this.authUserId,
  });

  final String id;
  final String displayName;
  final DateTime createdAt;
  final DateTime lastUsedAt;
  final bool isGuest;
  final String? authUserId;

  factory LocalLearningProfile.fromMap(Map<String, Object?> row) {
    return LocalLearningProfile(
      id: row['id']! as String,
      displayName: row['display_name']! as String,
      createdAt: DateTime.parse(row['created_at']! as String).toUtc(),
      lastUsedAt: DateTime.parse(row['last_used_at']! as String).toUtc(),
      isGuest: (row['is_guest']! as int) == 1,
      authUserId: row['auth_user_id'] as String?,
    );
  }
}

/// Registry for isolated local profiles. Each profile gets a separate
/// progress database; profile switching never relabels an existing database.
class LocalProfileRegistry {
  LocalProfileRegistry._(this._database, this._databaseDirectory);

  final Database _database;
  final String _databaseDirectory;
  Future<void> _operationQueue = Future<void>.value();

  Future<T> _serialize<T>(Future<T> Function() operation) {
    final result = _operationQueue.then((_) => operation());
    _operationQueue = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  static Future<LocalProfileRegistry> open({String? databasePath}) async {
    final directory = await getDatabasesPath();
    final path = databasePath ?? p.join(directory, 'wordmaster_profiles.db');
    final database = await openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE local_profiles (
            id TEXT PRIMARY KEY,
            auth_user_id TEXT UNIQUE,
            display_name TEXT NOT NULL,
            is_guest INTEGER NOT NULL CHECK (is_guest IN (0, 1)),
            created_at TEXT NOT NULL,
            last_used_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE UNIQUE INDEX one_guest_profile_idx
          ON local_profiles(is_guest) WHERE is_guest = 1
        ''');
        await db.execute('''
          CREATE TABLE profile_registry_metadata (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('''
            CREATE UNIQUE INDEX one_guest_profile_idx
            ON local_profiles(is_guest) WHERE is_guest = 1
          ''');
        }
      },
    );
    return LocalProfileRegistry._(database, p.dirname(path));
  }

  static String _newId() {
    final random = Random.secure();
    return List<int>.generate(16, (_) => random.nextInt(256))
        .map((value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  Future<LocalLearningProfile?> get activeProfile async {
    final rows = await _database.rawQuery('''
      SELECT p.* FROM local_profiles p
      INNER JOIN profile_registry_metadata m
        ON m.value = p.id
      WHERE m.key = 'active_profile_id'
      LIMIT 1
    ''');
    return rows.isEmpty ? null : LocalLearningProfile.fromMap(rows.first);
  }

  Future<List<LocalLearningProfile>> listProfiles() async {
    final rows = await _database.query(
      'local_profiles',
      orderBy: 'last_used_at DESC, created_at ASC',
    );
    return List.unmodifiable(rows.map(LocalLearningProfile.fromMap));
  }

  Future<LocalLearningProfile> openOrCreateGuest({
    String displayName = 'Misafir',
  }) => _serialize(() async {
    final rows = await _database.query(
      'local_profiles',
      where: 'is_guest = 1',
      orderBy: 'last_used_at DESC',
      limit: 1,
    );
    if (rows.isNotEmpty) {
      final profile = LocalLearningProfile.fromMap(rows.first);
      return _activateProfile(profile.id);
    }
    return _createProfile(
      displayName: displayName,
      isGuest: true,
      authUserId: null,
    );
  });

  Future<LocalLearningProfile> openOrCreateAccount({
    required String authUserId,
    required String displayName,
  }) => _serialize(() async {
    if (authUserId.trim().isEmpty) {
      throw ArgumentError.value(authUserId, 'authUserId', 'Must not be empty.');
    }
    final rows = await _database.query(
      'local_profiles',
      where: 'auth_user_id = ?',
      whereArgs: [authUserId],
      limit: 1,
    );
    if (rows.isNotEmpty) {
      return _activateProfile(rows.first['id']! as String);
    }
    return _createProfile(
      displayName: displayName,
      isGuest: false,
      authUserId: authUserId,
    );
  });

  Future<LocalLearningProfile> _createProfile({
    required String displayName,
    required bool isGuest,
    required String? authUserId,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final profile = LocalLearningProfile(
      id: _newId(),
      displayName: displayName.trim().isEmpty
          ? (isGuest ? 'Misafir' : 'WordMaster hesabı')
          : displayName.trim(),
      createdAt: DateTime.parse(now),
      lastUsedAt: DateTime.parse(now),
      isGuest: isGuest,
      authUserId: authUserId,
    );
    await _database.transaction((txn) async {
      await txn.insert('local_profiles', {
        'id': profile.id,
        'auth_user_id': profile.authUserId,
        'display_name': profile.displayName,
        'is_guest': profile.isGuest ? 1 : 0,
        'created_at': now,
        'last_used_at': now,
      });
      await txn.insert(
        'profile_registry_metadata',
        {'key': 'active_profile_id', 'value': profile.id},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
    return profile;
  }

  Future<LocalLearningProfile> activateProfile(String profileId) =>
      _serialize(() => _activateProfile(profileId));

  Future<LocalLearningProfile> _activateProfile(String profileId) async {
    final rows = await _database.query(
      'local_profiles',
      where: 'id = ?',
      whereArgs: [profileId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw StateError('Local learning profile does not exist.');
    }
    final now = DateTime.now().toUtc().toIso8601String();
    await _database.transaction((txn) async {
      await txn.update(
        'local_profiles',
        {'last_used_at': now},
        where: 'id = ?',
        whereArgs: [profileId],
      );
      await txn.insert(
        'profile_registry_metadata',
        {'key': 'active_profile_id', 'value': profileId},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
    final refreshed = await _database.query(
      'local_profiles',
      where: 'id = ?',
      whereArgs: [profileId],
      limit: 1,
    );
    return LocalLearningProfile.fromMap(refreshed.single);
  }

  /// Deterministic, opaque filename for this profile's private progress DB.
  String progressDatabasePathFor(LocalLearningProfile profile) =>
      p.join(_databaseDirectory, 'wordmaster_profile_${profile.id}.db');

  Future<void> close() => _database.close();
}
