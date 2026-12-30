import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/data/guest_progress_merge_preview.dart';
import 'package:wordmaster/data/progress_sync_event.dart';

ProgressSyncEvent event(String id, String type, {Map<String, Object?> payload = const {}}) =>
    ProgressSyncEvent(
      id: id,
      deviceId: 'device',
      type: type,
      occurredAt: DateTime.utc(2026, 12, 30),
      payload: payload,
    );

void main() {
  test('preview counts only new guest events and never mutates either list', () {
    final shared = event('same', 'word_review_saved');
    final guest = [
      shared,
      event('lesson', 'learning_result_recorded'),
      event('study', 'study_duration_recorded', payload: {'seconds': 120}),
      event('complete', 'activity_completed'),
    ];
    final account = [shared];

    final preview = GuestProgressMergePreview.create(
      guestEvents: guest,
      accountEvents: account,
    );

    expect(preview.canMerge, isTrue);
    expect(preview.eventsToImport, 3);
    expect(preview.duplicateEvents, 1);
    expect(preview.learningSessions, 1);
    expect(preview.studySessions, 1);
    expect(preview.activityCompletions, 1);
    expect(preview.studySeconds, 120);
    expect(guest.length, 4);
    expect(account.length, 1);
  });

  test('blocks a reused event ID with different content', () {
    final preview = GuestProgressMergePreview.create(
      guestEvents: [event('collision', 'word_review_saved')],
      accountEvents: [event('collision', 'activity_completed')],
    );

    expect(preview.canMerge, isFalse);
    expect(preview.conflictingEventIds, contains('collision'));
    expect(preview.eventsToImport, 0);
  });

  test('blocks unknown event types instead of silently dropping them', () {
    final preview = GuestProgressMergePreview.create(
      guestEvents: [event('future', 'future_event_type')],
      accountEvents: const [],
    );

    expect(preview.canMerge, isFalse);
    expect(preview.eventsToImport, 0);
  });
}
