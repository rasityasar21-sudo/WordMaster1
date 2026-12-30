import 'sqlite_progress_repository.dart';
import 'cloud_progress_event_repository.dart';

class EventSyncResult {
  const EventSyncResult({
    required this.uploadedCount,
    required this.downloadedCount,
  });

  final int uploadedCount;
  final int downloadedCount;
}

class ProgressEventSyncService {
  ProgressEventSyncService({
    required SqliteProgressRepository localRepository,
    required CloudProgressEventRepository cloudRepository,
    this.batchSize = 100,
  })  : _local = localRepository,
        _cloud = cloudRepository {
    if (batchSize < 1 || batchSize > 500) {
      throw ArgumentError.value(
        batchSize,
        'batchSize',
        'Must be between 1 and 500.',
      );
    }
  }

  final SqliteProgressRepository _local;
  final CloudProgressEventRepository _cloud;
  final int batchSize;

  /// Upload local events, then download and apply the complete cloud event
  /// history. Event IDs are retained locally so repeated syncs are idempotent.
  Future<EventSyncResult> syncPendingEvents() async {
    final pending = await _local.loadPendingEvents();
    var uploadedCount = 0;

    for (var start = 0; start < pending.length; start += batchSize) {
      final end = (start + batchSize < pending.length)
          ? start + batchSize
          : pending.length;
      final batch = pending.sublist(start, end);
      await _cloud.uploadEvents(batch);
      await _local.markEventsUploaded(batch.map((event) => event.id));
      uploadedCount += batch.length;
    }

    final cloudEvents = await _cloud.loadEvents();
    final downloadedCount = await _local.mergeRemoteEvents(cloudEvents);
    return EventSyncResult(
      uploadedCount: uploadedCount,
      downloadedCount: downloadedCount,
    );
  }
}
