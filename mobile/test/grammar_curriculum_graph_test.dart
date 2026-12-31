import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/models/grammar_lesson.dart';

void main() {
  const question = GrammarQuestion(
    prompt: 'Choose one.',
    options: ['A', 'B'],
    correctIndex: 0,
    explanation: 'A is correct.',
  );

  GrammarLesson lesson(String id, {List<String> prerequisites = const []}) =>
      GrammarLesson(
        id: id,
        title: id,
        level: 'A1',
        status: 'prototype_draft',
        reviewRequiredBeforePublication: true,
        explanation: 'Explanation.',
        examples: const [],
        questions: const [question],
        prerequisiteIds: prerequisites,
      );

  test('grammar graph accepts a valid prerequisite chain', () {
    expect(
      () => GrammarCurriculumPlanner.validateGraph([
        lesson('a'),
        lesson('b', prerequisites: const ['a']),
        lesson('c', prerequisites: const ['b']),
      ]),
      returnsNormally,
    );
  });

  test('grammar graph rejects duplicate lesson IDs', () {
    expect(
      () => GrammarCurriculumPlanner.validateGraph([lesson('a'), lesson('a')]),
      throwsFormatException,
    );
  });

  test('grammar graph rejects missing prerequisite references', () {
    expect(
      () => GrammarCurriculumPlanner.validateGraph([
        lesson('a', prerequisites: const ['missing']),
      ]),
      throwsFormatException,
    );
  });

  test('grammar graph rejects direct and indirect prerequisite cycles', () {
    expect(
      () => GrammarCurriculumPlanner.validateGraph([
        lesson('a', prerequisites: const ['a']),
      ]),
      throwsFormatException,
    );
    expect(
      () => GrammarCurriculumPlanner.validateGraph([
        lesson('a', prerequisites: const ['b']),
        lesson('b', prerequisites: const ['c']),
        lesson('c', prerequisites: const ['a']),
      ]),
      throwsFormatException,
    );
  });
}
