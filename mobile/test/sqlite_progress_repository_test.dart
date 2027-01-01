import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wordmaster/data/sqlite_progress_repository.dart';
import 'package:wordmaster/data/progress_sync_event.dart';
import 'package:wordmaster/learning_engine.dart';

void main() {
  late Directory tempDirectory;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('wordmaster_db_test_');
  });

  tearDown(() async {
    await tempDirectory.delete(recursive: true);
  });

  test('stores progress snapshot and outbox event transactionally', () async {
    final path = p.join(tempDirectory.path, 'progress.db');
    final repository = await SqliteProgressRepository.open(databasePath: path);
    await repository.recordLearningResult(
      sessionId: 'grammar-lesson-1',
      activity: LearningActivityType.grammarLesson,
      itemsCompleted: 4,
      correctAnswers: 3,
      completedAt: DateTime.utc(2026, 12, 30),
    );
    expect((await repository.load()).statsFor(DateTime(2026, 12, 30)).grammarQuestionsAnswered, 4);
    expect(await repository.pendingEventCount, 1);
    final events = await repository.loadPendingEvents();
    expect(events.single.type, 'learning_result_recorded');
    await repository.close();

    final reopened = await SqliteProgressRepository.open(databasePath: path);
    final restored = await reopened.load();
    expect(restored.statsFor(DateTime(2026, 12, 30)).grammarCorrectAnswers, 3);
    expect(await reopened.pendingEventCount, 1);
    await reopened.close();
  });

  test('reconciles streak from merged study-time-only events', () async {
    final repository = await SqliteProgressRepository.open(
      databasePath: p.join(tempDirectory.path, 'progress.db'),
    );
    ProgressSyncEvent studyEvent(String id, String date) => ProgressSyncEvent(
      id: id,
      deviceId: 'remote-device',
      type: 'study_duration_recorded',
      occurredAt: DateTime.parse('${date}T12:00:00Z'),
      payload: {
        'sessionId': 'session-$id',
        'seconds': 900,
        'completedAt': '${date}T12:00:00Z',
        'localDateKey': date,
      },
    );

    await repository.mergeRemoteEvents([
      studyEvent('remote-day-1', '2027-01-10'),
      studyEvent('remote-day-2', '2027-01-11'),
      studyEvent('remote-day-3', '2027-01-12'),
    ]);

    final progress = await repository.load();
    expect(progress.currentStreak, 3);
    expect(progress.longestStreak, 3);
    expect(progress.dailyStudySeconds['2027-01-10'], 900);
    await repository.close();
  });

  test('rejects different payloads for the same synced session id', () async {
    final repository = await SqliteProgressRepository.open(
      databasePath: p.join(tempDirectory.path, 'progress.db'),
    );
    ProgressSyncEvent studyEvent({
      required String id,
      required int seconds,
    }) => ProgressSyncEvent(
      id: id,
      deviceId: 'remote-device',
      type: 'study_duration_recorded',
      occurredAt: DateTime.utc(2027, 1, 1, 12),
      payload: {
        'sessionId': 'shared-session-id',
        'seconds': seconds,
        'completedAt': '2027-01-01T12:00:00Z',
        'localDateKey': '2027-01-01',
      },
    );

    await repository.mergeRemoteEvents([
      studyEvent(id: 'remote-event-1', seconds: 900),
    ]);
    await expectLater(
      repository.mergeRemoteEvents([
        studyEvent(id: 'remote-event-2', seconds: 1200),
      ]),
      throwsA(isA<ProgressSessionIdConflictException>()),
    );

    final progress = await repository.load();
    expect(progress.dailyStudySeconds['2027-01-01'], 900);
    expect(await repository.pendingEventCount, 0);
    await repository.close();
  });

  test('merges identical session payloads from different devices once', () async {
    final repository = await SqliteProgressRepository.open(
      databasePath: p.join(tempDirectory.path, 'progress.db'),
    );
    ProgressSyncEvent studyEvent(String id, String deviceId) =>
        ProgressSyncEvent(
      id: id,
      deviceId: deviceId,
      type: 'study_duration_recorded',
      occurredAt: DateTime.utc(2027, 1, 2, 12),
      payload: {
        'sessionId': 'shared-identical-session',
        'seconds': 900,
        'completedAt': '2027-01-02T12:00:00Z',
        'localDateKey': '2027-01-02',
      },
    );

    final imported = await repository.mergeRemoteEvents([
      studyEvent('device-a-event', 'device-a'),
      studyEvent('device-b-event', 'device-b'),
    ]);

    final progress = await repository.load();
    expect(imported, 2);
    expect(progress.dailyStudySeconds['2027-01-02'], 900);
    expect(progress.recordedStudySessionIds, contains('shared-identical-session'));
    expect((await repository.loadAllEvents()).length, 2);
    await repository.close();
  });

  test('marks uploaded events without deleting their audit records', () async {
    final repository = await SqliteProgressRepository.open(
      databasePath: p.join(tempDirectory.path, 'progress.db'),
    );
    await repository.recordLearningResult(
      sessionId: 'vocab-1', activity: LearningActivityType.vocabularyLesson,
      itemsCompleted: 3, correctAnswers: 2,
      completedAt: DateTime.utc(2026, 12, 30),
    );
    final events = await repository.loadPendingEvents();
    await repository.markEventsUploaded(events.map((event) => event.id));
    expect(await repository.pendingEventCount, 0);
    await repository.close();
  });

  test('does not create a second event for an idempotent session', () async {
    final repository = await SqliteProgressRepository.open(
      databasePath: p.join(tempDirectory.path, 'progress.db'),
    );
    Future<void> record() => repository.recordLearningResult(
      sessionId: 'same-id', activity: LearningActivityType.vocabularyReview,
      itemsCompleted: 2, correctAnswers: 1,
      completedAt: DateTime.utc(2026, 12, 30),
    );
    await record();
    await record();
    expect(await repository.pendingEventCount, 1);
    await repository.close();
  });
}