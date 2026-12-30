import 'dart:convert';

import '../progress_repository.dart';
import 'cloud_progress_repository.dart';

enum ProgressSyncStatus {
  uploadedLocalProgress,
  alreadyInSync,
  conflictNeedsChoice,
}

/// A deliberately non-destructive first sync coordinator.
///
/// When both devices contain different progress, it does not silently choose
/// one snapshot. A later conflict-resolution UI can offer an explicit choice
/// or a tested merge strategy.
class ProgressSyncResult {
  const ProgressSyncResult(this.status);

  final ProgressSyncStatus status;
}

class ProgressSyncService {
  ProgressSyncService({
    required ProgressRepository localRepository,
    required CloudProgressRepository cloudRepository,
  })  : _localRepository = localRepository,
        _cloudRepository = cloudRepository;

  final ProgressRepository _localRepository;
  final CloudProgressRepository _cloudRepository;

  Future<ProgressSyncResult> sync() async {
    final local = (await _localRepository.load()).toJson();
    final cloud = await _cloudRepository.loadSnapshot();

    if (cloud == null) {
      await _cloudRepository.saveSnapshot(local);
      return const ProgressSyncResult(
        ProgressSyncStatus.uploadedLocalProgress,
      );
    }

    if (_canonicalJson(local) == _canonicalJson(cloud)) {
      return const ProgressSyncResult(ProgressSyncStatus.alreadyInSync);
    }

    // Never overwrite either side when their snapshots differ. This protects
    // against losing progress from another device until conflict resolution
    // is explicitly implemented.
    return const ProgressSyncResult(ProgressSyncStatus.conflictNeedsChoice);
  }

  String _canonicalJson(Object? value) {
    Object? normalize(Object? input) {
      if (input is Map) {
        final keys = input.keys.map((key) => key.toString()).toList()..sort();
        return {
          for (final key in keys) key: normalize(input[key]),
        };
      }
      if (input is List) return input.map(normalize).toList();
      return input;
    }

    return jsonEncode(normalize(value));
  }
}
