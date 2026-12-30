import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../learning_engine.dart';
import '../progress_repository.dart';
import 'legacy_progress_database_migrator.dart';
import 'local_profile_registry.dart';
import 'sqlite_progress_repository.dart';

/// Owns the registry and active progress repository created during startup.
class ProfiledProgressStartup {
  const ProfiledProgressStartup({
    required this.registry,
    required this.activeProfile,
    required this.progressRepository,
  });

  final LocalProfileRegistry registry;
  final LocalLearningProfile activeProfile;
  final SqliteProgressRepository progressRepository;

  /// Opens the correct isolated profile and preserves pre-profile progress.
  ///
  /// Legacy SQLite data is assigned to its recorded account owner. Unbound
  /// legacy data (including the old SharedPreferences snapshot) is retained in
  /// the guest profile, never silently attributed to a newly signed-in user.
  static Future<ProfiledProgressStartup> open({
    required String? authUserId,
    required String accountDisplayName,
    LearnerProgress? legacyProgress,
    String? registryDatabasePath,
    String? legacyDatabasePath,
  }) async {
    final databaseDirectory = await getDatabasesPath();
    final oldDatabasePath = legacyDatabasePath ??
        p.join(databaseDirectory, 'wordmaster_progress.db');
    final registry = await LocalProfileRegistry.open(
      databasePath: registryDatabasePath,
    );
    final migrator = const LegacyProgressDatabaseMigrator();
    final legacyDatabaseExists = await File(oldDatabasePath).exists();
    late final LocalLearningProfile legacyOwnerProfile;

    if (legacyDatabaseExists) {
      final legacyOwnerId = await migrator.readBoundAccountId(
        legacyDatabasePath: oldDatabasePath,
      );
      if (legacyOwnerId == null) {
        legacyOwnerProfile = await registry.openOrCreateGuest();
      } else {
        legacyOwnerProfile = await registry.openOrCreateAccount(
          authUserId: legacyOwnerId,
          displayName: 'Önceki hesap',
        );
      }
      await migrator.migrate(
        legacyDatabasePath: oldDatabasePath,
        guestDatabasePath:
            registry.progressDatabasePathFor(legacyOwnerProfile),
      );
      // Import the SharedPreferences snapshot only if the copied database
      // does not already contain a progress snapshot.
      final legacyRepository = await SqliteProgressRepository.open(
        databasePath: registry.progressDatabasePathFor(legacyOwnerProfile),
        legacyProgress: legacyProgress,
      );
      await legacyRepository.close();
    } else if (legacyProgress != null) {
      // The older app may have progress only in SharedPreferences.
      final guestProfile = await registry.openOrCreateGuest();
      final guestRepository = await SqliteProgressRepository.open(
        databasePath: registry.progressDatabasePathFor(guestProfile),
        legacyProgress: legacyProgress,
      );
      await guestRepository.close();
    }

    final activeProfile = authUserId == null
        ? await registry.openOrCreateGuest()
        : await registry.openOrCreateAccount(
            authUserId: authUserId,
            displayName: accountDisplayName,
          );
    final activeRepository = await SqliteProgressRepository.open(
      databasePath: registry.progressDatabasePathFor(activeProfile),
    );
    if (!activeProfile.isGuest) {
      await activeRepository.bindToAccount(activeProfile.authUserId!);
    }

    return ProfiledProgressStartup(
      registry: registry,
      activeProfile: activeProfile,
      progressRepository: activeRepository,
    );
  }
}
