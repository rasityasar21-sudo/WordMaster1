import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wordmaster/data/guest_progress_merge_service.dart';
import 'package:wordmaster/data/sqlite_progress_repository.dart';
import 'package:wordmaster/learning_engine.dart';

void main() {
  late Directory tempDirectory;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('wordmaster_guest_merge_');
  });

  tearDown(() async {
    await tempDirectory.delete(recursive: true);
  });

  test('requires consent and imports guest events as pending account events', () async {
    final guest = await SqliteProgressRepository.open(
      databasePath: p.join(tempDirectory.path, 'guest.db'),
    );
    final account = await SqliteProgressRepository.open(
      databasePath: p.join(tempDirectory.path, 'account.db'),
    );
    await account.bindToAccount('account-123');

    await guest.completeActivity(
      activity: LearningActivityType.grammarLesson,
      activityId: 'guest-grammar-lesson',
      completedAt: DateTime(2026, 12, 30),
    );

    final service = GuestProgressMergeService(
      guestRepository: guest,
      accountRepository: account,
      accountUserId: 'account-123',
    );

    final preview = await service.preview();
    expect(preview.canMerge, isTrue);
    expect(preview.activityCompletions, 1);
    expect((await account.load()).totalXp, 0);

    await expectLater(
      service.confirmAndImport(userConfirmed: false),
      throwsStateError,
    );
    expect((await account.load()).totalXp, 0);

    final imported = await service.confirmAndImport(userConfirmed: true);
    expect(imported, 1);
    expect((await account.load()).totalXp, 25);
    expect(await account.pendingEventCount, 1);
    expect(await guest.pendingEventCount, 1);

    await guest.close();
    await account.close();
  });

  test('rejects import when the target account does not own the database', () async {
    final guest = await SqliteProgressRepository.open(
      databasePath: p.join(tempDirectory.path, 'guest.db'),
    );
    final account = await SqliteProgressRepository.open(
      databasePath: p.join(tempDirectory.path, 'account.db'),
    );
    await account.bindToAccount('actual-owner');
    final service = GuestProgressMergeService(
      guestRepository: guest,
      accountRepository: account,
      accountUserId: 'different-user',
    );

    await expectLater(service.preview(), throwsA(isA<ProgressAccountMismatchException>()));

    await guest.close();
    await account.close();
  });
}
