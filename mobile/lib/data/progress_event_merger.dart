import 'progress_sync_event.dart';

enum EventMergeStatus { merged, conflictingEventIds }

class EventMergeResult {
  const EventMergeResult({
    required this.status,
    required this.events,
    this.conflictingIds = const {},
  });

  final EventMergeStatus status;
  final List<ProgressSyncEvent> events;
  final Set<String> conflictingIds;
}

/// Deterministic union of append-only events from two installations.
class ProgressEventMerger {
  const ProgressEventMerger();

  EventMergeResult merge(
    Iterable<ProgressSyncEvent> local,
    Iterable<ProgressSyncEvent> remote,
  ) {
    final byId = <String, ProgressSyncEvent>{};
    final conflicts = <String>{};
    for (final event in [...local, ...remote]) {
      final existing = byId[event.id];
      if (existing == null) {
        byId[event.id] = event;
      } else if (existing.canonicalJson != event.canonicalJson) {
        conflicts.add(event.id);
      }
    }
    if (conflicts.isNotEmpty) {
      return EventMergeResult(
        status: EventMergeStatus.conflictingEventIds,
        events: const [],
        conflictingIds: conflicts,
      );
    }
    final events = byId.values.toList()
      ..sort((a, b) {
        final byTime = a.occurredAt.compareTo(b.occurredAt);
        return byTime != 0 ? byTime : a.id.compareTo(b.id);
      });
    return EventMergeResult(
      status: EventMergeStatus.merged,
      events: List.unmodifiable(events),
    );
  }
}