import 'dart:math' as math;

/// A learner's response quality after revealing a vocabulary card.
enum ReviewRating {
  again,
  hard,
  good,
  easy,
}

/// Scheduling state for one vocabulary item.
class WordReviewState {
  const WordReviewState({
    required this.wordId,
    this.repetitions = 0,
    this.intervalDays = 0,
    this.easeFactor = 2.5,
    this.dueAt,
    this.lastReviewedAt,
    this.correctCount = 0,
    this.againCount = 0,
  });

  final String wordId;
  final int repetitions;
  final int intervalDays;
  final double easeFactor;
  final DateTime? dueAt;
  final DateTime? lastReviewedAt;
  final int correctCount;
  final int againCount;

  bool isDueAt(DateTime date) => dueAt == null || !dueAt!.isAfter(date);

  WordReviewState review(ReviewRating rating, DateTime now) {
    final nextEase = switch (rating) {
      ReviewRating.again => math.max(1.3, easeFactor - 0.2),
      ReviewRating.hard => math.max(1.3, easeFactor - 0.15),
      ReviewRating.good => easeFactor,
      ReviewRating.easy => math.min(3.2, easeFactor + 0.15),
    };

    final nextRepetitions = rating == ReviewRating.again
        ? 0
        : repetitions + 1;

    final nextInterval = switch (rating) {
      ReviewRating.again => 0,
      ReviewRating.hard => repetitions == 0
          ? 1
          : math.max(1, (math.max(1, intervalDays) * 1.2).round()),
      ReviewRating.good => switch (repetitions) {
          0 => 1,
          1 => 3,
          _ => math.max(1, (math.max(1, intervalDays) * nextEase).round()),
        },
      ReviewRating.easy => switch (repetitions) {
          0 => 2,
          1 => 5,
          _ => math.max(2, (math.max(1, intervalDays) * nextEase * 1.3).round()),
        },
    };

    return WordReviewState(
      wordId: wordId,
      repetitions: nextRepetitions,
      intervalDays: nextInterval,
      easeFactor: nextEase,
      dueAt: now.add(
        rating == ReviewRating.again
            ? const Duration(minutes: 10)
            : Duration(days: nextInterval),
      ),
      lastReviewedAt: now,
      correctCount: correctCount + (rating == ReviewRating.again ? 0 : 1),
      againCount: againCount + (rating == ReviewRating.again ? 1 : 0),
    );
  }

  Map<String, Object?> toJson() => {
        'wordId': wordId,
        'repetitions': repetitions,
        'intervalDays': intervalDays,
        'easeFactor': easeFactor,
        'dueAt': dueAt?.toIso8601String(),
        'lastReviewedAt': lastReviewedAt?.toIso8601String(),
        'correctCount': correctCount,
        'againCount': againCount,
      };

  factory WordReviewState.fromJson(Map<String, dynamic> json) {
    return WordReviewState(
      wordId: json['wordId'] as String,
      repetitions: json['repetitions'] as int? ?? 0,
      intervalDays: json['intervalDays'] as int? ?? 0,
      easeFactor: (json['easeFactor'] as num?)?.toDouble() ?? 2.5,
      dueAt: json['dueAt'] == null
          ? null
          : DateTime.parse(json['dueAt'] as String),
      lastReviewedAt: json['lastReviewedAt'] == null
          ? null
          : DateTime.parse(json['lastReviewedAt'] as String),
      correctCount: json['correctCount'] as int? ?? 0,
      againCount: json['againCount'] as int? ?? 0,
    );
  }
}

/// Small, deterministic gamification summary for a study session.
class StudySessionResult {
  const StudySessionResult({
    required this.reviewedWords,
    required this.knownWords,
    required this.reviewAgainWords,
  });

  final int reviewedWords;
  final int knownWords;
  final int reviewAgainWords;

  int get earnedXp => knownWords * 10 + reviewAgainWords * 2;

  double get successRate =>
      reviewedWords == 0 ? 0 : knownWords / reviewedWords;
}
