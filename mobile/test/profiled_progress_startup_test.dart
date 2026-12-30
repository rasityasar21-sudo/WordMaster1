import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wordmaster/data/profiled_progress_startup.dart';
import 'package:wordmaster/data/sqlite_progress_repository.dart';
import 'package:wordmaster/learning_engine.dart';
import 'package:wordmaster/progress_repository.dart';

void main() {
  late Directory tempDirectory;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('wordmaster_profiles_startup_');
  });

  tearDown(() async {
    await tempDirectory.delete(recursive: true);
  });

  String legacyPath() => p.join(tempDirectory.path, 'wordmaster_progress.db');

  String registryPath() => p.join(tempDirectory.path, 'wordmaster_profiles.db');

  Future<void> createLegacyProgress({String? accountId}) async {
    final legacy = await SqliteProgressRepository.open(databasePath: legacyPath());
    await legacy.recordLearningResult(
      sessionId: 'legacy-session',
      activity: LearningActivityType.grammarLesson,
      itemsCompleted: 5,
      correctAnswers: 4,
      completedAt: DateTime.utc(2026, 12, 30),
    );
    if (accountId != null) await legacy.bindToAccount(accountId);
    await legacy.close();
  }

  test('keeps unbound legacy progress in guest when another account signs in', () async {
    await createLegacyProgress();

    final startup = await ProfiledProgressStartup.open(
      authUserId: 'account-b',
      accountDisplayName: 'Account B',
      registryDatabasePath: registryPath(),
      legacyDatabasePath: legacyPath(),
    );

    expect(startup.activeProfile.authUserId, 'account-b');
    await startup.progressRepository.assertBoundToAccount('account-b');
    expect(
      (await startup.progressRepository.load())
          .statsFor(DateTime(2026, 12, 30)).grammarQuestionsAnswered,
      0,
    );

    final guest = await startup.registry.openOrCreateGuest();
    final guestRepository = await SqliteProgressRepository.open(
      databasePath: startup.registry.progressDatabasePathFor(guest),
    );
    expect(
      (await guestRepository.load())
          .statsFor(DateTime(2026, 12, 30)).grammarQuestionsAnswered,
      5,
    );
    await expectLater(
      guestRepository.assertBoundToAccount('account-b'),
      throwsA(isA<ProgressAccountMismatchException>()),
    );

    await guestRepository.close();
    await startup.progressRepository.close();
    await startup.registry.close();
  });

  test('keeps account-bound legacy progress with its original owner', () async {
    await createLegacyProgress(accountId: 'account-a');

    final startup = await ProfiledProgressStartup.open(
      authUserId: 'account-b',
      accountDisplayName: 'Account B',
      registryDatabasePath: registryPath(),
      legacyDatabasePath: legacyPath(),
    );

    expect(startup.activeProfile.authUserId, 'account-b');
    expect(
      (await startup.progressRepository.load())
          .statsFor(DateTime(2026, 12, 30)).grammarQuestionsAnswered,
      0,
    );

    final accountA = await startup.registry.openOrCreateAccount(
      authUserId: 'account-a',
      displayName: 'Account A',
    );
    final accountARepository = await SqliteProgressRepository.open(
      databasePath: startup.registry.progressDatabasePathFor(accountA),
    );
    expect(
      (await accountARepository.load())
          .statsFor(DateTime(2026, 12, 30)).grammarQuestionsAnswered,
      5,
    );

    await accountARepository.close();
    await startup.progressRepository.close();
    await startup.registry.close();
  });

  test('imports SharedPreferences-era snapshot into guest, not signed-in account', () async {
    final oldInMemory = InMemoryProgressRepository();
    await oldInMemory.recordLearningResult(
      sessionId: 'prefs-session',
      activity: LearningActivityType.vocabularyLesson,
      itemsCompleted: 3,
      correctAnswers: 2,
      completedAt: DateTime.utc(2026, 12, 30),
    );

    final startup = await ProfiledProgressStartup.open(
      authUserId: 'account-c',
      accountDisplayName: 'Account C',
      legacyProgress: await oldInMemory.load(),
      registryDatabasePath: registryPath(),
      legacyDatabasePath: legacyPath(),
    );

    expect(
      (await startup.progressRepository.load())
          .statsFor(DateTime(2026, 12, 30)).vocabularyWordsReviewed,
      0,
    );
    final guest = await startup.registry.openOrCreateGuest();
    final guestRepository = await SqliteProgressRepository.open(
      databasePath: startup.registry.progressDatabasePathFor(guest),
    );
    expect(
      (await guestRepository.load())
          .statsFor(DateTime(2026, 12, 30)).vocabularyWordsReviewed,
      3,
    );

    await guestRepository.close();
    await startup.progressRepository.close();
    await startup.registry.close();
  });
}
