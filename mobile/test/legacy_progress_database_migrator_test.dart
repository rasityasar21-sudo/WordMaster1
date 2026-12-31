import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wordmaster/data/legacy_progress_database_migrator.dart';

void main() {
  late Directory tempDirectory;
  late LegacyProgressDatabaseMigrator migrator;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('wordmaster_legacy_');
    migrator = const LegacyProgressDatabaseMigrator();
  });

  tearDown(() async {
    await tempDirectory.delete(recursive: true);
  });

  test('reads legacy account ownership without changing the database', () async {
    final path = p.join(tempDirectory.path, 'old.db');
    final database = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE app_metadata (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
        );
      },
    );
    await database.insert('app_metadata', {
      'key': 'sync_account_id',
      'value': 'account-owner-123',
    });
    await database.close();

    final owner = await migrator.readBoundAccountId(legacyDatabasePath: path);

    expect(owner, 'account-owner-123');
    final reopened = await openDatabase(path, readOnly: true);
    expect(await reopened.query('app_metadata'), hasLength(1));
    await reopened.close();
  });

  test('returns null for an unbound or missing legacy database', () async {
    final unboundPath = p.join(tempDirectory.path, 'unbound.db');
    final database = await openDatabase(
      unboundPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE app_metadata (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
        );
      },
    );
    await database.close();

    expect(
      await migrator.readBoundAccountId(legacyDatabasePath: unboundPath),
      isNull,
    );
    expect(
      await migrator.readBoundAccountId(
        legacyDatabasePath: p.join(tempDirectory.path, 'missing.db'),
      ),
      isNull,
    );
  });

  test('copies legacy database and WAL while preserving the source', () async {
    final source = File(p.join(tempDirectory.path, 'old.db'));
    final sourceWal = File('${source.path}-wal');
    final sourceJournal = File('${source.path}-journal');
    final destination = p.join(tempDirectory.path, 'profiles', 'guest.db');
    await source.writeAsBytes([1, 2, 3, 4]);
    await sourceWal.writeAsBytes([5, 6, 7]);
    await sourceJournal.writeAsBytes([8, 9]);

    final migrated = await migrator.migrate(
      legacyDatabasePath: source.path,
      guestDatabasePath: destination,
    );

    expect(migrated, isTrue);
    expect(await File(destination).readAsBytes(), [1, 2, 3, 4]);
    expect(await File('$destination-wal').readAsBytes(), [5, 6, 7]);
    expect(await File('$destination-journal').readAsBytes(), [8, 9]);
    expect(await source.readAsBytes(), [1, 2, 3, 4]);
    expect(await sourceWal.readAsBytes(), [5, 6, 7]);
    expect(await sourceJournal.readAsBytes(), [8, 9]);
    expect(await File('$destination.legacy_migrated').exists(), isTrue);
  });

  test('migration is idempotent and never overwrites the source or target', () async {
    final source = File(p.join(tempDirectory.path, 'old.db'));
    final destination = File(p.join(tempDirectory.path, 'guest.db'));
    await source.writeAsBytes([1]);
    await destination.writeAsBytes([9]);
    await File('${destination.path}.legacy_migrated').writeAsString('complete');

    final migrated = await migrator.migrate(
      legacyDatabasePath: source.path,
      guestDatabasePath: destination.path,
    );

    expect(migrated, isFalse);
    expect(await source.readAsBytes(), [1]);
    expect(await destination.readAsBytes(), [9]);
  });

  test('recovers an interrupted copy from the untouched source', () async {
    final source = File(p.join(tempDirectory.path, 'old.db'));
    final destination = File(p.join(tempDirectory.path, 'guest.db'));
    await source.writeAsBytes([1, 2, 3]);
    await destination.writeAsBytes([8, 8]);
    await File('${destination.path}.legacy_migrated').writeAsString('incomplete');
    // A partial marker simulates a process interrupted before commit.
    final migrated = await migrator.migrate(
      legacyDatabasePath: source.path,
      guestDatabasePath: destination.path,
    );

    expect(migrated, isTrue);
    expect(await destination.readAsBytes(), [1, 2, 3]);
    expect(await source.readAsBytes(), [1, 2, 3]);
    expect(await File('${destination.path}.legacy_migrated').exists(), isTrue);
  });

  test('refuses to overwrite an unrelated existing profile database', () async {
    final source = File(p.join(tempDirectory.path, 'old.db'));
    final destination = File(p.join(tempDirectory.path, 'existing.db'));
    await source.writeAsBytes([1, 2, 3]);
    await destination.writeAsBytes([9, 9, 9]);

    await expectLater(
      migrator.migrate(
        legacyDatabasePath: source.path,
        guestDatabasePath: destination.path,
      ),
      throwsStateError,
    );
    expect(await destination.readAsBytes(), [9, 9, 9]);
    expect(await source.readAsBytes(), [1, 2, 3]);
  });

  test('returns false when there is no legacy database', () async {
    final migrated = await migrator.migrate(
      legacyDatabasePath: p.join(tempDirectory.path, 'missing.db'),
      guestDatabasePath: p.join(tempDirectory.path, 'guest.db'),
    );

    expect(migrated, isFalse);
  });

  test('rejects identical source and destination paths', () async {
    final path = p.join(tempDirectory.path, 'same.db');
    await File(path).writeAsBytes([1]);

    await expectLater(
      migrator.migrate(legacyDatabasePath: path, guestDatabasePath: path),
      throwsArgumentError,
    );
  });
}
