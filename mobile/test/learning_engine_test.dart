import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/learning_engine.dart';

void main() {
  group('WordReviewState', () {
    final now = DateTime.utc(2026, 12, 30, 12);

    test('new word is immediately due', () {
      const state = WordReviewState(wordId: 'apple');
      expect(state.isDueAt(now), isTrue);
    });

    test('good answer schedules first review for tomorrow', () {
      const state = WordReviewState(wordId: 'apple');
      final next = state.review(ReviewRating.good, now);

      expect(next.intervalDays, 1);
      expect(next.repetitions, 1);
      expect(next.dueAt, now.add(const Duration(days: 1)));
      expect(next.correctCount, 1);
    });

    test('again schedules a short retry and resets repetitions', () {
      const state = WordReviewState(
        wordId: 'apple',
        repetitions: 3,
        intervalDays: 12,
      );
      final next = state.review(ReviewRating.again, now);

      expect(next.repetitions, 0);
      expect(next.dueAt, now.add(const Duration(minutes: 10)));
      expect(next.againCount, 1);
    });

    test('easy answer gives a longer first interval', () {
      const state = WordReviewState(wordId: 'apple');
      final next = state.review(ReviewRating.easy, now);

      expect(next.intervalDays, 2);
      expect(next.easeFactor, greaterThan(2.5));
    });

    test('review state survives JSON round trip', () {
      final state = const WordReviewState(wordId: 'book')
          .review(ReviewRating.good, now);
      final restored = WordReviewState.fromJson(state.toJson());

      expect(restored.wordId, state.wordId);
      expect(restored.intervalDays, state.intervalDays);
      expect(restored.dueAt, state.dueAt);
      expect(restored.correctCount, state.correctCount);
    });
  });

  group('LearnerLevel', () {
    test('starts at level one with a bounded progress value', () {
      final level = LearnerLevel.fromTotalXp(0);

      expect(level.level, 1);
      expect(level.xpIntoLevel, 0);
      expect(level.xpForNextLevel, 100);
      expect(level.progress, 0);
    });

    test('moves to the next level at the exact threshold', () {
      final level = LearnerLevel.fromTotalXp(100);

      expect(level.level, 2);
      expect(level.xpIntoLevel, 0);
      expect(level.xpForNextLevel, 150);
    });

    test('does not confuse app level with language proficiency', () {
      final level = LearnerLevel.fromTotalXp(275);

      expect(level.level, 3);
      expect(level.xpIntoLevel, 25);
      expect(level.xpForNextLevel, 250);
      expect(level.progress, closeTo(0.1, 0.0001));
    });
  });

  test('XP is awarded by completed activity, not answer rating', () {
    expect(
      XpPolicy.pointsFor(LearningActivityType.vocabularyLesson),
      20,
    );
    expect(
      XpPolicy.pointsFor(LearningActivityType.vocabularyReview),
      15,
    );
    expect(
      XpPolicy.pointsFor(LearningActivityType.grammarLesson),
      25,
    );
  });

  test('recall rate remains separate from XP', () {
    const result = StudySessionResult(
      reviewedWords: 5,
      knownWords: 3,
      reviewAgainWords: 2,
    );

    expect(result.selfReportedRecallRate, 0.6);
  });
}
