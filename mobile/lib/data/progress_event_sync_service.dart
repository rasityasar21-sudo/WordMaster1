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
  }) : _local = localRepository, _cloud = cloudRepository;

  final SqliteProgressRepository _local;
  final CloudProgressEventRepository _cloud;

  /// Upload first, acknowledge locally only after the server call succeeds.
  /// If the request times out after the server accepted it, retry is safe
  /// because the server upsert is idempotent on (user_id, event_id).
  Future<EventSyncResult> syncPendingEvents() async {
    final pending = await _local.loadPendingEvents();
    if (pending.isEmpty) return const EventSyncResult(uploadedCount: 0);

    await _cloud.uploadEvents(pending);
    await _local.markEventsUploaded(pending.map((event) => event.id));
    return EventSyncResult(uploadedCount: pending.length);
  }
}
