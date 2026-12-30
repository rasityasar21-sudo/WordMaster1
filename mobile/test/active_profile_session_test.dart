import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wordmaster/data/active_profile_session.dart';
import 'package:wordmaster/data/local_profile_registry.dart';
import 'package:wordmaster/data/sqlite_progress_repository.dart';
import 'package:wordmaster/learning_engine.dart';

void main() {
  late Directory directory;
  late LocalProfileRegistry registry;
  late LocalLearningProfile guest;
  late SqliteProgressRepository repository;
  late ActiveProfileSession session;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('wordmaster_active_profile_');
    registry = await LocalProfileRegistry.open(
      databasePath: p.join(directory.path, 'profiles.db'),
    );
    guest = await registry.openOrCreateGuest();
    repository = await SqliteProgressRepository.open(
      databasePath: registry.progressDatabasePathFor(guest),
    );
    session = ActiveProfileSession(
      registry: registry,
      activeProfile: guest,
      progressRepository: repository,
    );
  });

  tearDown(() async {
    await session.close();
    await directory.delete(recursive: true);
  });

  test('switches guest to account and back without mixing progress', () async {
    await repository.recordLearningResult(
      sessionId: 'guest-session',
      activity: LearningActivityType.grammarLesson,
      itemsCompleted: 3,
      correctAnswers: 2,
      completedAt: DateTime.utc(2026, 12, 30),
    );

    final accountRepository = await session.switchToUser(
      authUserId: 'account-a',
      accountDisplayName: 'Account A',
    );
    expect(session.activeProfile.authUserId, 'account-a');
    expect((await accountRepository.load()).totalXp, 0);
    await accountRepository.recordLearningResult(
      sessionId: 'account-session',
      activity: LearningActivityType.grammarLesson,
      itemsCompleted: 4,
      correctAnswers: 3,
      completedAt: DateTime.utc(2026, 12, 30),
    );

    final guestRepository = await session.switchToUser(
      authUserId: null,
      accountDisplayName: 'Guest',
    );
    expect(session.activeProfile.isGuest, isTrue);
    expect(
      (await guestRepository.load())
          .recordedLearningSessionIds.contains('guest-session'),
      isTrue,
    );
    expect(
      (await guestRepository.load())
          .recordedLearningSessionIds.contains('account-session'),
      isFalse,
    );
  });

  test('waits for an active operation before closing the old database', () async {
    final started = Completer<void>();
    final release = Completer<void>();
    final operation = session.runExclusive((local) async {
      started.complete();
      await release.future;
      return local.load();
    });
    await started.future;

    var switched = false;
    final switchFuture = session.switchToUser(
      authUserId: 'account-b',
      accountDisplayName: 'Account B',
    ).then((value) {
      switched = true;
      return value;
    });

    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(switched, isFalse);
    release.complete();
    await operation;
    final next = await switchFuture;
    expect(switched, isTrue);
    expect(session.activeProfile.authUserId, 'account-b');
    expect(identical(next, session.progressRepository), isTrue);
  });

  test('same-profile switch does not reopen or close the repository', () async {
    final result = await session.switchToUser(
      authUserId: null,
      accountDisplayName: 'Guest',
    );
    expect(identical(result, repository), isTrue);
    expect(identical(session.progressRepository, repository), isTrue);
  });
}
