import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/data/progress_event_merger.dart';
import 'package:wordmaster/data/progress_sync_event.dart';

ProgressSyncEvent event(String id, int minute, {String device = 'phone', int xp = 10}) =>
    ProgressSyncEvent(
      id: id,
      deviceId: device,
      type: 'activity_completed',
      occurredAt: DateTime.utc(2026, 12, 30, 10, minute),
      payload: {'xp': xp},
    );

void main() {
  const merger = ProgressEventMerger();
  test('unions events and sorts deterministically', () {
    final result = merger.merge(
      [event('b', 2), event('a', 1)],
      [event('c', 3, device: 'tablet')],
    );
    expect(result.status, EventMergeStatus.merged);
    expect(result.events.map((item) => item.id), ['a', 'b', 'c']);
  });

  test('deduplicates identical events from two devices', () {
    final item = event('same', 1);
    final result = merger.merge([item], [item]);
    expect(result.status, EventMergeStatus.merged);
    expect(result.events, hasLength(1));
  });

  test('rejects reused ID with different content', () {
    final result = merger.merge(
      [event('collision', 1, xp: 10)],
      [event('collision', 1, device: 'tablet', xp: 50)],
    );
    expect(result.status, EventMergeStatus.conflictingEventIds);
    expect(result.conflictingIds, contains('collision'));
    expect(result.events, isEmpty);
  });

  test('serialization preserves identity and payload', () {
    final original = event('round-trip', 7);
    final restored = ProgressSyncEvent.fromJson(original.toJson());
    expect(restored.canonicalJson, original.canonicalJson);
  });
}