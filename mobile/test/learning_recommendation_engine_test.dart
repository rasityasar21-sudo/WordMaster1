import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/learning_engine.dart';
import 'package:wordmaster/learning_recommendation_engine.dart';

void main() {
  test('combines reading and listening skills and ranks weakest first', () {
    final result = LearningSkillRecommendationPlanner.build(
      readingSkills: const [
        GrammarTopicPerformance(topicId: 'detail', attempts: 10, correct: 8),
        GrammarTopicPerformance(topicId: 'inference', attempts: 5, correct: 2),
      ],
      listeningSkills: const [
        GrammarTopicPerformance(topicId: 'mainIdea', attempts: 8, correct: 6),
      ],
    );

    expect(result, hasLength(3));
    expect(result.first.module, LearningSkillModule.reading);
    expect(result.first.skillId, 'inference');
    expect(result.first.accuracy, 0.4);
    expect(result.last.skillId, 'detail');
  });

  test('does not recommend from too little or invalid evidence', () {
    final result = LearningSkillRecommendationPlanner.build(
      readingSkills: const [
        GrammarTopicPerformance(topicId: 'detail', attempts: 2, correct: 0),
        GrammarTopicPerformance(topicId: 'inference', attempts: 5, correct: 6),
        GrammarTopicPerformance(topicId: 'unknownSkill', attempts: 9, correct: 1),
      ],
      listeningSkills: const [],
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
      limit: 2,
    );

    expect(result, hasLength(2));
    expect(() => result.clear(), throwsUnsupportedError);
  });
}
