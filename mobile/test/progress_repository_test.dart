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


    test('records active study duration for the selected local date', () async {
      final repository = InMemoryProgressRepository();
      final progress = await repository.recordStudyDuration(
        sessionId: 'vocabulary-session-1',
        duration: const Duration(minutes: 2, seconds: 30),
        completedAt: DateTime(2026, 12, 30, 21),
      );

      expect(progress.studySecondsFor(DateTime(2026, 12, 30)), 150);
      expect(progress.studySecondsFor(DateTime(2026, 12, 31)), 0);
    });

    test('study-only sessions update the streak once per active day', () async {
      final repository = InMemoryProgressRepository();
      final firstDay = await repository.recordStudyDuration(
        sessionId: 'study-day-one',
        duration: const Duration(minutes: 10),
        completedAt: DateTime(2027, 1, 10, 20),
      );
      expect(firstDay.currentStreak, 1);
      expect(firstDay.longestStreak, 1);
      expect(firstDay.lastStudyDate, DateTime(2027, 1, 10));

      final sameDay = await repository.recordStudyDuration(
        sessionId: 'study-day-one-extra',
        duration: const Duration(minutes: 5),
        completedAt: DateTime(2027, 1, 10, 21),
      );
      expect(sameDay.currentStreak, 1);

      final nextDay = await repository.recordStudyDuration(
        sessionId: 'study-day-two',
        duration: const Duration(minutes: 8),
        completedAt: DateTime(2027, 1, 11, 8),
      );
      expect(nextDay.currentStreak, 2);
      expect(nextDay.longestStreak, 2);
    });

    test('backdated study-only sessions do not reduce the current streak', () async {
      final repository = InMemoryProgressRepository();
      await repository.recordStudyDuration(
        sessionId: 'study-later-day-one',
        duration: const Duration(minutes: 10),
        completedAt: DateTime(2027, 1, 10, 20),
      );
      final latest = await repository.recordStudyDuration(
        sessionId: 'study-later-day-two',
        duration: const Duration(minutes: 10),
        completedAt: DateTime(2027, 1, 11, 20),
      );
      final backdated = await repository.recordStudyDuration(
        sessionId: 'study-backdated',
        duration: const Duration(minutes: 5),
        completedAt: DateTime(2027, 1, 9, 20),
      );

      expect(latest.currentStreak, 2);
      expect(backdated.currentStreak, 2);
      expect(backdated.longestStreak, 2);
      expect(backdated.lastStudyDate, DateTime(2027, 1, 11));
    });

    test('does not count the same study session twice', () async {
      final repository = InMemoryProgressRepository();
      await repository.recordStudyDuration(
        sessionId: 'grammar-session-1',
        duration: const Duration(minutes: 3),
        completedAt: DateTime(2026, 12, 30, 10),
      );
      final duplicate = await repository.recordStudyDuration(
        sessionId: 'grammar-session-1',
        duration: const Duration(minutes: 3),
        completedAt: DateTime(2026, 12, 30, 10),
      );

      expect(duplicate.studySecondsFor(DateTime(2026, 12, 30)), 180);
    });

    test('round-trips daily study time through progress JSON', () {
      const progress = LearnerProgress(
        dailyStudySeconds: {'2026-12-30': 600},
        recordedStudySessionIds: {'session-1'},
      );

      final restored = LearnerProgress.fromJson(progress.toJson());

      expect(restored.studySecondsFor(DateTime(2026, 12, 30)), 600);
      expect(restored.recordedStudySessionIds, contains('session-1'));
    });


    test('records daily vocabulary results once per session', () async {
      final repository = InMemoryProgressRepository();
      final first = await repository.recordLearningResult(
        sessionId: 'vocab-session-1',
        activity: LearningActivityType.vocabularyLesson,
        itemsCompleted: 12,
        correctAnswers: 9,
        completedAt: DateTime(2026, 12, 30, 19),
      );
      final duplicate = await repository.recordLearningResult(
        sessionId: 'vocab-session-1',
        activity: LearningActivityType.vocabularyLesson,
        itemsCompleted: 12,
        correctAnswers: 9,
        completedAt: DateTime(2026, 12, 30, 19),
      );

      expect(first.statsFor(DateTime(2026, 12, 30)).vocabularyWordsReviewed, 12);
      expect(first.statsFor(DateTime(2026, 12, 30)).vocabularyKnown, 9);
      expect(duplicate.statsFor(DateTime(2026, 12, 30)).vocabularyWordsReviewed, 12);
    });

    test('records reading, speaking and listening activity totals', () async {
      final repository = InMemoryProgressRepository();
      final reading = await repository.recordLearningResult(
        sessionId: 'reading-session-1',
        activity: LearningActivityType.readingLesson,
        itemsCompleted: 5,
        correctAnswers: 4,
        completedAt: DateTime(2026, 12, 31, 17),
      );
      await repository.recordLearningResult(
        sessionId: 'speaking-session-1',
        activity: LearningActivityType.speakingPractice,
        itemsCompleted: 4,
        correctAnswers: 0,
        completedAt: DateTime(2026, 12, 31, 18),
      );
      final listening = await repository.recordLearningResult(
        sessionId: 'listening-session-1',
        activity: LearningActivityType.listeningLesson,
        itemsCompleted: 6,
        correctAnswers: 5,
        completedAt: DateTime(2026, 12, 31, 19),
      );

      final stats = listening.statsFor(DateTime(2026, 12, 31));
      expect(reading.statsFor(DateTime(2026, 12, 31)).readingAccuracy, 0.8);
      expect(stats.readingQuestionsAnswered, 5);
      expect(stats.readingCorrectAnswers, 4);
      expect(stats.readingLessonsCompleted, 1);
      expect(stats.speakingPromptsCompleted, 4);
      expect(stats.speakingPracticesCompleted, 1);
      expect(stats.listeningQuestionsAnswered, 6);
      expect(stats.listeningCorrectAnswers, 5);
      expect(stats.listeningLessonsCompleted, 1);
      expect(stats.listeningAccuracy, closeTo(5 / 6, 0.0001));

      final restored = LearnerProgress.fromJson(listening.toJson())
          .statsFor(DateTime(2026, 12, 31));
      expect(restored.readingLessonsCompleted, 1);
      expect(restored.speakingPracticesCompleted, 1);
      expect(restored.listeningLessonsCompleted, 1);
    });

    test('persists reading skill performance by skill across sessions', () async {
      final repository = InMemoryProgressRepository();
      final first = await repository.recordLearningResult(
        sessionId: 'reading-skills-1',
        activity: LearningActivityType.readingLesson,
        itemsCompleted: 3,
        correctAnswers: 2,
        completedAt: DateTime(2026, 12, 31, 17),
        readingSkillResults: {
          'detail': GrammarTopicPerformance(topicId: 'detail', attempts: 2, correct: 1),
          'mainIdea': GrammarTopicPerformance(topicId: 'mainIdea', attempts: 1, correct: 1),
        },
      );
      final second = await repository.recordLearningResult(
        sessionId: 'reading-skills-2',
        activity: LearningActivityType.readingLesson,
        itemsCompleted: 2,
        correctAnswers: 1,
        completedAt: DateTime(2026, 12, 31, 18),
        readingSkillResults: {
          'detail': GrammarTopicPerformance(topicId: 'detail', attempts: 1, correct: 1),
          'inference': GrammarTopicPerformance(topicId: 'inference', attempts: 1, correct: 0),
        },
      );

      final stats = second.statsFor(DateTime(2026, 12, 31));
      expect(stats.readingSkillStats['detail']?.attempts, 3);
      expect(stats.readingSkillStats['detail']?.correct, 2);
      expect(stats.readingSkillStats['mainIdea']?.correct, 1);
      expect(stats.readingSkillStats['inference']?.attempts, 1);

      final restored = LearnerProgress.fromJson(second.toJson())
          .statsFor(DateTime(2026, 12, 31));
      expect(restored.readingSkillStats['detail']?.attempts, 3);
      expect(restored.readingSkillStats['detail']?.correct, 2);
      expect(restored.readingSkillStats['inference']?.correct, 0);
      expect(first.statsFor(DateTime(2026, 12, 31)).readingSkillStats['detail']?.attempts, 2);
    });

    test('persists listening skill performance by skill across sessions', () async {
      final repository = InMemoryProgressRepository();
      final first = await repository.recordLearningResult(
        sessionId: 'listening-skills-1',
        activity: LearningActivityType.listeningLesson,
        itemsCompleted: 3,
        correctAnswers: 2,
        completedAt: DateTime(2026, 12, 31, 17),
        listeningSkillResults: {
          'detail': GrammarTopicPerformance(topicId: 'detail', attempts: 2, correct: 1),
          'mainIdea': GrammarTopicPerformance(topicId: 'mainIdea', attempts: 1, correct: 1),
        },
      );
      final second = await repository.recordLearningResult(
        sessionId: 'listening-skills-2',
        activity: LearningActivityType.listeningLesson,
        itemsCompleted: 2,
        correctAnswers: 1,
        completedAt: DateTime(2026, 12, 31, 18),
        listeningSkillResults: {
          'detail': GrammarTopicPerformance(topicId: 'detail', attempts: 1, correct: 1),
          'inference': GrammarTopicPerformance(topicId: 'inference', attempts: 1, correct: 0),
        },
      );
      final stats = second.statsFor(DateTime(2026, 12, 31));
      expect(stats.listeningSkillStats['detail']?.attempts, 3);
      expect(stats.listeningSkillStats['detail']?.correct, 2);
      expect(stats.listeningSkillStats['mainIdea']?.correct, 1);
      expect(stats.listeningSkillStats['inference']?.attempts, 1);
      final restored = LearnerProgress.fromJson(second.toJson()).statsFor(DateTime(2026, 12, 31));
      expect(restored.listeningSkillStats['detail']?.attempts, 3);
      expect(restored.listeningSkillStats['detail']?.correct, 2);
      expect(first.statsFor(DateTime(2026, 12, 31)).listeningSkillStats['detail']?.attempts, 2);
    });

    test('records writing task, word and self-review totals once per session', () async {
      final repository = InMemoryProgressRepository();
      final first = await repository.recordLearningResult(
        sessionId: 'writing-session-1',
        activity: LearningActivityType.writingPractice,
        itemsCompleted: 86,
        correctAnswers: 3,
        completedAt: DateTime(2026, 12, 30, 20),
      );
      final duplicate = await repository.recordLearningResult(
        sessionId: 'writing-session-1',
        activity: LearningActivityType.writingPractice,
        itemsCompleted: 86,
        correctAnswers: 3,
        completedAt: DateTime(2026, 12, 30, 20),
      );
      final stats = first.statsFor(DateTime(2026, 12, 30));
      expect(stats.writingTasksCompleted, 1);
      expect(stats.writingWordsWritten, 86);
      expect(stats.writingSelfReviewItemsCompleted, 3);
      expect(duplicate.statsFor(DateTime(2026, 12, 30)).writingTasksCompleted, 1);
      final restored = LearnerProgress.fromJson(first.toJson())
          .statsFor(DateTime(2026, 12, 30));
      expect(restored.writingTasksCompleted, 1);
      expect(restored.writingWordsWritten, 86);
      expect(restored.writingSelfReviewItemsCompleted, 3);
    });

    test('records grammar question accuracy for the day', () async {
      final repository = InMemoryProgressRepository();
      final progress = await repository.recordLearningResult(
        sessionId: 'grammar-session-1',
        activity: LearningActivityType.grammarLesson,
        itemsCompleted: 8,
        correctAnswers: 6,
        completedAt: DateTime(2026, 12, 30, 20),
      );
      final stats = progress.statsFor(DateTime(2026, 12, 30));

      expect(stats.grammarQuestionsAnswered, 8);
      expect(stats.grammarCorrectAnswers, 6);
      expect(stats.grammarAccuracy, 0.75);
      expect(stats.grammarLessonsCompleted, 1);
    });

    test('records and restores grammar results separately by topic', () async {
      final repository = InMemoryProgressRepository();
      final first = await repository.recordLearningResult(
        sessionId: 'present-perfect-session',
        activity: LearningActivityType.grammarLesson,
        itemsCompleted: 10,
        correctAnswers: 7,
        completedAt: DateTime(2026, 12, 30, 18),
        grammarTopicId: 'present-perfect',
      );
      await repository.recordLearningResult(
        sessionId: 'passive-voice-session',
        activity: LearningActivityType.grammarLesson,
        itemsCompleted: 8,
        correctAnswers: 3,
        completedAt: DateTime(2026, 12, 31, 18),
        grammarTopicId: 'passive-voice',
      );
      final third = await repository.recordLearningResult(
        sessionId: 'present-perfect-session-2',
        activity: LearningActivityType.grammarLesson,
        itemsCompleted: 4,
        correctAnswers: 3,
        completedAt: DateTime(2026, 12, 31, 19),
        grammarTopicId: 'present-perfect',
      );

      final totals = third.grammarTopicPerformance;
      expect(totals['present-perfect']?.attempts, 14);
      expect(totals['present-perfect']?.correct, 10);
      expect(totals['present-perfect']?.accuracy, closeTo(10 / 14, 0.0001));
      expect(totals['passive-voice']?.attempts, 8);
      expect(totals['passive-voice']?.correct, 3);
      expect(
        third.grammarTopicLastPracticedAt['present-perfect'],
        DateTime(2026, 12, 31),
      );
      expect(
        third.grammarTopicLastPracticedAt['passive-voice'],
        DateTime(2026, 12, 31),
      );
      final mastery = third.grammarTopicMasteryAt(DateTime(2026, 12, 31));
      final presentPerfectMastery =
          mastery.firstWhere((item) => item.topicId == 'present-perfect');
      expect(presentPerfectMastery.lifetimeAttempts, 14);
      expect(presentPerfectMastery.recentAttempts, 14);
      expect(presentPerfectMastery.recentCorrect, 10);
      expect(
        presentPerfectMastery.effectiveAccuracy,
        closeTo(10 / 14, 0.0001),
      );

      final restored = LearnerProgress.fromJson(third.toJson());
      expect(
        restored.dailyLearningStats['2026-12-30']!
            .grammarTopicStats['present-perfect']!.accuracy,
        0.7,
      );
      expect(
        restored.dailyLearningStats['2026-12-31']!
            .grammarTopicStats['passive-voice']!.accuracy,
        0.375,
      );
      expect(first.statsFor(DateTime(2026, 12, 30))
          .grammarTopicStats['present-perfect']?.attempts, 10);
    });

    test('round-trips daily learning analytics through JSON', () {
      const progress = LearnerProgress(
        dailyLearningStats: {
          '2026-12-30': DailyLearningStats(
            vocabularyWordsReviewed: 15,
            vocabularyKnown: 11,
            grammarQuestionsAnswered: 4,
            grammarCorrectAnswers: 3,
            vocabularySessionsCompleted: 2,
            grammarLessonsCompleted: 1,
          ),
        },
        recordedLearningSessionIds: {'session-analytics-1'},
      );

      final restored = LearnerProgress.fromJson(progress.toJson());
      final stats = restored.statsFor(DateTime(2026, 12, 30));

      expect(stats.vocabularyWordsReviewed, 15);
      expect(stats.vocabularyKnown, 11);
      expect(stats.grammarAccuracy, 0.75);
      expect(stats.vocabularySessionsCompleted, 2);
      expect(restored.recordedLearningSessionIds, contains('session-analytics-1'));
    });

    test('builds a seven-day summary from saved learning data', () async {
      final repository = InMemoryProgressRepository();
      await repository.recordStudyDuration(
        sessionId: 'week-study-1',
        duration: const Duration(minutes: 12),
        completedAt: DateTime(2026, 12, 29, 20),
      );
      await repository.recordLearningResult(
        sessionId: 'week-vocab-1',
        activity: LearningActivityType.vocabularyLesson,
        itemsCompleted: 10,
        correctAnswers: 8,
        completedAt: DateTime(2026, 12, 29, 20),
      );
      await repository.recordLearningResult(
        sessionId: 'week-grammar-1',
        activity: LearningActivityType.grammarLesson,
        itemsCompleted: 4,
        correctAnswers: 3,
        completedAt: DateTime(2026, 12, 31, 20),
      );

      final summary = WeeklyLearningSummary.fromProgress(
        await repository.load(),
        endDate: DateTime(2026, 12, 31, 23),
      );

      expect(summary.days, hasLength(7));
      expect(summary.days.first.date, DateTime(2026, 12, 25));
      expect(summary.days.last.date, DateTime(2026, 12, 31));
      expect(summary.totalStudySeconds, 720);
      expect(summary.vocabularyWordsReviewed, 10);
      expect(summary.vocabularyKnown, 8);
      expect(summary.vocabularyRecallRate, 0.8);
      expect(summary.grammarQuestionsAnswered, 4);
      expect(summary.grammarCorrectAnswers, 3);
      expect(summary.grammarAccuracy, 0.75);
      expect(summary.activeDays, 2);
    });

    test('weekly summary includes writing activity and word totals', () async {
      final repository = InMemoryProgressRepository();
      await repository.recordLearningResult(
        sessionId: 'weekly-writing-1',
        activity: LearningActivityType.writingPractice,
        itemsCompleted: 125,
        correctAnswers: 4,
        completedAt: DateTime(2026, 12, 31, 19),
      );
      final summary = WeeklyLearningSummary.fromProgress(
        await repository.load(),
        endDate: DateTime(2026, 12, 31),
      );
      expect(summary.writingTasksCompleted, 1);
      expect(summary.writingWordsWritten, 125);
      expect(summary.writingSelfReviewItemsCompleted, 4);
      expect(summary.activeDays, 1);
    });

    test('weekly summary includes listening answer accuracy', () async {
      final repository = InMemoryProgressRepository();
      await repository.recordLearningResult(
        sessionId: 'weekly-listening-accuracy',
        activity: LearningActivityType.listeningLesson,
        itemsCompleted: 8,
        correctAnswers: 6,
        completedAt: DateTime(2026, 12, 31, 17),
      );
      final summary = WeeklyLearningSummary.fromProgress(
        await repository.load(),
        endDate: DateTime(2026, 12, 31),
      );
      expect(summary.listeningQuestionsAnswered, 8);
      expect(summary.listeningCorrectAnswers, 6);
      expect(summary.listeningAccuracy, 0.75);
    });

    test('weekly summary exposes streaks and four weekly study totals', () async {
      final repository = InMemoryProgressRepository(
        initial: const LearnerProgress(currentStreak: 3, longestStreak: 8),
      );
      await repository.recordStudyDuration(
        sessionId: 'history-week-one',
        duration: const Duration(minutes: 20),
        completedAt: DateTime(2026, 12, 22),
      );
      await repository.recordStudyDuration(
        sessionId: 'history-current-week',
        duration: const Duration(minutes: 45),
        completedAt: DateTime(2027, 1, 12),
      );
      final summary = WeeklyLearningSummary.fromProgress(
        await repository.load(),
        endDate: DateTime(2027, 1, 14),
      );

      expect(
        summary.currentStreakDays,
        0,
        reason: 'A two-day gap after the latest recorded study day expires the current streak.',
      );
      expect(summary.longestStreakDays, 8);
      expect(summary.weeklyStudyMinutes, [20, 0, 0, 45]);
    });

    test('weekly summary recalculates streak against its end date', () {
      const progress = LearnerProgress(
        currentStreak: 4,
        longestStreak: 6,
        dailyStudySeconds: {
          '2027-01-10': 600,
          '2027-01-11': 600,
          '2027-01-12': 600,
        },
      );

      final today = WeeklyLearningSummary.fromProgress(
        progress,
        endDate: DateTime(2027, 1, 12),
      );
      final yesterday = WeeklyLearningSummary.fromProgress(
        progress,
        endDate: DateTime(2027, 1, 13),
      );
      final expired = WeeklyLearningSummary.fromProgress(
        progress,
        endDate: DateTime(2027, 1, 14),
      );

      expect(today.currentStreakDays, 3);
      expect(yesterday.currentStreakDays, 3);
      expect(expired.currentStreakDays, 0);
      expect(expired.longestStreakDays, 6);
    });

    test('weekly summary returns zero-safe rates when there is no activity', () {
      final summary = WeeklyLearningSummary.fromProgress(
        const LearnerProgress(),
        endDate: DateTime(2026, 12, 31),
      );

      expect(summary.totalStudySeconds, 0);
      expect(summary.vocabularyRecallRate, 0);
      expect(summary.grammarAccuracy, 0);
      expect(summary.listeningAccuracy, 0);
      expect(summary.writingSelfReviewItemsCompleted, 0);
      expect(summary.activeDays, 0);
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
