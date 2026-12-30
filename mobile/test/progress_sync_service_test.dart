import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/data/cloud_progress_repository.dart';
import 'package:wordmaster/data/progress_sync_service.dart';
import 'package:wordmaster/progress_repository.dart';

class FakeCloudProgressRepository implements CloudProgressRepository {
  Map<String, dynamic>? snapshot;
  int saveCount = 0;

  @override
  Future<Map<String, dynamic>?> loadSnapshot() async => snapshot;

  @override
  Future<void> saveSnapshot(Map<String, Object?> value) async {
    saveCount++;
    snapshot = Map<String, dynamic>.from(value);
  }
}

void main() {
  group('ProgressSyncService', () {
    test('uploads local progress when cloud is empty', () async {
      final local = InMemoryProgressRepository();
      final cloud = FakeCloudProgressRepository();

      final result = await ProgressSyncService(
        localRepository: local,
        cloudRepository: cloud,
      ).sync();

      expect(result.status, ProgressSyncStatus.uploadedLocalProgress);
      expect(cloud.saveCount, 1);
      expect(cloud.snapshot, (await local.load()).toJson());
    });

    test('recognizes identical snapshots without another upload', () async {
      final local = InMemoryProgressRepository();
      final cloud = FakeCloudProgressRepository()
        ..snapshot = (await local.load()).toJson();

      final result = await ProgressSyncService(
        localRepository: local,
        cloudRepository: cloud,
      ).sync();

      expect(result.status, ProgressSyncStatus.alreadyInSync);
      expect(cloud.saveCount, 0);
    });

    test('does not overwrite different cloud progress', () async {
      final local = InMemoryProgressRepository();
      final cloud = FakeCloudProgressRepository()
        ..snapshot = {'totalXp': 500, 'currentStreak': 4};

      final result = await ProgressSyncService(
        localRepository: local,
        cloudRepository: cloud,
      ).sync();

      expect(result.status, ProgressSyncStatus.conflictNeedsChoice);
      expect(cloud.saveCount, 0);
      expect(cloud.snapshot?['totalXp'], 500);
    });
  });
}
