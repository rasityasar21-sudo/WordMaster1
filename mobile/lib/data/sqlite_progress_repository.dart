import 'dart:convert';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../learning_engine.dart';
import '../progress_repository.dart';
import 'progress_sync_event.dart';

class ProgressEventIdConflictException implements Exception {
  const ProgressEventIdConflictException(this.eventId);

  final String eventId;

  @override
  String toString() => 'Conflicting payload for progress event: $eventId';
}

class ProgressSessionIdConflictException implements Exception {
  const ProgressSessionIdConflictException(this.sessionId, this.eventType);

  final String sessionId;
  final String eventType;

  @override
  String toString() =>
      'Conflicting payloads for $eventType session: $sessionId';
}

class ProgressAccountMismatchException implements Exception {
  const ProgressAccountMismatchException();

  @override
  String toString() =>
      'Bu yerel profil etkin hesaba bağlı değil veya başka bir hesaba ait. '
      'Veriler açık onay olmadan hesaplar arasında aktarılamaz.';
}

/// SQLite-backed progress repository. Snapshot and corresponding event are
/// committed in the same SQLite transaction.
class SqliteProgressRepository implements ProgressRepository {
  SqliteProgressRepository._(this._database, this._deviceId, this._delegate);

  final Database _database;
  final String _deviceId;
  InMemoryProgressRepository _delegate;
  Future<void> _writeQueue = Future<void>.value();

