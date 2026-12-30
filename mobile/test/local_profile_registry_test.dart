import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wordmaster/data/local_profile_registry.dart';

void main() {
  late Directory tempDirectory;
  late LocalProfileRegistry registry;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('wordmaster_profiles_');
    registry = await LocalProfileRegistry.open(
      databasePath: p.join(tempDirectory.path, 'registry.db'),
    );
  });

  tearDown(() async {
    await registry.close();
    await tempDirectory.delete(recursive: true);
  });

  test('creates and reopens the same guest profile', () async {
    final first = await registry.openOrCreateGuest();
    final second = await registry.openOrCreateGuest();

    expect(second.id, first.id);
    expect(second.isGuest, isTrue);
    expect((await registry.activeProfile)?.id, first.id);
    expect((await registry.listProfiles()).length, 1);
  });

  test('keeps different authenticated accounts in separate profiles', () async {
    final accountA = await registry.openOrCreateAccount(
      authUserId: 'supabase-user-a',
      displayName: 'Account A',
    );
    final accountB = await registry.openOrCreateAccount(
      authUserId: 'supabase-user-b',
      displayName: 'Account B',
    );

    expect(accountA.id, isNot(accountB.id));
    expect(accountA.isGuest, isFalse);
    expect(accountB.isGuest, isFalse);
    expect((await registry.activeProfile)?.authUserId, 'supabase-user-b');

    final reopenedA = await registry.openOrCreateAccount(
      authUserId: 'supabase-user-a',
      displayName: 'Updated display name',
    );
    expect(reopenedA.id, accountA.id);
    expect((await registry.listProfiles()).length, 2);
  });

  test('switching profiles only changes the active profile pointer', () async {
    final guest = await registry.openOrCreateGuest();
    final account = await registry.openOrCreateAccount(
      authUserId: 'account-user',
      displayName: 'Account',
    );

    final switchedBack = await registry.activateProfile(guest.id);

    expect(switchedBack.id, guest.id);
    expect((await registry.activeProfile)?.id, guest.id);
    expect((await registry.listProfiles()).map((p) => p.id),
        containsAll([guest.id, account.id]));
  });

  test('profile database paths are isolated and do not expose auth IDs', () async {
    final account = await registry.openOrCreateAccount(
      authUserId: 'private-auth-identifier',
      displayName: 'Account',
    );
    final path = registry.progressDatabasePathFor(account);

    expect(path, contains(account.id));
    expect(path, isNot(contains('private-auth-identifier')));
    expect(path, isNot(registry.progressDatabasePathFor(
      await registry.openOrCreateGuest(),
    )));
  });

  test('concurrent guest creation resolves to one profile', () async {
    final profiles = await Future.wait(
      List.generate(10, (_) => registry.openOrCreateGuest()),
    );

    expect(profiles.map((profile) => profile.id).toSet().length, 1);
    expect((await registry.listProfiles()).where((p) => p.isGuest).length, 1);
  });

  test('concurrent account opens resolve to one local profile', () async {
    final profiles = await Future.wait(
      List.generate(
        10,
        (_) => registry.openOrCreateAccount(
          authUserId: 'same-auth-user',
          displayName: 'Same account',
        ),
      ),
    );

    expect(profiles.map((profile) => profile.id).toSet().length, 1);
    expect((await registry.listProfiles()).length, 1);
  });

  test('rejects an empty authenticated user ID', () async {
    await expectLater(
      registry.openOrCreateAccount(authUserId: '  ', displayName: 'Invalid'),
      throwsArgumentError,
    );
  });
}
