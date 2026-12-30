import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wordmaster/data/cloud_progress_event_repository.dart';
import 'package:wordmaster/data/progress_event_sync_service.dart';
import 'package:wordmaster/data/progress_sync_event.dart';
import 'package:wordmaster/data/sqlite_progress_repository.dart';
import 'package:wordmaster/learning_engine.dart';

class FakeCloudEvents implements CloudProgressEventRepository {
  String currentUserId = 'test-user';
  bool shouldFail = false;
  int? failOnCall;
  int calls = 0;
  final uploaded = <String>{};
  final cloudEvents = <String, ProgressSyncEvent>{};
  DateTime? lastReceivedAfter;
  int downloadCalls = 0;

  @override
  Future<void> uploadEvents(List<ProgressSyncEvent> events) async {
    calls++;
    if (shouldFail || calls == failOnCall) throw StateError('network unavailable');
    uploaded.addAll(events.map((event) => event.id));
    for (final event in events) {
      cloudEvents[event.id] = event;
    }
  }

  @override
  Future<List<ProgressSyncEvent>> loadEvents({DateTime? receivedAfter}) async {
    downloadCalls++;
    lastReceivedAfter = receivedAfter;
    return List.unmodifiable(cloudEvents.values);
  }
}

void main() {
  late Directory directory;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('wordmaster_event_sync_');
  });

  tearDown(() async {
    await directory.delete(recursive: true);
  });

  test('acknowledges events only after cloud upload succeeds', () async {
    final local = await SqliteProgressRepository.open(
      databasePath: p.join(directory.path, 'progress.db'),
    );
    await local.bindToAccount('test-user');
    await local.recordLearningResult(
      sessionId: 'lesson-1',
      activity: LearningActivityType.grammarLesson,
      itemsCompleted: 4,
      correctAnswers: 3,
      completedAt: DateTime.utc(2026, 12, 30),
    );

    final cloud = FakeCloudEvents()..shouldFail = true;
    final service = ProgressEventSyncService(
      localRepository: local,
      cloudRepository: cloud,
    );

    await expectLater(service.syncPendingEvents(), throwsStateError);
    expect(await local.pendingEventCount, 1);

    cloud.shouldFail = false;
    final result = await service.syncPendingEvents();
    expect(result.uploadedCount, 1);
    expect(await local.pendingEventCount, 0);
    expect(cloud.uploaded, hasLength(1));
    await local.close();
  });

  test('keeps failed later batch pending after earlier batch succeeds', () async {
    final local = await SqliteProgressRepository.open(
      databasePath: p.join(directory.path, 'batched.db'),
    );
    await local.bindToAccount('test-user');
    for (var i = 0; i < 3; i++) {
      await local.recordLearningResult(
        sessionId: 'batch-$i',
        activity: LearningActivityType.vocabularyLesson,
        itemsCompleted: 1,
        correctAnswers: 1,
        completedAt: DateTime.utc(2026, 12, 30),
      );
    }
    final cloud = FakeCloudEvents()..failOnCall = 2;
    final service = ProgressEventSyncService(
      localRepository: local,
      cloudRepository: cloud,
      batchSize: 2,
    );
    await expectLater(service.syncPendingEvents(), throwsStateError);
    expect(cloud.uploaded, hasLength(2));
    expect(await local.pendingEventCount, 1);
    await local.close();
  });

  test('downloads and merges remote device events once', () async {
    final local = await SqliteProgressRepository.open(
      databasePath: p.join(directory.path, 'remote.db'),
    );
    await local.bindToAccount('test-user');
    final remote = ProgressSyncEvent(
      id: 'remote-event-1',
      deviceId: 'another-device',
      type: 'learning_result_recorded',
      occurredAt: DateTime.utc(2026, 12, 31, 1),
      payload: {
        'sessionId': 'remote-session-1',
        'activity': 'grammarLesson',
        'itemsCompleted': 5,
        'correctAnswers': 4,
        'completedAt': DateTime.utc(2026, 12, 31, 1).toIso8601String(),
        'localDateKey': '2026-12-30',
      },
    );
    final cloud = FakeCloudEvents()
      ..cloudEvents[remote.id] = remote;
    final service = ProgressEventSyncService(
      localRepository: local,
      cloudRepository: cloud,
    );

    final first = await service.syncPendingEvents();
    expect(first.downloadedCount, 1);
    expect((await local.load()).statsFor(DateTime(2026, 12, 30))
        .grammarQuestionsAnswered, 5);

    final second = await service.syncPendingEvents();
    expect(second.downloadedCount, 0);
    expect((await local.load()).statsFor(DateTime(2026, 12, 30))
        .grammarQuestionsAnswered, 5);
    await local.close();
  });

  test('reconciles streaks when older events arrive after newer local events', () async {
    final local = await SqliteProgressRepository.open(
      databasePath: p.join(directory.path, 'streak-merge.db'),
    );
    await local.bindToAccount('test-user');
    final today = DateTime.now();
    final localDay = DateTime(today.year, today.month, today.day, 12);
    await local.completeActivity(
      activity: LearningActivityType.grammarLesson,
      activityId: 'local-today',
      completedAt: localDay,
    );

    final cloud = FakeCloudEvents();
    for (var offset = 2; offset >= 1; offset--) {
      final remoteDay = localDay.subtract(Duration(days: offset));
      final dayKey = '${remoteDay.year.toString().padLeft(4, '0')}-${remoteDay.month.toString().padLeft(2, '0')}-${remoteDay.day.toString().padLeft(2, '0')}';
      final event = ProgressSyncEvent(
        id: 'remote-completion-$offset',
        deviceId: 'other-device',
        type: 'activity_completed',
        occurredAt: remoteDay.toUtc(),
        payload: {
          'activity': 'grammarLesson',
          'activityId': 'remote-day-$offset',
          'xpAwarded': XpPolicy.pointsFor(LearningActivityType.grammarLesson),
          'completedAt': remoteDay.toIso8601String(),
          'localDateKey': dayKey,
        },
      );
      cloud.cloudEvents[event.id] = event;
    }

    final service = ProgressEventSyncService(
      localRepository: local,
      cloudRepository: cloud,
    );
    await service.syncPendingEvents();

    final progress = await local.load();
    expect(progress.currentStreak, 3);
    expect(progress.longestStreak, 3);
    await local.close();
  });

  test('persists an overlap-safe incremental sync cursor', () async {
    final path = p.join(directory.path, 'cursor.db');
    var local = await SqliteProgressRepository.open(databasePath: path);
    await local.bindToAccount('test-user');
    final cloud = FakeCloudEvents();
    final service = ProgressEventSyncService(
      localRepository: local,
      cloudRepository: cloud,
    );

    await service.syncPendingEvents();
    final firstCursor = await local.loadLastCloudEventSyncAt();
    expect(firstCursor, isNotNull);

    await service.syncPendingEvents();
    expect(cloud.downloadCalls, 2);
    expect(cloud.lastReceivedAfter, isNotNull);
    expect(cloud.lastReceivedAfter!.isBefore(firstCursor!), isTrue);

    await local.close();
    local = await SqliteProgressRepository.open(databasePath: path);
    expect(await local.loadLastCloudEventSyncAt(), isNotNull);
    await local.close();
  });

  test('serializes concurrent learning result writes without lost updates', () async {
    final local = await SqliteProgressRepository.open(
      databasePath: p.join(directory.path, 'concurrent-writes.db'),
    );
    await local.bindToAccount('test-user');

    await Future.wait(List.generate(10, (index) {
      return local.recordLearningResult(
        sessionId: 'parallel-session-$index',
        activity: LearningActivityType.grammarLesson,
        itemsCompleted: 3,
        correctAnswers: 2,
        completedAt: DateTime.utc(2026, 12, 30),
      );
    }));

    final progress = await local.load();
    expect(progress.recordedLearningSessionIds, hasLength(10));
    expect(progress.statsFor(DateTime(2026, 12, 30)).grammarQuestionsAnswered, 30);
    expect(await local.pendingEventCount, 10);
    await local.close();
  });

  test('deduplicates concurrent submissions with the same session ID', () async {
    final local = await SqliteProgressRepository.open(
      databasePath: p.join(directory.path, 'duplicate-session.db'),
    );
    await local.bindToAccount('test-user');

    await Future.wait(List.generate(8, (_) {
      return local.recordLearningResult(
        sessionId: 'same-session',
        activity: LearningActivityType.grammarLesson,
        itemsCompleted: 4,
        correctAnswers: 3,
        completedAt: DateTime.utc(2026, 12, 30),
      );
    }));

    final progress = await local.load();
    expect(progress.recordedLearningSessionIds, {'same-session'});
    expect(progress.statsFor(DateTime(2026, 12, 30)).grammarQuestionsAnswered, 4);
    expect(await local.pendingEventCount, 1);
    await local.close();
  });

  test('rejects a duplicate event ID with a different payload', () async {
    final local = await SqliteProgressRepository.open(
      databasePath: p.join(directory.path, 'event-conflict.db'),
    );
    await local.bindToAccount('test-user');
    await local.recordLearningResult(
      sessionId: 'conflict-session',
      activity: LearningActivityType.grammarLesson,
      itemsCompleted: 2,
      correctAnswers: 2,
      completedAt: DateTime.utc(2026, 12, 30),
    );
    final cloud = FakeCloudEvents();
    final event = (await local.loadPendingEvents()).single;
    await cloud.uploadEvents([event]);
    cloud.cloudEvents[event.id] = ProgressSyncEvent(
      id: event.id,
      deviceId: event.deviceId,
      type: event.type,
      occurredAt: event.occurredAt,
      payload: {...event.payload, 'itemsCompleted': 999},
    );

    await expectLater(
      local.mergeRemoteEvents(cloud.cloudEvents.values),
      throwsA(isA<ProgressEventIdConflictException>()),
    );
    expect(await local.pendingEventCount, 1);
    expect(
      (await local.load()).dailyLearningStats.values
          .fold<int>(0, (sum, day) => sum + day.grammarQuestionsAnswered),
      2,
    );
    await local.close();
  });

  test('blocks syncing local progress into a different account', () async {
    final local = await SqliteProgressRepository.open(
      databasePath: p.join(directory.path, 'account-bound.db'),
    );
    await local.bindToAccount('account-a');
    await local.recordLearningResult(
      sessionId: 'private-session',
      activity: LearningActivityType.grammarLesson,
      itemsCompleted: 2,
      correctAnswers: 2,
      completedAt: DateTime.utc(2026, 12, 30),
    );

    final cloud = FakeCloudEvents()..currentUserId = 'account-b';
    final service = ProgressEventSyncService(
      localRepository: local,
      cloudRepository: cloud,
    );

    await expectLater(
      service.syncPendingEvents(),
      throwsA(isA<ProgressAccountMismatchException>()),
    );
    expect(cloud.uploaded, isEmpty);
    expect(await local.pendingEventCount, 1);
    await local.close();
  });

  test('does not let sync claim an unbound guest profile', () async {
    final local = await SqliteProgressRepository.open(
      databasePath: p.join(directory.path, 'unbound-guest.db'),
    );
    await local.recordLearningResult(
      sessionId: 'guest-session',
      activity: LearningActivityType.grammarLesson,
      itemsCompleted: 2,
      correctAnswers: 1,
      completedAt: DateTime.utc(2026, 12, 30),
    );
    final cloud = FakeCloudEvents();
    final service = ProgressEventSyncService(
      localRepository: local,
      cloudRepository: cloud,
    );

    await expectLater(
      service.syncPendingEvents(),
      throwsA(isA<ProgressAccountMismatchException>()),
    );
    expect(cloud.uploaded, isEmpty);
    expect(await local.pendingEventCount, 1);
    await local.close();
  });

  test('empty outbox makes no cloud upload', () async {
    final local = await SqliteProgressRepository.open(
      databasePath: p.join(directory.path, 'progress.db'),
    );
    await local.bindToAccount('test-user');
    final cloud = FakeCloudEvents();
    final service = ProgressEventSyncService(
      localRepository: local,
      cloudRepository: cloud,
    );
    final result = await service.syncPendingEvents();
    expect(result.uploadedCount, 0);
    expect(cloud.uploaded, isEmpty);
    await local.close();
  });
}
