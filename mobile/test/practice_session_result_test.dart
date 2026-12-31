import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/learning_engine.dart';

void main() {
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
