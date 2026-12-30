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

  /// Upload local events, then download and apply the recent cloud event
  /// history. Event IDs are retained locally so repeated syncs are idempotent.
  Future<EventSyncResult> syncPendingEvents() async {
    await _local.assertBoundToAccount(_cloud.currentUserId);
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

    final previousSyncAt = await _local.loadLastCloudEventSyncAt();
    // Re-read a 24-hour overlap to tolerate clock skew and equal timestamps;
    // local event IDs make the overlap safe to process more than once.
    final receivedAfter = previousSyncAt?.subtract(const Duration(hours: 24));
    final cloudEvents = await _cloud.loadEvents(receivedAfter: receivedAfter);
    final downloadedCount = await _local.mergeRemoteEvents(cloudEvents);
    await _local.saveLastCloudEventSyncAt(DateTime.now().toUtc());
    return EventSyncResult(
      uploadedCount: uploadedCount,
      downloadedCount: downloadedCount,
    );
  }
}
