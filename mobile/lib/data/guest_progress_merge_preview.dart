import 'progress_event_merger.dart';
import 'progress_sync_event.dart';

/// Read-only assessment of moving guest learning events into an account.
/// It deliberately does not mutate either profile or calculate transferable XP.
class GuestProgressMergePreview {
  const GuestProgressMergePreview({
    required this.canMerge,
    required this.eventsToImport,
    required this.duplicateEvents,
    required this.conflictingEventIds,
    required this.wordReviews,
    required this.learningSessions,
    required this.studySessions,
    required this.activityCompletions,
    required this.studySeconds,
  });

  final bool canMerge;
  final int eventsToImport;
  final int duplicateEvents;
  final Set<String> conflictingEventIds;
  final int wordReviews;
  final int learningSessions;
  final int studySessions;
  final int activityCompletions;
  final int studySeconds;

  factory GuestProgressMergePreview.create({
    required Iterable<ProgressSyncEvent> guestEvents,
    required Iterable<ProgressSyncEvent> accountEvents,
  }) {
    final guest = guestEvents.toList(growable: false);
    final account = accountEvents.toList(growable: false);
    final merged = const ProgressEventMerger().merge(account, guest);
    if (merged.status == EventMergeStatus.conflictingEventIds) {
      return GuestProgressMergePreview(
        canMerge: false,
        eventsToImport: 0,
        duplicateEvents: 0,
        conflictingEventIds: Set.unmodifiable(merged.conflictingIds),
        wordReviews: 0,
        learningSessions: 0,
        studySessions: 0,
        activityCompletions: 0,
        studySeconds: 0,
      );
    }

    final accountIds = account.map((event) => event.id).toSet();
    final additions = guest.where((event) => !accountIds.contains(event.id));
    var wordReviews = 0;
    var learningSessions = 0;
    var studySessions = 0;
    var activityCompletions = 0;
    var studySeconds = 0;

    for (final event in additions) {
      switch (event.type) {
        case 'word_review_saved':
          wordReviews++;
          break;
        case 'learning_result_recorded':
          learningSessions++;
          break;
        case 'study_duration_recorded':
          studySessions++;
          final seconds = event.payload['seconds'];
          if (seconds is num) {
            studySeconds += seconds.toInt().clamp(0, 86400);
          }
          break;
        case 'activity_completed':
          activityCompletions++;
          break;
        default:
          // Unknown event types are not silently discarded by the preview.
          return GuestProgressMergePreview(
            canMerge: false,
            eventsToImport: 0,
            duplicateEvents: 0,
            conflictingEventIds: const {},
            wordReviews: 0,
            learningSessions: 0,
            studySessions: 0,
            activityCompletions: 0,
            studySeconds: 0,
          );
      }
    }

    return GuestProgressMergePreview(
      canMerge: true,
      eventsToImport: additions.length,
      duplicateEvents: guest.length - additions.length,
      conflictingEventIds: const {},
      wordReviews: wordReviews,
      learningSessions: learningSessions,
      studySessions: studySessions,
      activityCompletions: activityCompletions,
      studySeconds: studySeconds,
    );
  }
}
