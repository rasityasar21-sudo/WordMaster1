import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/learning_engine.dart';
import 'package:wordmaster/learning_recommendation_engine.dart';
import 'package:wordmaster/progress_repository.dart';

void main() {
  test('combines reading and listening skills and ranks weakest first', () {
    final result = LearningSkillRecommendationPlanner.build(
      readingSkills: const [
        GrammarTopicPerformance(topicId: 'detail', attempts: 10, correct: 8),
        GrammarTopicPerformance(topicId: 'inference', attempts: 5, correct: 2),
      ],
      listeningSkills: const [GrammarTopicPerformance(topicId: 'mainIdea', attempts: 8, correct: 6)],
      now: DateTime(2027, 1, 14),
    );
    expect(result, hasLength(3));
    expect(result.first.skillId, 'inference');
    expect(result.first.accuracy, 0.4);
  });

  test('prioritizes a declining skill over an improving skill with similar lifetime results', () {
    final daily = <String, DailyLearningStats>{
      '2027-01-01': const DailyLearningStats(readingSkillStats: {
        'detail': GrammarTopicPerformance(topicId: 'detail', attempts: 2, correct: 2),
        'inference': GrammarTopicPerformance(topicId: 'inference', attempts: 2, correct: 0),
      }),
      '2027-01-10': const DailyLearningStats(readingSkillStats: {
        'detail': GrammarTopicPerformance(topicId: 'detail', attempts: 2, correct: 0),
        'inference': GrammarTopicPerformance(topicId: 'inference', attempts: 2, correct: 2),
      }),
    };
    final result = LearningSkillRecommendationPlanner.build(
      readingSkills: const [
        GrammarTopicPerformance(topicId: 'detail', attempts: 10, correct: 6),
        GrammarTopicPerformance(topicId: 'inference', attempts: 10, correct: 6),
      ],
      listeningSkills: const [],
      dailyLearningStats: daily,
      now: DateTime(2027, 1, 14),
    );
    expect(result.first.skillId, 'detail');
    expect(result.first.trendDelta, lessThan(0));
    expect(result.last.skillId, 'inference');
    expect(result.last.trendDelta, greaterThan(0));
    expect(result.first.trendLabel, contains('düşüş'));
    expect(result.last.trendLabel, contains('ilerleme'));
  });

  test('does not infer a trend without evidence in both windows', () {
    final result = LearningSkillRecommendationPlanner.build(
      readingSkills: const [GrammarTopicPerformance(topicId: 'detail', attempts: 5, correct: 3)],
      listeningSkills: const [],
      dailyLearningStats: const {'2027-01-13': DailyLearningStats(readingSkillStats: {
        'detail': GrammarTopicPerformance(topicId: 'detail', attempts: 5, correct: 5),
      })},
      now: DateTime(2027, 1, 14),
    );
    expect(result.single.trendDelta, isNull);
    expect(result.single.trendLabel, isNull);
  });

  test('builds a balanced six-module overview without inventing proficiency scores', () {
    final result = LearningSkillRecommendationPlanner.buildModuleOverview(
      dailyLearningStats: const {
        '2027-01-14': DailyLearningStats(
          vocabularyWordsReviewed: 12,
          vocabularyKnown: 9,
          grammarQuestionsAnswered: 8,
          grammarCorrectAnswers: 6,
          readingQuestionsAnswered: 5,
          readingCorrectAnswers: 4,
          listeningQuestionsAnswered: 6,
          listeningCorrectAnswers: 3,
          speakingPromptsCompleted: 4,
          speakingPracticesCompleted: 1,
          writingTasksCompleted: 2,
          writingWordsWritten: 120,
        ),
        '2027-01-01': DailyLearningStats(
          vocabularyWordsReviewed: 99,
          grammarQuestionsAnswered: 99,
          grammarCorrectAnswers: 99,
        ),
      },
      now: DateTime(2027, 1, 14),
    );

    expect(result, hasLength(6));
    expect(result.map((item) => item.label), [
      'Vocabulary', 'Grammar', 'Reading', 'Listening', 'Speaking', 'Writing',
    ]);
    expect(result[0].description, contains('12 kelime tekrarlandı'));
    expect(result[1].description, '6/8 doğru • 75%');
    expect(result[2].description, '4/5 doğru • 80%');
    expect(result[3].description, '3/6 doğru • 50%');
    expect(result[4].description, contains('4 konuşma istemi'));
    expect(result[5].description, contains('120 kelime yazıldı'));
    expect(result[4].description, isNot(contains('%')));
  });

  test('shows empty module activity honestly when no recent records exist', () {
    final result = LearningSkillRecommendationPlanner.buildModuleOverview(
      dailyLearningStats: const {
        '2027-01-01': DailyLearningStats(vocabularyWordsReviewed: 10),
      },
      now: DateTime(2027, 1, 14),
    );

    expect(result, hasLength(6));
    expect(result.every((item) => !item.hasActivity), isTrue);
    expect(result.first.description, contains('Henüz kelime tekrarı'));
  });

  test('creates a seven-day plan covering all six modules and uses recent weaknesses', () {
    final plan = LearningSkillRecommendationPlanner.buildWeeklyPlan(
      dailyLearningStats: const {
        '2027-01-14': DailyLearningStats(
          vocabularyWordsReviewed: 8,
          grammarQuestionsAnswered: 8,
          grammarCorrectAnswers: 7,
          readingQuestionsAnswered: 8,
          readingCorrectAnswers: 2,
          listeningQuestionsAnswered: 8,
          listeningCorrectAnswers: 6,
          speakingPracticesCompleted: 1,
          writingTasksCompleted: 1,
        ),
      },
      now: DateTime(2027, 1, 14),
    );

    expect(plan, hasLength(7));
    expect(plan.map((day) => day.module).toSet(), containsAll(LearningModule.values));
    expect(plan.first.module, LearningModule.reading);
    expect(plan.first.durationMinutes, 20);
    expect(plan.first.reason, contains('8 cevap'));
    expect(plan.first.date, DateTime(2027, 1, 14));
    expect(plan.last.date, DateTime(2027, 1, 20));
  });


  test('marks weekly plan days complete only when the planned module was practiced that day', () {
    final plan = LearningSkillRecommendationPlanner.buildWeeklyPlan(
      dailyLearningStats: const {
        // With no prior evidence, the deterministic plan order is:
        // vocabulary, speaking, writing, grammar, reading, listening, vocabulary.
        '2027-01-17': DailyLearningStats(grammarQuestionsAnswered: 1),
        '2027-01-18': DailyLearningStats(readingLessonsCompleted: 1),
        '2027-01-19': DailyLearningStats(listeningLessonsCompleted: 1),
      },
      now: DateTime(2027, 1, 14),
    );

    expect(plan, hasLength(7));
    final completed = plan.where((day) => day.completed).toList();
    expect(completed, hasLength(3));
    expect(completed.map((day) => day.date), [
      DateTime(2027, 1, 17),
      DateTime(2027, 1, 18),
      DateTime(2027, 1, 19),
    ]);
    expect(plan.where((day) => !day.completed), hasLength(4));
  });


  test('summarizes weekly task completion and actual study time against plan target', () {
    final plan = [
      WeeklyLearningPlanDay(
        date: DateTime(2027, 1, 1),
        module: LearningModule.vocabulary,
        focus: 'Review',
        reason: 'Routine',
        durationMinutes: 20,
        completed: true,
      ),
      WeeklyLearningPlanDay(
        date: DateTime(2027, 1, 2),
        module: LearningModule.grammar,
        focus: 'Practice',
        reason: 'Need',
        durationMinutes: 25,
        completed: false,
      ),
    ];

    final progress = LearningSkillRecommendationPlanner.summarizeWeeklyPlan(
      plan: plan,
      actualStudySeconds: 30 * 60,
    );

    expect(progress.plannedDays, 2);
    expect(progress.completedDays, 1);
    expect(progress.targetMinutes, 45);
    expect(progress.actualMinutes, 30);
    expect(progress.completionRate, 0.5);
    expect(progress.timeProgress, closeTo(30 / 45, 0.0001));
    expect(progress.remainingMinutes, 15);
  });

  test('moves missed incomplete plan days after the current plan and preserves completed days', () {
    final plan = [
      WeeklyLearningPlanDay(
        date: DateTime(2027, 1, 10),
        module: LearningModule.vocabulary,
        focus: 'Review words',
        reason: 'Routine',
        durationMinutes: 20,
      ),
      WeeklyLearningPlanDay(
        date: DateTime(2027, 1, 11),
        module: LearningModule.grammar,
        focus: 'Practice grammar',
        reason: 'Focus',
        durationMinutes: 20,
        completed: true,
      ),
      WeeklyLearningPlanDay(
        date: DateTime(2027, 1, 12),
        module: LearningModule.reading,
        focus: 'Read',
        reason: 'Focus',
        durationMinutes: 20,
      ),
      WeeklyLearningPlanDay(
        date: DateTime(2027, 1, 14),
        module: LearningModule.listening,
        focus: 'Listen',
        reason: 'Focus',
        durationMinutes: 20,
      ),
    ];

    final result = LearningSkillRecommendationPlanner.rescheduleMissedDays(
      plan: plan,
      now: DateTime(2027, 1, 13),
    );

    expect(result, hasLength(4));
    expect(result.first.module, LearningModule.grammar);
    expect(result.first.date, DateTime(2027, 1, 11));
    expect(result[1].module, LearningModule.listening);
    expect(result[1].date, DateTime(2027, 1, 14));
    expect(result[2].module, LearningModule.vocabulary);
    expect(result[2].date, DateTime(2027, 1, 15));
    expect(result.last.module, LearningModule.reading);
    expect(result.last.date, DateTime(2027, 1, 16));
    expect(result.first.completed, isTrue);
    expect(result[2].reason, contains('aktarıldı'));
    expect(result.last.reason, contains('aktarıldı'));
  });

  test('distributes a custom weekly goal across seven days without losing minutes', () {
    final plan = LearningSkillRecommendationPlanner.buildWeeklyPlan(
      dailyLearningStats: const {},
      now: DateTime(2027, 1, 14),
      weeklyGoalMinutes: 211,
    );

    expect(plan, hasLength(7));
    expect(plan.fold<int>(0, (total, day) => total + day.durationMinutes), 211);
    expect(plan.map((day) => day.durationMinutes).toList(), [31, 30, 30, 30, 30, 30, 30]);
  });

  test('bounds weekly goals to a safe supported range', () {
    final shortPlan = LearningSkillRecommendationPlanner.buildWeeklyPlan(
      dailyLearningStats: const {},
      now: DateTime(2027, 1, 14),
      weeklyGoalMinutes: 1,
    );
    final longPlan = LearningSkillRecommendationPlanner.buildWeeklyPlan(
      dailyLearningStats: const {},
      now: DateTime(2027, 1, 14),
      weeklyGoalMinutes: 9999,
    );

    expect(shortPlan.fold<int>(0, (total, day) => total + day.durationMinutes), 7);
    expect(longPlan.fold<int>(0, (total, day) => total + day.durationMinutes), 1260);
  });

  test('does not use future or out-of-window records in the weekly plan', () {
    final plan = LearningSkillRecommendationPlanner.buildWeeklyPlan(
      dailyLearningStats: const {
        '2027-01-01': DailyLearningStats(readingQuestionsAnswered: 20, readingCorrectAnswers: 0),
        '2027-01-15': DailyLearningStats(listeningQuestionsAnswered: 20, listeningCorrectAnswers: 0),
      },
      now: DateTime(2027, 1, 14),
    );

    expect(plan, hasLength(7));
    expect(plan.first.module, LearningModule.vocabulary);
    expect(plan.first.reason, contains('etkinlik kaydı'));
  });

  test('does not recommend from too little or invalid evidence', () {
    final result = LearningSkillRecommendationPlanner.build(
      readingSkills: const [
        GrammarTopicPerformance(topicId: 'detail', attempts: 2, correct: 0),
        GrammarTopicPerformance(topicId: 'inference', attempts: 5, correct: 6),
        GrammarTopicPerformance(topicId: 'unknownSkill', attempts: 9, correct: 1),
      ],
      listeningSkills: const [],
      now: DateTime(2027, 1, 14),
    );
    expect(result, isEmpty);
  });

  test('returns an immutable limited recommendation list', () {
    final result = LearningSkillRecommendationPlanner.build(
      readingSkills: const [
        GrammarTopicPerformance(topicId: 'detail', attempts: 5, correct: 1),
        GrammarTopicPerformance(topicId: 'inference', attempts: 5, correct: 2),
        GrammarTopicPerformance(topicId: 'mainIdea', attempts: 5, correct: 3),
        GrammarTopicPerformance(topicId: 'vocabularyInContext', attempts: 5, correct: 4),
      ],
      listeningSkills: const [],
      now: DateTime(2027, 1, 14),
      limit: 2,
    );
    expect(result, hasLength(2));
    expect(() => result.clear(), throwsUnsupportedError);
  });
}