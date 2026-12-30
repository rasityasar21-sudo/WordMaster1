import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Copies the pre-profile SQLite progress database into its verified owner profile.
///
/// The source is never opened for writing, renamed, or deleted. SQLite's WAL
/// file is copied alongside the database so committed-but-not-checkpointed
/// transactions remain visible when the destination is opened.
class LegacyProgressDatabaseMigrator {
  const LegacyProgressDatabaseMigrator();

  /// Reads the old database's account owner without changing its contents.
  /// A null result means the database is unbound (or does not exist).
  Future<String?> readBoundAccountId({
    required String legacyDatabasePath,
  }) async {
    if (!await File(legacyDatabasePath).exists()) return null;
    final database = await openDatabase(
      legacyDatabasePath,
      readOnly: true,
      singleInstance: false,
      version: 1,
    );
    try {
      final tables = await database.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
        ['app_metadata'],
      );
      if (tables.isEmpty) return null;
      final rows = await database.query(
        'app_metadata',
        columns: ['value'],
        where: 'key = ?',
        whereArgs: ['sync_account_id'],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      final value = rows.single['value'] as String?;
      return value == null || value.isEmpty ? null : value;
    } finally {
      await database.close();
    }
  }

  Future<bool> migrate({
    required String legacyDatabasePath,
    required String guestDatabasePath,
  }) async {
    final source = File(legacyDatabasePath);
    final destination = File(guestDatabasePath);
    final sourcePath = p.normalize(p.absolute(legacyDatabasePath));
    final destinationPath = p.normalize(p.absolute(guestDatabasePath));
    if (sourcePath == destinationPath) {
      throw ArgumentError('Legacy and guest database paths must differ.');
    }

    if (!await source.exists()) return false;

    final marker = File('$guestDatabasePath.legacy_migrated');
    final destinationWal = File('$guestDatabasePath-wal');
    final destinationJournal = File('$guestDatabasePath-journal');
    final tempPath = '$guestDatabasePath.migrating';
    final tempDatabase = File(tempPath);
    final tempWal = File('$tempPath-wal');
    final tempJournal = File('$tempPath-journal');

    final markerState = await marker.exists()
        ? await marker.readAsString()
        : null;
    if (markerState == 'complete' && await destination.exists()) return false;
    if (markerState != null && markerState != 'complete') {
      // Only a migration that wrote its intent marker may clean up a partial
      // destination. An unrelated existing profile database is never erased.
      if (await destination.exists()) await destination.delete();
      if (await destinationWal.exists()) await destinationWal.delete();
      if (await destinationJournal.exists()) await destinationJournal.delete();
    } else if (await destination.exists()) {
      throw StateError(
        'Refusing to overwrite an existing profile database without a '
        'matching migration marker.',
      );
    }
    if (markerState == 'complete' || markerState != null) {
      await marker.delete();
    }
    if (await tempDatabase.exists()) await tempDatabase.delete();
    if (await tempWal.exists()) await tempWal.delete();
    if (await tempJournal.exists()) await tempJournal.delete();

    await destination.parent.create(recursive: true);
    await marker.writeAsString('started', flush: true);
    try {
      await source.copy(tempPath);
      final sourceWal = File('$legacyDatabasePath-wal');
      if (await sourceWal.exists()) {
        await sourceWal.copy('$tempPath-wal');
      }
      final sourceJournal = File('$legacyDatabasePath-journal');
      if (await sourceJournal.exists()) {
        await sourceJournal.copy('$tempPath-journal');
      }
      await tempDatabase.rename(guestDatabasePath);
      if (await tempWal.exists()) {
        await tempWal.rename('$guestDatabasePath-wal');
      }
      if (await tempJournal.exists()) {
        await tempJournal.rename('$guestDatabasePath-journal');
      }
      await marker.writeAsString('complete', flush: true);
      return true;
    } catch (_) {
      if (await tempDatabase.exists()) await tempDatabase.delete();
      if (await tempWal.exists()) await tempWal.delete();
      if (await tempJournal.exists()) await tempJournal.delete();
      if (await destination.exists()) await destination.delete();
      if (await destinationWal.exists()) await destinationWal.delete();
      if (await destinationJournal.exists()) await destinationJournal.delete();
      rethrow;
    }
  }
}
