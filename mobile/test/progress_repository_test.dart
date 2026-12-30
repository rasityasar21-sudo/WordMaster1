import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/learning_engine.dart';
import 'package:wordmaster/progress_repository.dart';

void main() {
  group('InMemoryProgressRepository', () {
    test('awards activity XP once for the same lesson on the same day', () async {
      final repository = InMemoryProgressRepository();
      final completedAt = DateTime(2026, 12, 30, 10);

      final first = await repository.completeActivity(
        activity: LearningActivityType.vocabularyLesson,
        activityId: 'en_tr_a1_starter',
        completedAt: completedAt,
      );
      final duplicate = await repository.completeActivity(
        activity: LearningActivityType.vocabularyLesson,
        activityId: 'en_tr_a1_starter',
        completedAt: completedAt.add(const Duration(hours: 3)),
      );

      expect(first.xpAwarded, 20);
      expect(first.alreadyRewarded, isFalse);
      expect(duplicate.xpAwarded, 0);
      expect(duplicate.alreadyRewarded, isTrue);
      expect(duplicate.progress.totalXp, 20);
    });

    test('tracks consecutive study days without counting twice in one day',
        () async {
      final repository = InMemoryProgressRepository();

      final firstDay = await repository.completeActivity(
        activity: LearningActivityType.vocabularyLesson,
        activityId: 'lesson-1',
        completedAt: DateTime(2026, 12, 29, 9),
      );
      final sameDay = await repository.completeActivity(
        activity: LearningActivityType.grammarLesson,
        activityId: 'grammar-1',
        completedAt: DateTime(2026, 12, 29, 18),
      );
      final nextDay = await repository.completeActivity(
        activity: LearningActivityType.vocabularyLesson,
        activityId: 'lesson-1',
        completedAt: DateTime(2026, 12, 30, 8),
      );

      expect(firstDay.progress.currentStreak, 1);
      expect(sameDay.progress.currentStreak, 1);
      expect(nextDay.progress.currentStreak, 2);
      expect(nextDay.progress.longestStreak, 2);
    });

    test('resets the current streak after a missed calendar day', () async {
      final repository = InMemoryProgressRepository();

      await repository.completeActivity(
        activity: LearningActivityType.vocabularyLesson,
        activityId: 'lesson-1',
        completedAt: DateTime(2026, 12, 27, 9),
      );
      final afterGap = await repository.completeActivity(
        activity: LearningActivityType.vocabularyLesson,
        activityId: 'lesson-1',
        completedAt: DateTime(2026, 12, 29, 9),
      );

      expect(afterGap.progress.currentStreak, 1);
      expect(afterGap.progress.longestStreak, 1);
    });

    test('backdated completion does not reduce the current streak', () async {
      final repository = InMemoryProgressRepository();

      await repository.completeActivity(
        activity: LearningActivityType.vocabularyLesson,
        activityId: 'lesson-1',
        completedAt: DateTime(2026, 12, 29, 9),
      );
      await repository.completeActivity(
        activity: LearningActivityType.vocabularyLesson,
        activityId: 'lesson-2',
        completedAt: DateTime(2026, 12, 30, 9),
      );
      final backdated = await repository.completeActivity(
        activity: LearningActivityType.grammarLesson,
        activityId: 'grammar-1',
        completedAt: DateTime(2026, 12, 28, 9),
      );

      expect(backdated.progress.currentStreak, 2);
      expect(backdated.progress.longestStreak, 2);
      expect(backdated.progress.lastStudyDate, DateTime(2026, 12, 30));
    });

    test('persists review state in repository snapshot', () async {
      final repository = InMemoryProgressRepository();
      final reviewed = const WordReviewState(wordId: 'apple')
          .review(ReviewRating.good, DateTime(2026, 12, 30));

      await repository.saveWordReview(reviewed);
      final restored = await repository.load();

      expect(restored.reviewStates['apple']?.intervalDays, 1);
      expect(restored.reviewStates['apple']?.correctCount, 1);
    });
  });
}