  Future<T> _serializeWrite<T>(Future<T> Function() operation) {
    final result = _writeQueue.then((_) => operation());
    _writeQueue = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  static Future<SqliteProgressRepository> open({
    String? databasePath,
    LearnerProgress? legacyProgress,
  }) async {
    final path = databasePath ??
        p.join(await getDatabasesPath(), 'wordmaster_progress.db');
    final database = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE progress_snapshot (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            snapshot_json TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE progress_events (
            id TEXT PRIMARY KEY,
            event_json TEXT NOT NULL,
            uploaded_at TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE app_metadata (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
      },
    );
    return createWithDatabase(database, legacyProgress: legacyProgress);
  }

  static Future<SqliteProgressRepository> createWithDatabase(
    Database database, {
    LearnerProgress? legacyProgress,
  }) async {
    final metadata = await database.query(
      'app_metadata',
      where: 'key = ?',
      whereArgs: ['installation_id'],
      limit: 1,
    );
    var deviceId = metadata.isEmpty ? null : metadata.first['value'] as String;
    if (deviceId == null || deviceId.isEmpty) {
      deviceId = _newId();
      await database.insert(
        'app_metadata',
        {'key': 'installation_id', 'value': deviceId},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    final rows = await database.query(
      'progress_snapshot',
      where: 'id = 1',
      limit: 1,
    );
    LearnerProgress? initial;
    if (rows.isNotEmpty) {
      initial = LearnerProgress.fromJson(
        jsonDecode(rows.first['snapshot_json'] as String)
            as Map<String, dynamic>,
      );
    } else if (legacyProgress != null) {
      initial = legacyProgress;
      await database.insert('progress_snapshot', {
        'id': 1,
        'snapshot_json': jsonEncode(legacyProgress.toJson()),
      });
    }
    return SqliteProgressRepository._(
      database,
      deviceId,
      InMemoryProgressRepository(initial: initial),
    );
  }

  static String _newId() {
    final random = Random.secure();
    return List<int>.generate(16, (_) => random.nextInt(256))
        .map((value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  Future<void> _commit(LearnerProgress progress, String type,
      Map<String, Object?> payload) async {
    final event = ProgressSyncEvent(
      id: _newId(),
      deviceId: _deviceId,
      type: type,
      occurredAt: DateTime.now().toUtc(),
      payload: payload,
    );
    await _database.transaction((txn) async {
      await txn.insert(
        'progress_snapshot',
        {'id': 1, 'snapshot_json': jsonEncode(progress.toJson())},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert(
        'progress_events',
        {'id': event.id, 'event_json': jsonEncode(event.toJson())},
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    });
  }

  /// Returns the complete local event history for a read-only merge preview.
  /// Callers must not upload these events under a different account unless the
  /// user explicitly confirms a separately implemented merge operation.
  Future<List<ProgressSyncEvent>> loadAllEvents() async {
    final rows = await _database.query(
      'progress_events',
      orderBy: 'rowid ASC',
    );
    return List.unmodifiable(rows.map((row) =>
        ProgressSyncEvent.fromJson(
          jsonDecode(row['event_json'] as String) as Map<String, dynamic>,
        )));
  }

  Future<List<ProgressSyncEvent>> loadPendingEvents() async {
    final rows = await _database.query(
      'progress_events',
      where: 'uploaded_at IS NULL',
      orderBy: 'rowid ASC',
    );
    return List.unmodifiable(rows.map((row) =>
        ProgressSyncEvent.fromJson(
          jsonDecode(row['event_json'] as String) as Map<String, dynamic>,
        )));
  }

  Future<void> markEventsUploaded(
    Iterable<String> eventIds, {
    DateTime? uploadedAt,
  }) async {
    final ids = eventIds.toSet().toList();
    if (ids.isEmpty) return;
    final timestamp = (uploadedAt ?? DateTime.now()).toUtc().toIso8601String();
    await _database.transaction((txn) async {
      for (final id in ids) {
        await txn.update(
          'progress_events',
          {'uploaded_at': timestamp},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    });
  }

  /// Confirms that this database is still a guest profile before export.
  Future<void> assertUnboundGuestProfile() async {
    final rows = await _database.query(
      'app_metadata',
      where: 'key = ?',
      whereArgs: ['sync_account_id'],
      limit: 1,
    );
    if (rows.isNotEmpty) {
      throw const ProgressAccountMismatchException();
    }
  }

  Future<void> bindToAccount(String userId) async {
    if (userId.isEmpty) {
      throw ArgumentError.value(userId, 'userId', 'Must not be empty.');
    }
    final rows = await _database.query(
      'app_metadata',
      where: 'key = ?',
      whereArgs: ['sync_account_id'],
      limit: 1,
    );
    if (rows.isEmpty) {
      await _database.insert(
        'app_metadata',
        {'key': 'sync_account_id', 'value': userId},
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
      return;
    }
    final existingUserId = rows.first['value'] as String;
    if (existingUserId != userId) {
      throw ProgressAccountMismatchException();
    }
  }

  /// Verifies an existing account association without claiming an unbound
  /// guest profile. Only explicit account-profile setup may call bindToAccount.
  Future<void> assertBoundToAccount(String userId) async {
    if (userId.isEmpty) {
      throw ArgumentError.value(userId, 'userId', 'Must not be empty.');
    }
    final rows = await _database.query(
      'app_metadata',
      where: 'key = ?',
      whereArgs: ['sync_account_id'],
      limit: 1,
    );
    if (rows.isEmpty || rows.first['value'] != userId) {
      throw const ProgressAccountMismatchException();
    }
  }

  Future<DateTime?> loadLastCloudEventSyncAt() async {
    final rows = await _database.query(
      'app_metadata',
      where: 'key = ?',
      whereArgs: ['last_cloud_event_sync_at'],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return DateTime.tryParse(rows.first['value'] as String)?.toUtc();
  }

  Future<void> saveLastCloudEventSyncAt(DateTime timestamp) async {
    await _database.insert(
      'app_metadata',
      {
        'key': 'last_cloud_event_sync_at',
        'value': timestamp.toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  String _localDayKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  DateTime _dateFromPayload(Map<String, Object?> payload, String fallback) {
    final dayKey = payload['localDateKey'];
    if (dayKey is String) {
      final parsed = DateTime.tryParse(dayKey);
      if (parsed != null) {
        return DateTime(parsed.year, parsed.month, parsed.day);
      }
    }
    return DateTime.parse(fallback).toLocal();
  }

  LearnerProgress _reconcileStreakFromCompletions(LearnerProgress progress) {
    final activeDays = <DateTime>{};

    void addDay(DateTime date) {
      activeDays.add(DateTime.utc(date.year, date.month, date.day));
    }

    for (final key in progress.completedActivityKeys) {
      if (key.length < 10) continue;
      final parsed = DateTime.tryParse(key.substring(key.length - 10));
      if (parsed != null) addDay(parsed);
    }
    for (final entry in progress.dailyStudySeconds.entries) {
      final parsed = DateTime.tryParse(entry.key);
      if (parsed != null && entry.value > 0) addDay(parsed);
    }
    for (final entry in progress.dailyLearningStats.entries) {
      final parsed = DateTime.tryParse(entry.key);
      if (parsed != null && entry.value.hasActivity) addDay(parsed);
    }

    if (activeDays.isEmpty) return progress;
    final days = activeDays.toList()..sort();
    var run = 1;
    var longest = 1;
    for (var index = 1; index < days.length; index++) {
      final difference = days[index].difference(days[index - 1]).inDays;
      run = difference == 1 ? run + 1 : 1;
      if (run > longest) longest = run;
    }

    final latestDay = days.last;
    final existingLastDay = progress.lastStudyDate == null
        ? null
        : DateTime.utc(
            progress.lastStudyDate!.year,
            progress.lastStudyDate!.month,
            progress.lastStudyDate!.day,
          );
    final latestIsNewer = existingLastDay == null ||
        !latestDay.isBefore(existingLastDay);

    return LearnerProgress(
      totalXp: progress.totalXp,
      currentStreak: latestIsNewer ? run : progress.currentStreak,
      longestStreak: longest > progress.longestStreak
          ? longest
          : progress.longestStreak,
      lastStudyDate: latestIsNewer ? latestDay : progress.lastStudyDate,
      reviewStates: progress.reviewStates,
      completedActivityKeys: progress.completedActivityKeys,
      dailyStudySeconds: progress.dailyStudySeconds,
      recordedStudySessionIds: progress.recordedStudySessionIds,
      dailyLearningStats: progress.dailyLearningStats,
      recordedLearningSessionIds: progress.recordedLearningSessionIds,
    );
  }

  Future<Map<String, ProgressSyncEvent>> loadKnownEvents() async {
    final rows = await _database.query(
      'progress_events',
      columns: ['id', 'event_json'],
    );
    return {
      for (final row in rows)
        row['id'] as String: ProgressSyncEvent.fromJson(
          jsonDecode(row['event_json'] as String) as Map<String, dynamic>,
        ),
    };
  }

  Future<Set<String>> loadKnownEventIds() async =>
      (await loadKnownEvents()).keys.toSet();

  Object? _normalizePayload(Object? value) {
    if (value is Map) {
      final keys = value.keys.map((key) => key.toString()).toList()..sort();
      return {for (final key in keys) key: _normalizePayload(value[key])};
    }
    if (value is List) return value.map(_normalizePayload).toList();
    return value;
  }

  String? _sessionKey(ProgressSyncEvent event) {
    if (event.type != 'study_duration_recorded' &&
        event.type != 'learning_result_recorded') {
      return null;
    }
    final sessionId = event.payload['sessionId'];
    if (sessionId is! String || sessionId.isEmpty) return null;
    return '${event.type}:$sessionId';
  }

  /// Applies previously unseen events from other devices without creating
  /// duplicate outbound events. Snapshot and imported event IDs commit together.
  Future<int> mergeRemoteEvents(
    Iterable<ProgressSyncEvent> remoteEvents, {
    bool markAsUploaded = true,
  }) async {
    return _serializeWrite(() async {
    final knownEvents = await loadKnownEvents();
    final incoming = <ProgressSyncEvent>[];
    final sessionPayloads = <String, String>{};
    for (final event in knownEvents.values) {
      final key = _sessionKey(event);
      if (key != null) {
        sessionPayloads[key] =
            jsonEncode(_normalizePayload(event.payload));
      }
    }
    for (final event in remoteEvents) {
      final existing = knownEvents[event.id];
      if (existing != null) {
        if (existing.canonicalJson != event.canonicalJson) {
          throw ProgressEventIdConflictException(event.id);
        }
        continue;
      }
      final key = _sessionKey(event);
      if (key != null) {
        final payloadJson = jsonEncode(_normalizePayload(event.payload));
        final previousPayload = sessionPayloads[key];
        if (previousPayload != null && previousPayload != payloadJson) {
          final sessionId = event.payload['sessionId'] as String;
          throw ProgressSessionIdConflictException(sessionId, event.type);
        }
        sessionPayloads[key] = payloadJson;
      }
      incoming.add(event);
    }
    incoming.sort((a, b) {
        final timeOrder = a.occurredAt.compareTo(b.occurredAt);
        return timeOrder != 0 ? timeOrder : a.id.compareTo(b.id);
      });
    if (incoming.isEmpty) return 0;

    final before = await _delegate.load();
    final nextDelegate = InMemoryProgressRepository(initial: before);
    for (final event in incoming) {
      final payload = event.payload;
      switch (event.type) {
        case 'word_review_saved':
          final wordId = payload['wordId'];
          if (wordId is! String || wordId.isEmpty) {
            throw const FormatException('Remote word review has no wordId.');
          }
          final rawReviewedAt = payload['lastReviewedAt'];
          final reviewedAt = rawReviewedAt is String
              ? DateTime.parse(rawReviewedAt).toUtc()
              : event.occurredAt;
          final current = (await nextDelegate.load()).reviewStates[wordId];
          if (current?.lastReviewedAt != null &&
              !reviewedAt.isAfter(current!.lastReviewedAt!)) {
            break;
          }
          await nextDelegate.saveWordReview(WordReviewState(
            wordId: wordId,
            repetitions: (payload['repetitions'] as num?)?.toInt() ?? 0,
            intervalDays: (payload['intervalDays'] as num?)?.toInt() ?? 0,
            easeFactor: (payload['easeFactor'] as num?)?.toDouble() ?? 2.5,
            dueAt: payload['dueAt'] is String
                ? DateTime.parse(payload['dueAt'] as String).toUtc()
                : null,
            lastReviewedAt: reviewedAt,
            correctCount: (payload['correctCount'] as num?)?.toInt() ?? 0,
            againCount: (payload['againCount'] as num?)?.toInt() ?? 0,
          ));
          break;
        case 'study_duration_recorded':
          final sessionId = payload['sessionId'];
          final seconds = payload['seconds'];
          final completedAt = payload['completedAt'];
          if (sessionId is! String || seconds is! num ||
              completedAt is! String) {
            throw const FormatException('Remote study duration is invalid.');
          }
          await nextDelegate.recordStudyDuration(
            sessionId: sessionId,
            duration: Duration(seconds: seconds.toInt()),
            completedAt: _dateFromPayload(payload, completedAt),
          );
          break;
        case 'learning_result_recorded':
          final sessionId = payload['sessionId'];
          final activityName = payload['activity'];
          final items = payload['itemsCompleted'];
          final correct = payload['correctAnswers'];
          final completedAt = payload['completedAt'];
          if (sessionId is! String || activityName is! String ||
              items is! num || correct is! num || completedAt is! String) {
            throw const FormatException('Remote learning result is invalid.');
          }
          final matchingActivities = LearningActivityType.values
              .where((value) => value.name == activityName)
              .toList(growable: false);
          if (matchingActivities.isEmpty) {
            throw FormatException('Unknown learning activity: $activityName');
          }
          final activity = matchingActivities.first;
          Map<String, GrammarTopicPerformance> parseSkillResults(Object? raw) {
            if (raw is! Map) return const {};
            final results = <String, GrammarTopicPerformance>{};
            for (final entry in raw.entries) {
              if (entry.key is! String || entry.value is! Map) continue;
              final id = (entry.key as String).trim();
              if (id.isEmpty) continue;
              final values = Map<String, dynamic>.from(entry.value as Map);
              results[id] = GrammarTopicPerformance(
                topicId: id,
                attempts: (values['attempts'] as num?)?.toInt() ?? 0,
                correct: (values['correct'] as num?)?.toInt() ?? 0,
              );
            }
            return results;
          }
          await nextDelegate.recordLearningResult(
            sessionId: sessionId,
            activity: activity,
            itemsCompleted: items.toInt(),
            correctAnswers: correct.toInt(),
            completedAt: _dateFromPayload(payload, completedAt),
            grammarTopicId: payload['grammarTopicId'] is String
                ? payload['grammarTopicId'] as String
                : null,
            readingSkillResults: parseSkillResults(payload['readingSkillResults']),
            listeningSkillResults: parseSkillResults(payload['listeningSkillResults']),
          );
          break;
        case 'activity_completed':
          final activityName = payload['activity'];
          final activityId = payload['activityId'];
          final completedAt = payload['completedAt'];
          if (activityName is! String || activityId is! String ||
              completedAt is! String) {
            throw const FormatException('Remote activity completion is invalid.');
          }
          final matchingActivities = LearningActivityType.values
              .where((value) => value.name == activityName)
              .toList(growable: false);
          if (matchingActivities.isEmpty) {
            throw FormatException('Unknown learning activity: $activityName');
          }
          final activity = matchingActivities.first;
          await nextDelegate.completeActivity(
            activity: activity,
            activityId: activityId,
            completedAt: _dateFromPayload(payload, completedAt),
          );
          break;
        default:
          throw FormatException('Unsupported progress event type: ${event.type}');
      }
    }

    final merged = _reconcileStreakFromCompletions(await nextDelegate.load());
    final importedAt = markAsUploaded
        ? DateTime.now().toUtc().toIso8601String()
        : null;
    await _database.transaction((txn) async {
      await txn.insert(
        'progress_snapshot',
        {'id': 1, 'snapshot_json': jsonEncode(merged.toJson())},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      for (final event in incoming) {
        await txn.insert(
          'progress_events',
          {
            'id': event.id,
            'event_json': jsonEncode(event.toJson()),
            'uploaded_at': importedAt,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });
    // Keep the in-memory snapshot identical to the reconciled snapshot
    // committed to SQLite; otherwise the current process reads stale streaks
    // until the repository is reopened.
    _delegate = InMemoryProgressRepository(initial: merged);
    return incoming.length;
  
    });
  }

  Future<int> get pendingEventCount async {
    final rows = await _database.rawQuery(
      'SELECT COUNT(*) AS count FROM progress_events WHERE uploaded_at IS NULL',
    );
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  @override
  Future<LearnerProgress> load() => _delegate.load();

  @override
  Future<void> saveWordReview(WordReviewState state) async {
    return _serializeWrite(() async {
    final before = await _delegate.load();
    try {
      await _delegate.saveWordReview(state);
      final next = await _delegate.load();
      await _commit(next, 'word_review_saved', {
        'wordId': state.wordId,
        'repetitions': state.repetitions,
        'intervalDays': state.intervalDays,
        'easeFactor': state.easeFactor,
        'dueAt': state.dueAt?.toUtc().toIso8601String(),
        'lastReviewedAt': state.lastReviewedAt?.toUtc().toIso8601String(),
        'correctCount': state.correctCount,
        'againCount': state.againCount,
      });
    } catch (_) {
      _delegate = InMemoryProgressRepository(initial: before);
      rethrow;
    }
  
    });
  }

  @override
  Future<LearnerProgress> recordStudyDuration({
    required String sessionId,
    required Duration duration,
    required DateTime completedAt,
  }) async {
    return _serializeWrite(() async {
    final before = await _delegate.load();
    try {
      final result = await _delegate.recordStudyDuration(
        sessionId: sessionId, duration: duration, completedAt: completedAt,
      );
      if (!before.recordedStudySessionIds.contains(sessionId) &&
          result.recordedStudySessionIds.contains(sessionId)) {
        await _commit(result, 'study_duration_recorded', {
          'sessionId': sessionId,
          'seconds': duration.inSeconds.clamp(0, 86400),
          'completedAt': completedAt.toUtc().toIso8601String(),
          'localDateKey': _localDayKey(completedAt),
        });
      }
      return result;
    } catch (_) {
      _delegate = InMemoryProgressRepository(initial: before);
      rethrow;
    }
  
    });
  }

  @override
  Future<LearnerProgress> recordLearningResult({
    required String sessionId,
    required LearningActivityType activity,
    required int itemsCompleted,
    required int correctAnswers,
    required DateTime completedAt,
    String? grammarTopicId,
    Map<String, GrammarTopicPerformance> readingSkillResults = const {},
    Map<String, GrammarTopicPerformance> listeningSkillResults = const {},
  }) async {
    return _serializeWrite(() async {
    final before = await _delegate.load();
    try {
      final result = await _delegate.recordLearningResult(
        sessionId: sessionId, activity: activity,
        itemsCompleted: itemsCompleted, correctAnswers: correctAnswers,
        completedAt: completedAt, grammarTopicId: grammarTopicId,
        readingSkillResults: readingSkillResults,
        listeningSkillResults: listeningSkillResults,
      );
      if (!before.recordedLearningSessionIds.contains(sessionId) &&
          result.recordedLearningSessionIds.contains(sessionId)) {
        await _commit(result, 'learning_result_recorded', {
          'sessionId': sessionId,
          'activity': activity.name,
          'itemsCompleted': itemsCompleted,
          'correctAnswers': correctAnswers,
          if (grammarTopicId != null && grammarTopicId.trim().isNotEmpty)
            'grammarTopicId': grammarTopicId.trim(),
          if (readingSkillResults.isNotEmpty)
            'readingSkillResults': readingSkillResults.map((key, value) => MapEntry(
              key,
              {'attempts': value.attempts, 'correct': value.correct},
            )),
          if (listeningSkillResults.isNotEmpty)
            'listeningSkillResults': listeningSkillResults.map((key, value) => MapEntry(
              key,
              {'attempts': value.attempts, 'correct': value.correct},
            )),
          'completedAt': completedAt.toUtc().toIso8601String(),
          'localDateKey': _localDayKey(completedAt),
        });
      }
      return result;
    } catch (_) {
      _delegate = InMemoryProgressRepository(initial: before);
      rethrow;
    }
  
    });
  }

  @override
  Future<ActivityCompletion> completeActivity({
    required LearningActivityType activity,
    required String activityId,
    required DateTime completedAt,
  }) async {
    return _serializeWrite(() async {
    final before = await _delegate.load();
    try {
      final result = await _delegate.completeActivity(
        activity: activity, activityId: activityId, completedAt: completedAt,
      );
      if (result.xpAwarded > 0) {
        await _commit(result.progress, 'activity_completed', {
          'activity': activity.name,
          'activityId': activityId,
          'xpAwarded': result.xpAwarded,
          'completedAt': completedAt.toUtc().toIso8601String(),
          'localDateKey': _localDayKey(completedAt),
        });
      }
      return result;
    } catch (_) {
      _delegate = InMemoryProgressRepository(initial: before);
      rethrow;
    }
  
    });
  }

  Future<void> close() => _database.close();
}
