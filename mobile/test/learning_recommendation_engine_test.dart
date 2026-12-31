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