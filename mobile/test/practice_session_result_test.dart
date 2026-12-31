import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/learning_engine.dart';

void main() {
  group('PracticeAnswerEvaluator', () {
    test('checks selected choice safely', () {
      expect(PracticeAnswerEvaluator.choice(selectedIndex: null, correctIndex: 2), isFalse);
      expect(PracticeAnswerEvaluator.choice(selectedIndex: 1, correctIndex: 2), isFalse);
      expect(PracticeAnswerEvaluator.choice(selectedIndex: 2, correctIndex: 2), isTrue);
    });
    test('normalizes accepted text answers', () {
      expect(PracticeAnswerEvaluator.text(answer: '  I have   finished. ', acceptedAnswers: ['I have finished']), isTrue);
      expect(PracticeAnswerEvaluator.text(answer: 'unfinished', acceptedAnswers: ['finished']), isFalse);
    });
    test('checks word order token by token', () {
      expect(PracticeAnswerEvaluator.wordOrder(selectedTokens: ['She', 'is', 'ready'], expectedTokens: ['she', 'is', 'ready']), isTrue);
      expect(PracticeAnswerEvaluator.wordOrder(selectedTokens: ['is', 'she', 'ready'], expectedTokens: ['she', 'is', 'ready']), isFalse);
      expect(PracticeAnswerEvaluator.wordOrder(selectedTokens: ['she'], expectedTokens: ['she', 'is']), isFalse);
    });
    test('requires every matching pair to be correct', () {
      expect(PracticeAnswerEvaluator.matching(selections: {0: 0, 1: 1, 2: 2}, pairCount: 3), isTrue);
      expect(PracticeAnswerEvaluator.matching(selections: {0: 0, 1: 2, 2: 1}, pairCount: 3), isFalse);
      expect(PracticeAnswerEvaluator.matching(selections: {0: 0, 1: 1}, pairCount: 3), isFalse);
      expect(PracticeAnswerEvaluator.matching(selections: {}, pairCount: 0), isFalse);
    });
  });

  group('PracticeSessionResult', () {
    test('calculates accuracy and incorrect answers', () {
      const result = PracticeSessionResult(
        totalItems: 12,
        correctAnswers: 9,
      );

      expect(result.incorrectAnswers, 3);
      expect(result.accuracyPercent, 75);
      expect(result.isPerfect, isFalse);
    });

    test('recognizes a perfect session', () {
      const result = PracticeSessionResult(
        totalItems: 8,
        correctAnswers: 8,
      );

      expect(result.incorrectAnswers, 0);
      expect(result.accuracyPercent, 100);
      expect(result.isPerfect, isTrue);
    });

    test('handles an empty session without division by zero', () {
      const result = PracticeSessionResult(
        totalItems: 0,
        correctAnswers: 0,
      );

      expect(result.accuracyPercent, 0);
      expect(result.isPerfect, isFalse);
    });

    test('rejects impossible score combinations', () {
      expect(
        () => PracticeSessionResult(totalItems: 3, correctAnswers: 4),
        throwsAssertionError,
      );
      expect(
        () => PracticeSessionResult(totalItems: -1, correctAnswers: 0),
        throwsAssertionError,
      );
    });
  });
}
