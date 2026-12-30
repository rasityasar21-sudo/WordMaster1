import 'sqlite_progress_repository.dart';
import 'cloud_progress_event_repository.dart';

class EventSyncResult {
  const EventSyncResult({required this.uploadedCount});
  final int uploadedCount;
}

class ProgressEventSyncService {
  ProgressEventSyncService({
    required SqliteProgressRepository localRepository,
    required CloudProgressEventRepository cloudRepository,
    this.batchSize = 100,
  })  : _local = localRepository,
        _cloud = cloudRepository {
    if (batchSize < 1 || batchSize > 500) {
      throw ArgumentError.value(batchSize, 'batchSize', 'Must be between 1 and 500.');
    }
  }

  final SqliteProgressRepository _local;
  final CloudProgressEventRepository _cloud;
  final int batchSize;

  /// Upload bounded batches and acknowledge each only after server success.
  /// A failed batch remains pending; already acknowledged batches stay complete.
  Future<EventSyncResult> syncPendingEvents() async {
    final pending = await _local.loadPendingEvents();
    if (pending.isEmpty) return const EventSyncResult(uploadedCount: 0);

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
    return EventSyncResult(uploadedCount: uploadedCount);
  }
}
