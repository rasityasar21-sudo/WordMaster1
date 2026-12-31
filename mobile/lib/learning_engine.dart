import 'dart:math' as math;

import 'models/study_content.dart';

enum ReviewRating { again, hard, good, easy }

/// Learning activities earn XP when the complete activity is finished.
/// A learner's self-rating never changes the XP reward.
enum LearningActivityType {
  vocabularyLesson,
  vocabularyReview,
  grammarLesson,
  grammarMixedPractice,
  listeningLesson,
  speakingPractice,
  readingLesson,
  collocationPractice,
  wordFamilyPractice,
  vocabularyMatchingPractice,
}

/// Normalized result model shared by vocabulary, grammar, and future practice modes.
class PracticeSessionResult {
  const PracticeSessionResult({
    required this.totalItems,
    required this.correctAnswers,
  })  : assert(totalItems >= 0),
        assert(correctAnswers >= 0),
        assert(correctAnswers <= totalItems);

  final int totalItems;
  final int correctAnswers;

  int get incorrectAnswers => totalItems - correctAnswers;
  int get accuracyPercent =>
      totalItems == 0 ? 0 : (correctAnswers * 100 / totalItems).round();
  bool get isPerfect => totalItems > 0 && correctAnswers == totalItems;
}

/// Shared answer checking for the exercise types used across learning modules.
class PracticeAnswerEvaluator {
  const PracticeAnswerEvaluator._();

  static bool choice({required int? selectedIndex, required int correctIndex}) =>
      selectedIndex != null && selectedIndex == correctIndex;

  static bool text({required String answer, required Iterable<String> acceptedAnswers}) {
    final normalized = _normalise(answer);
    if (normalized.isEmpty) return false;
    return acceptedAnswers.any((candidate) => _normalise(candidate) == normalized);
  }

  static bool wordOrder({required Iterable<String> selectedTokens, required Iterable<String> expectedTokens}) {
    final selected = selectedTokens.map(_normalise).toList(growable: false);
    final expected = expectedTokens.map(_normalise).toList(growable: false);
    if (selected.isEmpty || selected.length != expected.length) return false;
    for (var i = 0; i < selected.length; i++) {
      if (selected[i] != expected[i]) return false;
    }
    return true;
  }

  static bool matching({required Map<int, int> selections, required int pairCount}) {
    if (pairCount <= 0 || selections.length != pairCount) return false;
    for (var i = 0; i < pairCount; i++) {
      if (selections[i] != i) return false;
    }
    return true;
  }

  static String _normalise(String value) => value.trim()
      .replaceAll(RegExp(r'\\s+'), ' ')
      .replaceAll(RegExp(r'[.!?]+
  const XpPolicy._();

  static int pointsFor(LearningActivityType activity) => switch (activity) {
        LearningActivityType.vocabularyLesson => 20,
        LearningActivityType.vocabularyReview => 15,
        LearningActivityType.grammarLesson => 25,
        LearningActivityType.grammarMixedPractice => 0,
        LearningActivityType.listeningLesson => 20,
        LearningActivityType.speakingPractice => 20,
        LearningActivityType.readingLesson => 20,
        LearningActivityType.collocationPractice => 15,
        LearningActivityType.wordFamilyPractice => 15,
        LearningActivityType.vocabularyMatchingPractice => 10,
      };
}

class WordReviewState {
  const WordReviewState({
    required this.wordId,
    this.repetitions = 0,
    this.intervalDays = 0,
    this.stabilityDays = 0,
    this.easeFactor = 2.5,
    this.dueAt,
    this.lastReviewedAt,
    this.correctCount = 0,
    this.againCount = 0,
  });

  final String wordId;
  final int repetitions;
  final int intervalDays;
  /// Last scheduled interval in days; zero means a legacy state without it.
  final double stabilityDays;
  final double easeFactor;
  final DateTime? dueAt;
  final DateTime? lastReviewedAt;
  final int correctCount;
  final int againCount;

  bool isDueAt(DateTime date) => dueAt == null || !dueAt!.isAfter(date);

  WordReviewState review(ReviewRating rating, DateTime now) {
    final safeEase = easeFactor.isFinite
        ? easeFactor.clamp(1.3, 3.2).toDouble()
        : 2.5;
    final nextEase = switch (rating) {
      ReviewRating.again => math.max(1.3, safeEase - 0.2).toDouble(),
      ReviewRating.hard => math.max(1.3, safeEase - 0.15).toDouble(),
      ReviewRating.good => safeEase,
      ReviewRating.easy => math.min(3.2, safeEase + 0.15).toDouble(),
    };

    final nextRepetitions =
        rating == ReviewRating.again ? 0 : repetitions + 1;
    final previousStability = stabilityDays.isFinite && stabilityDays > 0
        ? stabilityDays
        : math.max(1, intervalDays).toDouble();
    final attempts = correctCount + againCount;
    final lapseRate = attempts <= 0 ? 0.0 : againCount / attempts;
    // A history of lapses shortens future intervals conservatively.
    final retentionFactor = (1 - (lapseRate.clamp(0.0, 1.0) * 0.25))
        .clamp(0.75, 1.0)
        .toDouble();

    final double nextStability = switch (rating) {
      ReviewRating.again => 0.5,
      ReviewRating.hard => repetitions == 0
          ? 1
          : (previousStability * 1.2 * retentionFactor)
              .clamp(1.0, 3650.0)
              .toDouble(),
      ReviewRating.good => repetitions == 0
          ? 1
          : (previousStability * nextEase * retentionFactor)
              .clamp(1.0, 3650.0)
              .toDouble(),
      ReviewRating.easy => repetitions == 0
          ? 2
          : (previousStability * nextEase * 1.3 * retentionFactor)
              .clamp(2.0, 3650.0)
              .toDouble(),
    };
    final nextInterval = rating == ReviewRating.again
        ? 0
        : nextStability.round().clamp(1, 3650).toInt();

    return WordReviewState(
      wordId: wordId,
      repetitions: nextRepetitions,
      intervalDays: nextInterval,
      stabilityDays: nextStability,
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
        'stabilityDays': stabilityDays,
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
      stabilityDays: (json['stabilityDays'] as num?)?.toDouble() ?? 0,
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



enum WordMasteryLevel {
  newWord,
  developing,
  familiar,
  mastered,
  needsPractice,
}

/// A conservative, explainable mastery estimate derived from saved self-ratings.
/// It is a progress indicator, not an objective test of language proficiency.
class WordMasteryAssessment {
  const WordMasteryAssessment({
    required this.level,
    required this.score,
    required this.totalRatings,
    required this.isReliable,
  });

  final WordMasteryLevel level;
  /// Percentage of positive self-ratings, from 0 to 100.
  final int score;
  final int totalRatings;
  /// At least three ratings are required before showing a confident label.
  final bool isReliable;

  factory WordMasteryAssessment.fromState(WordReviewState state) {
    final correct = state.correctCount < 0 ? 0 : state.correctCount;
    final again = state.againCount < 0 ? 0 : state.againCount;
    final total = correct + again;
    if (total == 0) {
      return const WordMasteryAssessment(
        level: WordMasteryLevel.newWord,
        score: 0,
        totalRatings: 0,
        isReliable: false,
      );
    }

    final score = ((correct / total) * 100).round().clamp(0, 100).toInt();
    final reliable = total >= 3;
    final lapseRate = again / total;
    final level = !reliable
        ? WordMasteryLevel.developing
        : lapseRate >= 0.4
            ? WordMasteryLevel.needsPractice
            : total >= 8 &&
                    correct >= 6 &&
                    lapseRate <= 0.1 &&
                    state.repetitions >= 5
                ? WordMasteryLevel.mastered
                : score >= 75
                    ? WordMasteryLevel.familiar
                    : WordMasteryLevel.developing;

    return WordMasteryAssessment(
      level: level,
      score: score,
      totalRatings: total,
      isReliable: reliable,
    );
  }
}

enum WordDifficultyLevel { newWord, easy, medium, hard }

/// Estimates practice difficulty from a learner's own review history.
/// It is a prioritization signal, not an objective measure of ability.
class WordDifficultyAssessment {
  const WordDifficultyAssessment({
    required this.level,
    required this.score,
    required this.totalRatings,
  });

  final WordDifficultyLevel level;
  final int score;
  final int totalRatings;

  factory WordDifficultyAssessment.fromState(WordReviewState state) {
    final total = state.correctCount + state.againCount;
    if (total == 0) {
      return const WordDifficultyAssessment(
        level: WordDifficultyLevel.newWord,
        score: 0,
        totalRatings: 0,
      );
    }

    final lapseRate = state.againCount / total;
    final easePenalty =
        ((2.5 - state.easeFactor).clamp(0.0, 1.2) / 1.2);
    final score = ((lapseRate * 70) + (easePenalty * 30))
        .round()
        .clamp(0, 100)
        .toInt();
    final level = score >= 60
        ? WordDifficultyLevel.hard
        : score >= 30
            ? WordDifficultyLevel.medium
            : WordDifficultyLevel.easy;

    return WordDifficultyAssessment(
      level: level,
      score: score,
      totalRatings: total,
    );
  }
}

/// Deterministic planner for a manageable daily review queue.
///
/// Overdue cards come first. When cards are equally overdue, cards with more
/// lapses and lower ease are prioritized, followed by the oldest review.
/// The cap prevents a large backlog from overwhelming one study session.
class ReviewQueuePlanner {
  const ReviewQueuePlanner._();

  static List<WordReviewState> selectDue({
    required Iterable<WordReviewState> states,
    required DateTime now,
    int limit = 20,
  }) {
    if (limit <= 0) return const [];
    final due = states.where((state) => state.isDueAt(now)).toList()
      ..sort((a, b) {
        final aDue = a.dueAt;
        final bDue = b.dueAt;
        if (aDue == null && bDue != null) return -1;
        if (aDue != null && bDue == null) return 1;
        if (aDue != null && bDue != null) {
          final overdueOrder = aDue.compareTo(bDue);
          if (overdueOrder != 0) return overdueOrder;
        }
        final difficultyOrder =
            WordDifficultyAssessment.fromState(b).score.compareTo(
                  WordDifficultyAssessment.fromState(a).score,
                );
        if (difficultyOrder != 0) return difficultyOrder;
        final aLast = a.lastReviewedAt;
        final bLast = b.lastReviewedAt;
        if (aLast == null && bLast != null) return -1;
        if (aLast != null && bLast == null) return 1;
        if (aLast != null && bLast != null) {
          final oldestOrder = aLast.compareTo(bLast);
          if (oldestOrder != 0) return oldestOrder;
        }
        return a.wordId.compareTo(b.wordId);
      });
    return List.unmodifiable(due.take(limit));
  }
}



/// Orders vocabulary for an adaptive session using only recorded review data.
/// Priority is: repeated lapses, due reviews, unseen words, then other words.
/// Missing history is treated as unseen, never as poor performance.
class AdaptiveVocabularyQuizPlanner {
  const AdaptiveVocabularyQuizPlanner._();

  static List<StudyWord> selectWords({
    required Iterable<StudyWord> words,
    required Iterable<WordReviewState> states,
    required DateTime now,
    int limit = 10,
  }) {
    if (limit <= 0) return const [];
    final stateById = <String, WordReviewState>{
      for (final state in states) state.wordId: state,
    };
    final candidates = <({
      StudyWord word,
      int priority,
      int difficulty,
      DateTime? dueAt,
      int attempts,
    })>[];

    final seenIds = <String>{};
    for (final word in words) {
      if (!seenIds.add(word.id)) continue;
      final relatedIds = <String>{word.id, ...word.senses.map((sense) => sense.id)};
      final relatedStates = relatedIds
          .map((id) => stateById[id])
          .whereType<WordReviewState>()
          .toList(growable: false);
      final attempts = relatedStates.fold<int>(
        0,
        (sum, state) => sum + state.correctCount + state.againCount,
      );
      final repeatedLapses = relatedStates.any(
        (state) => state.correctCount + state.againCount >= 3 &&
            state.againCount >= 2,
      );
      final dueStates = relatedStates.where((state) => state.isDueAt(now));
      final dueAt = dueStates
          .map((state) => state.dueAt)
          .whereType<DateTime>()
          .fold<DateTime?>(null, (earliest, date) =>
              earliest == null || date.isBefore(earliest) ? date : earliest);
      final difficulty = relatedStates.isEmpty
          ? 0
          : relatedStates
              .map((state) => WordDifficultyAssessment.fromState(state).score)
              .fold<int>(0, (highest, score) => score > highest ? score : highest);
      final priority = repeatedLapses
          ? 0
          : dueAt != null || relatedStates.any((state) => state.dueAt == null)
              ? 1
              : attempts == 0
                  ? 2
                  : 3;
      candidates.add((
        word: word,
        priority: priority,
        difficulty: difficulty,
        dueAt: dueAt,
        attempts: attempts,
      ));
    }

    candidates.sort((a, b) {
      final priorityOrder = a.priority.compareTo(b.priority);
      if (priorityOrder != 0) return priorityOrder;
      final difficultyOrder = b.difficulty.compareTo(a.difficulty);
      if (difficultyOrder != 0) return difficultyOrder;
      if (a.dueAt != null && b.dueAt != null) {
        final dueOrder = a.dueAt!.compareTo(b.dueAt!);
        if (dueOrder != 0) return dueOrder;
      } else if (a.dueAt == null && b.dueAt != null) {
        return 1;
      } else if (a.dueAt != null && b.dueAt == null) {
        return -1;
      }
      final attemptsOrder = a.attempts.compareTo(b.attempts);
      if (attemptsOrder != 0) return attemptsOrder;
      return a.word.id.compareTo(b.word.id);
    });

    return List.unmodifiable(candidates.take(limit).map((item) => item.word));
  }
}

/// Selects repeatedly difficult words for a focused practice session.
class WordPracticePlanner {
  const WordPracticePlanner._();

  static List<WordReviewState> select({
    required Iterable<WordReviewState> states,
    int limit = 5,
  }) {
    if (limit <= 0) return const [];
    final candidates = states.where((state) {
      final attempts = state.correctCount + state.againCount;
      return attempts >= 3 && state.againCount >= 2;
    }).toList()
      ..sort((a, b) {
        final scoreOrder = WordDifficultyAssessment.fromState(b)
            .score
            .compareTo(WordDifficultyAssessment.fromState(a).score);
        if (scoreOrder != 0) return scoreOrder;
        return a.wordId.compareTo(b.wordId);
      });
    return List.unmodifiable(candidates.take(limit));
  }
}



/// Summarizes the last seven calendar days without extrapolating missing data.
class WeeklyLearningReport {
  const WeeklyLearningReport({
    required this.activeDays,
    required this.totalStudySeconds,
    required this.totalWordsReviewed,
  });

  final int activeDays;
  final int totalStudySeconds;
  final int totalWordsReviewed;

  int get averageSecondsPerActiveDay =>
      activeDays == 0 ? 0 : totalStudySeconds ~/ activeDays;

  static WeeklyLearningReport fromDailyTotals({
    required Iterable<int> studySeconds,
    required Iterable<int> wordsReviewed,
  }) {
    final seconds = studySeconds.map((value) => value < 0 ? 0 : value).toList();
    final words = wordsReviewed.map((value) => value < 0 ? 0 : value).toList();
    final days = seconds.length > words.length ? seconds.length : words.length;
    var activeDays = 0;
    var totalSeconds = 0;
    var totalWords = 0;
    for (var index = 0; index < days; index++) {
      final daySeconds = index < seconds.length ? seconds[index] : 0;
      final dayWords = index < words.length ? words[index] : 0;
      if (daySeconds > 0 || dayWords > 0) activeDays++;
      totalSeconds += daySeconds;
      totalWords += dayWords;
    }
    return WeeklyLearningReport(
      activeDays: activeDays,
      totalStudySeconds: totalSeconds,
      totalWordsReviewed: totalWords,
    );
  }
}

/// Returns the most recently reviewed words for a compact learning-history view.
/// Words without a review timestamp are excluded; ties use a stable word ID.
class WordLearningHistoryPlanner {
  const WordLearningHistoryPlanner._();

  static List<WordReviewState> latest({
    required Iterable<WordReviewState> states,
    int limit = 10,
  }) {
    if (limit <= 0) return const [];
    final reviewed = states
        .where((state) => state.lastReviewedAt != null)
        .toList()
      ..sort((a, b) {
        final timeOrder = b.lastReviewedAt!.compareTo(a.lastReviewedAt!);
        if (timeOrder != 0) return timeOrder;
        return a.wordId.compareTo(b.wordId);
      });
    return List.unmodifiable(reviewed.take(limit));
  }
}

/// A transparent daily workload suggestion. It is a heuristic, not a
/// prediction of learning ability; learners can still choose any activity.
class DailyStudyPlan {
  const DailyStudyPlan({
    required this.remainingMinutes,
    required this.reviewWords,
    required this.newWords,
  });

  final int remainingMinutes;
  final int reviewWords;
  final int newWords;

  static DailyStudyPlan build({
    required int dailyGoalMinutes,
    required int studiedSeconds,
    required int dueReviewCount,
    required int unseenWordCount,
    double? recallRate,
    int maxReviewWords = 20,
  }) {
    final goal = dailyGoalMinutes < 0 ? 0 : dailyGoalMinutes;
    final studiedMinutes = (studiedSeconds < 0 ? 0 : studiedSeconds) ~/ 60;
    final remaining = (goal - studiedMinutes).clamp(0, goal).toInt();
    final reviewLimit = maxReviewWords < 0 ? 0 : maxReviewWords;
    final reviews = dueReviewCount.clamp(0, reviewLimit).toInt();

    if (remaining == 0 || unseenWordCount <= 0) {
      return DailyStudyPlan(
        remainingMinutes: remaining,
        reviewWords: reviews,
        newWords: 0,
      );
    }

    // Keep first-time learning modest while a large review backlog exists.
    var suggestedNewWords = remaining >= 10 ? 5 : (remaining >= 5 ? 3 : 1);
    if (dueReviewCount >= 10) {
      suggestedNewWords = (suggestedNewWords / 2).ceil();
    }
    // When recent self-ratings show low recall, reduce new material rather
    // than increasing workload. Missing data leaves the default plan intact.
    if (recallRate != null &&
        recallRate.isFinite &&
        recallRate >= 0 &&
        recallRate <= 1 &&
        recallRate < 0.5) {
      suggestedNewWords = (suggestedNewWords / 2).ceil();
    }
    suggestedNewWords = suggestedNewWords.clamp(0, unseenWordCount).toInt();

    return DailyStudyPlan(
      remainingMinutes: remaining,
      reviewWords: reviews,
      newWords: suggestedNewWords,
    );
  }
}


/// Aggregate, self-reported recall signals from saved word ratings.
/// A word is flagged for extra practice only after enough observations,
/// avoiding strong conclusions from a single difficult answer.
class WordRecallAnalytics {
  const WordRecallAnalytics({
    required this.wordsTracked,
    required this.totalRatings,
    required this.correctRatings,
    required this.againRatings,
    required this.wordsNeedingPractice,
  });

  final int wordsTracked;
  final int totalRatings;
  final int correctRatings;
  final int againRatings;
  final int wordsNeedingPractice;

  double? get recallRate =>
      totalRatings == 0 ? null : correctRatings / totalRatings;

  static WordRecallAnalytics fromStates(
    Iterable<WordReviewState> states,
  ) {
    var wordsTracked = 0;
    var totalRatings = 0;
    var correctRatings = 0;
    var againRatings = 0;
    var wordsNeedingPractice = 0;

    for (final state in states) {
      final attempts = state.correctCount + state.againCount;
      if (attempts == 0) continue;
      wordsTracked++;
      totalRatings += attempts;
      correctRatings += state.correctCount;
      againRatings += state.againCount;
      if (attempts >= 3 && state.againCount >= 2) {
        wordsNeedingPractice++;
      }
    }

    return WordRecallAnalytics(
      wordsTracked: wordsTracked,
      totalRatings: totalRatings,
      correctRatings: correctRatings,
      againRatings: againRatings,
      wordsNeedingPractice: wordsNeedingPractice,
    );
  }
}

class GrammarTopicPerformance {
  const GrammarTopicPerformance({
    required this.topicId,
    required this.attempts,
    required this.correct,
  });

  final String topicId;
  final int attempts;
  final int correct;

  double? get accuracy => attempts <= 0
      ? null
      : correct.clamp(0, attempts) / attempts;
}

class GrammarTopicMastery {
  const GrammarTopicMastery({
    required this.topicId,
    required this.lifetimeAttempts,
    required this.lifetimeCorrect,
    required this.recentAttempts,
    required this.recentCorrect,
    required this.lastPracticedAt,
  });

  final String topicId;
  final int lifetimeAttempts;
  final int lifetimeCorrect;
  final int recentAttempts;
  final int recentCorrect;
  final DateTime? lastPracticedAt;

  double get lifetimeAccuracy =>
      lifetimeAttempts <= 0 ? 0 : lifetimeCorrect / lifetimeAttempts;

  double? get recentAccuracy =>
      recentAttempts <= 0 ? null : recentCorrect / recentAttempts;

  /// Recent evidence is weighted more heavily only after three observations.
  double get effectiveAccuracy {
    final recent = recentAccuracy;
    if (recent == null || recentAttempts < 3) return lifetimeAccuracy;
    return (recent * 0.65) + (lifetimeAccuracy * 0.35);
  }

  int get priority => ((1 - effectiveAccuracy) * 100).round();

  GrammarMasteryStage get stage {
    if (lifetimeAttempts < 3) return GrammarMasteryStage.developing;
    final recent = recentAccuracy;
    if (lifetimeAttempts >= 10 &&
        effectiveAccuracy >= 0.9 &&
        recentAttempts >= 3 &&
        recent != null &&
        recent >= 0.85) {
      return GrammarMasteryStage.mastered;
    }
    if (lifetimeAttempts >= 5 && effectiveAccuracy >= 0.75) {
      return GrammarMasteryStage.secure;
    }
    return GrammarMasteryStage.developing;
  }
}

enum GrammarMasteryStage {
  newlyLearned,
  developing,
  secure,
  mastered,
}

extension GrammarMasteryStageLabels on GrammarMasteryStage {
  String get label => switch (this) {
        GrammarMasteryStage.newlyLearned => 'Yeni öğrenildi',
        GrammarMasteryStage.developing => 'Gelişiyor',
        GrammarMasteryStage.secure => 'İyi öğrenildi',
        GrammarMasteryStage.mastered => 'Ustalaşıldı',
      };

  String get nextAction => switch (this) {
        GrammarMasteryStage.newlyLearned =>
          'Temel açıklamayı öğren ve ilk kısa alıştırmayı tamamla.',
        GrammarMasteryStage.developing =>
          'Kısa konu tekrarı yap ve farklı soru tipleri çöz.',
        GrammarMasteryStage.secure =>
          'Bilgiyi korumak için aralıklı tekrar yap.',
        GrammarMasteryStage.mastered =>
          'Şimdilik yeni konuya geç; ileride karma testle kontrol et.',
      };
}

class GrammarMasteryRouteItem {
  const GrammarMasteryRouteItem({
    required this.topicId,
    required this.stage,
    required this.accuracy,
    required this.attempts,
    required this.action,
  });

  final String topicId;
  final GrammarMasteryStage stage;
  final double accuracy;
  final int attempts;
  final String action;
}

/// Keeps adaptive grammar recommendations inside the learner's selected CEFR level.
/// Grammar topic IDs use the stable `en-tr-<level>-...` content convention.
class GrammarTopicLevelFilter {
  const GrammarTopicLevelFilter._();

  static List<GrammarTopicPerformance> filter({
    required Iterable<GrammarTopicPerformance> topics,
    required String level,
  }) {
    const supportedLevels = {'a1', 'a2', 'b1', 'b2', 'c1', 'c2'};
    final normalizedLevel = level.trim().toLowerCase();
    if (!supportedLevels.contains(normalizedLevel)) return const [];
    final prefix = 'en-tr-$normalizedLevel-';
    final seen = <String>{};
    return List.unmodifiable(topics.where((topic) {
      final id = topic.topicId.trim().toLowerCase();
      return id.startsWith(prefix) && seen.add(id);
    }));
  }
}

/// Creates a deterministic topic route from recorded evidence only.
class GrammarMasteryRoutePlanner {
  const GrammarMasteryRoutePlanner._();

  static List<GrammarMasteryRouteItem> build({
    required Iterable<GrammarTopicPerformance> topics,
    required Iterable<GrammarTopicMastery> masteries,
    int limit = 8,
  }) {
    if (limit <= 0) return const [];
    final masteryById = {
      for (final item in masteries) item.topicId: item,
    };
    final result = <GrammarMasteryRouteItem>[];
    final seen = <String>{};
    for (final topic in topics) {
      final id = topic.topicId.trim();
      if (id.isEmpty || !seen.add(id)) continue;
      final mastery = masteryById[id];
      final attempts = mastery?.lifetimeAttempts ?? topic.attempts;
      final accuracy = mastery?.effectiveAccuracy ?? topic.accuracy ?? 0;
      final stage = mastery?.stage ??
          (attempts <= 0
              ? GrammarMasteryStage.newlyLearned
              : GrammarMasteryStage.developing);
      result.add(GrammarMasteryRouteItem(
        topicId: id,
        stage: stage,
        accuracy: accuracy.clamp(0.0, 1.0).toDouble(),
        attempts: attempts < 0 ? 0 : attempts,
        action: stage.nextAction,
      ));
    }
    result.sort((a, b) {
      final stageOrder = a.stage.index.compareTo(b.stage.index);
      if (stageOrder != 0) return stageOrder;
      final accuracyOrder = a.accuracy.compareTo(b.accuracy);
      if (accuracyOrder != 0) return accuracyOrder;
      final attemptOrder = a.attempts.compareTo(b.attempts);
      if (attemptOrder != 0) return attemptOrder;
      return a.topicId.compareTo(b.topicId);
    });
    return List.unmodifiable(result.take(limit));
  }
}

/// Builds transparent topic mastery signals from dated daily aggregates.
class GrammarTopicMasteryPlanner {
  const GrammarTopicMasteryPlanner._();

  static List<GrammarTopicMastery> build({
    required Map<String, Map<String, GrammarTopicPerformance>> dailyTopicStats,
    required DateTime now,
    int recentWindowDays = 14,
    int minimumLifetimeAttempts = 1,
    int limit = 100,
  }) {
    if (limit <= 0) return const [];
    final window = recentWindowDays.clamp(1, 365).toInt();
    final minimum = minimumLifetimeAttempts < 1 ? 1 : minimumLifetimeAttempts;
    final today = DateTime(now.year, now.month, now.day);
    final cutoff = today.subtract(Duration(days: window - 1));
    final totals = <String, _GrammarTopicMasteryTotals>{};

    for (final dayEntry in dailyTopicStats.entries) {
      final parsed = DateTime.tryParse(dayEntry.key);
      if (parsed == null) continue;
      final day = DateTime(parsed.year, parsed.month, parsed.day);
      if (day.isAfter(today)) continue;
      for (final topicEntry in dayEntry.value.entries) {
        final id = topicEntry.key.trim();
        final value = topicEntry.value;
        if (id.isEmpty ||
            value.attempts <= 0 ||
            value.correct < 0 ||
            value.correct > value.attempts) {
          continue;
        }
        final total = totals.putIfAbsent(id, () => _GrammarTopicMasteryTotals());
        total.lifetimeAttempts += value.attempts;
        total.lifetimeCorrect += value.correct;
        if (!day.isBefore(cutoff) && !day.isAfter(today)) {
          total.recentAttempts += value.attempts;
          total.recentCorrect += value.correct;
        }
        if (total.lastPracticedAt == null ||
            day.isAfter(total.lastPracticedAt!)) {
          total.lastPracticedAt = day;
        }
      }
    }

    final result = <GrammarTopicMastery>[];
    for (final entry in totals.entries) {
      final value = entry.value;
      if (value.lifetimeAttempts < minimum) continue;
      result.add(GrammarTopicMastery(
        topicId: entry.key,
        lifetimeAttempts: value.lifetimeAttempts,
        lifetimeCorrect: value.lifetimeCorrect,
        recentAttempts: value.recentAttempts,
        recentCorrect: value.recentCorrect,
        lastPracticedAt: value.lastPracticedAt,
      ));
    }
    result.sort((a, b) {
      final priorityOrder = b.priority.compareTo(a.priority);
      if (priorityOrder != 0) return priorityOrder;
      final sampleOrder = b.lifetimeAttempts.compareTo(a.lifetimeAttempts);
      if (sampleOrder != 0) return sampleOrder;
      return a.topicId.compareTo(b.topicId);
    });
    return List.unmodifiable(result.take(limit));
  }
}

class _GrammarTopicMasteryTotals {
  int lifetimeAttempts = 0;
  int lifetimeCorrect = 0;
  int recentAttempts = 0;
  int recentCorrect = 0;
  DateTime? lastPracticedAt;
}

class GrammarPracticeRecommendation {
  const GrammarPracticeRecommendation({
    required this.topicId,
    required this.accuracy,
    required this.attempts,
    required this.priority,
  });

  final String topicId;
  final double accuracy;
  final int attempts;
  final int priority;
}

class GrammarTopicSchedule {
  const GrammarTopicSchedule({
    required this.topicId,
    required this.accuracy,
    required this.attempts,
    required this.nextReviewAt,
    required this.intervalDays,
    required this.isDue,
    this.recentAccuracy,
  });

  final String topicId;
  final double accuracy;
  final int attempts;
  final DateTime nextReviewAt;
  final int intervalDays;
  final bool isDue;
  final double? recentAccuracy;
}

/// A transparent heuristic schedule. It uses the last recorded practice date
/// and measured accuracy; it is not a calibrated memory model.
class GrammarTopicSchedulePlanner {
  const GrammarTopicSchedulePlanner._();

  static List<GrammarTopicSchedule> build({
    required Iterable<GrammarTopicPerformance> topics,
    required Map<String, DateTime> lastPracticedAt,
    required DateTime now,
    Map<String, GrammarTopicMastery> masteryByTopic = const {},
    int minimumAttempts = 5,
    int limit = 5,
  }) {
    if (limit <= 0) return const [];
    final minimum = minimumAttempts < 1 ? 1 : minimumAttempts;
    final schedules = <GrammarTopicSchedule>[];
    for (final topic in topics) {
      final id = topic.topicId.trim();
      if (id.isEmpty ||
          topic.attempts < minimum ||
          topic.attempts <= 0 ||
          topic.correct < 0 ||
          topic.correct > topic.attempts) {
        continue;
      }
      final lifetimeAccuracy = topic.accuracy;
      if (lifetimeAccuracy == null) continue;
      final mastery = masteryByTopic[id];
      final accuracy = mastery?.effectiveAccuracy ?? lifetimeAccuracy;
      final intervalDays = accuracy < 0.5
          ? 1
          : accuracy < 0.7
              ? 3
              : accuracy < 0.85
                  ? 7
                  : 14;
      final last = lastPracticedAt[id];
      final dueAt = last == null
          ? now
          : DateTime(last.year, last.month, last.day)
              .add(Duration(days: intervalDays));
      schedules.add(GrammarTopicSchedule(
        topicId: id,
        accuracy: accuracy,
        attempts: topic.attempts,
        nextReviewAt: dueAt,
        intervalDays: intervalDays,
        isDue: !dueAt.isAfter(now),
        recentAccuracy: mastery?.recentAccuracy,
      ));
    }
    schedules.sort((a, b) {
      if (a.isDue != b.isDue) return a.isDue ? -1 : 1;
      final dueOrder = a.nextReviewAt.compareTo(b.nextReviewAt);
      if (dueOrder != 0) return dueOrder;
      final accuracyOrder = a.accuracy.compareTo(b.accuracy);
      if (accuracyOrder != 0) return accuracyOrder;
      return a.topicId.compareTo(b.topicId);
    });
    return List.unmodifiable(schedules.take(limit));
  }
}

/// Orders grammar topics by observed difficulty, ignoring topics with too
/// little evidence. This is a practice aid, not a grade or ability diagnosis.
class GrammarTopicPlanner {
  const GrammarTopicPlanner._();

  static List<GrammarPracticeRecommendation> prioritize({
    required Iterable<GrammarTopicPerformance> topics,
    int minimumAttempts = 5,
    int limit = 5,
  }) {
    if (limit <= 0) return const [];
    final minimum = minimumAttempts < 1 ? 1 : minimumAttempts;
    final candidates = <GrammarPracticeRecommendation>[];
    for (final topic in topics) {
      final id = topic.topicId.trim();
      if (id.isEmpty ||
          topic.attempts < minimum ||
          topic.attempts <= 0 ||
          topic.correct < 0 ||
          topic.correct > topic.attempts) {
        continue;
      }
      final accuracy = topic.accuracy;
      if (accuracy == null) continue;
      candidates.add(GrammarPracticeRecommendation(
        topicId: id,
        accuracy: accuracy,
        attempts: topic.attempts,
        priority: ((1 - accuracy) * 100).round(),
      ));
    }
    candidates.sort((a, b) {
      final priorityOrder = b.priority.compareTo(a.priority);
      if (priorityOrder != 0) return priorityOrder;
      final sampleOrder = b.attempts.compareTo(a.attempts);
      if (sampleOrder != 0) return sampleOrder;
      return a.topicId.compareTo(b.topicId);
    });
    return List.unmodifiable(candidates.take(limit));
  }
}


enum StudyRouteActivity { vocabularyReview, vocabularyNew, grammarPractice }

class StudyRouteStep {
  const StudyRouteStep({
    required this.activity,
    required this.title,
    required this.targetCount,
    required this.minutes,
    required this.reason,
  });

  final StudyRouteActivity activity;
  final String title;
  final int targetCount;
  final int minutes;
  final String reason;
}

class AdaptiveStudyRoute {
  const AdaptiveStudyRoute({
    required this.steps,
    required this.totalMinutes,
    required this.focus,
  });

  final List<StudyRouteStep> steps;
  final int totalMinutes;
  final String focus;
}

/// Builds a practical daily route from available work and recorded weaknesses.
/// It never invents listening/speaking scores when those domains lack data.
class AdaptiveStudyRoutePlanner {
  const AdaptiveStudyRoutePlanner._();

  static AdaptiveStudyRoute build({
    required int remainingMinutes,
    required int dueReviewCount,
    required int unseenWordCount,
    Iterable<GrammarPracticeRecommendation> grammarRecommendations = const [],
  }) {
    final budget = remainingMinutes.clamp(0, 180).toInt();
    if (budget == 0) {
      return const AdaptiveStudyRoute(
        steps: [],
        totalMinutes: 0,
        focus: 'Bugünkü çalışma hedefin tamamlandı.',
      );
    }

    final steps = <StudyRouteStep>[];
    var remaining = budget;
    final due = dueReviewCount.clamp(0, 10000);
    final unseen = unseenWordCount.clamp(0, 10000);
    final grammar = grammarRecommendations.toList(growable: false)
      ..sort((a, b) {
        final priorityOrder = b.priority.compareTo(a.priority);
        if (priorityOrder != 0) return priorityOrder;
        return a.topicId.compareTo(b.topicId);
      });

    if (due > 0 && remaining >= 2) {
      final minutes = remaining >= 8
          ? (remaining * 0.4).round().clamp(2, 12).toInt()
          : remaining;
      final count = due.clamp(1, minutes * 3).toInt();
      steps.add(StudyRouteStep(
        activity: StudyRouteActivity.vocabularyReview,
        title: 'Kelime tekrarı',
        targetCount: count,
        minutes: minutes,
        reason: 'Tekrar zamanı gelen $due kelime var.',
      ));
      remaining -= minutes;
    }

    if (grammar.isNotEmpty && remaining >= 3) {
      final recommendation = grammar.first;
      final minutes = remaining >= 8
            ? (remaining * 0.35).round().clamp(3, 10).toInt()
            : remaining;
      steps.add(StudyRouteStep(
        activity: StudyRouteActivity.grammarPractice,
        title: 'Gramer pratiği',
        targetCount: recommendation.attempts.clamp(1, 10).toInt(),
        minutes: minutes,
        reason: 'Öncelikli konu: ${recommendation.topicId} (%${(recommendation.accuracy * 100).round()} başarı).',
      ));
      remaining -= minutes;
    }

    if (unseen > 0 && remaining >= 2) {
      final minutes = remaining;
      final count = unseen.clamp(1, (minutes * 1.5).ceil()).toInt();
      steps.add(StudyRouteStep(
        activity: StudyRouteActivity.vocabularyNew,
        title: 'Yeni kelimeler',
        targetCount: count,
        minutes: minutes,
        reason: 'Yeni kelime öğrenmek için kalan süreni kullan.',
      ));
      remaining = 0;
    }

    if (steps.isEmpty && remaining > 0) {
      steps.add(StudyRouteStep(
        activity: StudyRouteActivity.vocabularyNew,
        title: 'Serbest kelime çalışması',
        targetCount: 0,
        minutes: remaining,
        reason: 'Hazır tekrar veya gramer görevi bulunamadı.',
      ));
    }

    final total = steps.fold<int>(0, (sum, step) => sum + step.minutes);
    final focus = grammar.isNotEmpty && due > 0
        ? 'Kelime tekrarını ve zayıf gramer konunu birlikte güçlendir.'
        : due > 0
            ? 'Öncelik: zamanında tekrar.'
            : grammar.isNotEmpty
                ? 'Öncelik: gelişime açık gramer konusu.'
                : 'Yeni kelimelerle kelime dağarcığını geliştir.';
    return AdaptiveStudyRoute(
      steps: List.unmodifiable(steps),
      totalMinutes: total,
      focus: focus,
    );
  }
}

enum LearningDomain { vocabulary, grammar, listening, speaking, reading }

class LearningDomainMetric {
  const LearningDomainMetric({
    required this.domain,
    required this.attempts,
    required this.correct,
  });

  final LearningDomain domain;
  final int attempts;
  final int correct;

  double? get accuracy =>
      attempts <= 0 ? null : correct.clamp(0, attempts) / attempts;
}

/// Compares only domains with enough recorded answers; missing data is not
/// treated as poor performance and never receives a fabricated score.
class LearningProfileReport {
  const LearningProfileReport({
    required this.metrics,
    required this.minimumAttempts,
  });

  final List<LearningDomainMetric> metrics;
  final int minimumAttempts;

  LearningDomainMetric? get recommendedFocus {
    final measured = metrics
        .where((metric) =>
            metric.attempts >= minimumAttempts && metric.accuracy != null)
        .toList()
      ..sort((a, b) {
        final accuracyOrder = a.accuracy!.compareTo(b.accuracy!);
        if (accuracyOrder != 0) return accuracyOrder;
        return a.domain.index.compareTo(b.domain.index);
      });
    return measured.isEmpty ? null : measured.first;
  }

  static LearningProfileReport build({
    required int vocabularyAttempts,
    required int vocabularyCorrect,
    required int grammarAttempts,
    required int grammarCorrect,
    int minimumAttempts = 5,
  }) {
    final safeMinimum = minimumAttempts < 1 ? 1 : minimumAttempts;
    return LearningProfileReport(
      minimumAttempts: safeMinimum,
      metrics: List.unmodifiable([
        LearningDomainMetric(
          domain: LearningDomain.vocabulary,
          attempts: vocabularyAttempts < 0 ? 0 : vocabularyAttempts,
          correct: vocabularyCorrect < 0 ? 0 : vocabularyCorrect,
        ),
        LearningDomainMetric(
          domain: LearningDomain.grammar,
          attempts: grammarAttempts < 0 ? 0 : grammarAttempts,
          correct: grammarCorrect < 0 ? 0 : grammarCorrect,
        ),
        const LearningDomainMetric(
          domain: LearningDomain.listening,
          attempts: 0,
          correct: 0,
        ),
        const LearningDomainMetric(
          domain: LearningDomain.speaking,
          attempts: 0,
          correct: 0,
        ),
        const LearningDomainMetric(
          domain: LearningDomain.reading,
          attempts: 0,
          correct: 0,
        ),
      ]),
    );
  }
}

class StudySessionResult {
  const StudySessionResult({
    required this.reviewedWords,
    required this.knownWords,
    required this.reviewAgainWords,
  });

  final int reviewedWords;
  final int knownWords;
  final int reviewAgainWords;

  /// A learning-quality metric, not an XP multiplier.
  double get selfReportedRecallRate =>
      reviewedWords == 0 ? 0 : knownWords / reviewedWords;
}

/// XP-based motivation level. This is a progress marker, not a CEFR level.
class LearnerLevel {
  const LearnerLevel({
    required this.level,
    required this.xpIntoLevel,
    required this.xpForNextLevel,
    required this.totalXp,
  });

  static const List<int> _thresholds = [
    0,
    100,
    250,
    500,
    900,
    1400,
    2100,
    3000,
  ];

  final int level;
  final int xpIntoLevel;
  final int xpForNextLevel;
  final int totalXp;

  double get progress => xpForNextLevel <= 0
      ? 1
      : (xpIntoLevel / xpForNextLevel).clamp(0, 1).toDouble();

  static LearnerLevel fromTotalXp(int totalXp) {
    final safeXp = totalXp < 0 ? 0 : totalXp;
    var levelIndex = 0;
    for (var i = 1; i < _thresholds.length; i++) {
      if (safeXp < _thresholds[i]) break;
      levelIndex = i;
    }

    final start = _thresholds[levelIndex];
    final next = levelIndex + 1 < _thresholds.length
        ? _thresholds[levelIndex + 1]
        : _thresholds.last + 1000;

    return LearnerLevel(
      level: levelIndex + 1,
      xpIntoLevel: safeXp - start,
      xpForNextLevel: next - start,
      totalXp: safeXp,
    );
  }
}


enum LexicalRelationType { synonym, antonym, wordFamily, collocation }

class LexicalRelation {
  const LexicalRelation({required this.term, required this.type});
  final String term;
  final LexicalRelationType type;
}

/// Builds a stable, de-duplicated relationship map for a vocabulary entry.
/// The result is a learning aid, not a claim that related terms are
/// interchangeable in every context.
class WordRelationshipEngine {
  const WordRelationshipEngine._();

  static List<LexicalRelation> build({
    Iterable<String> synonyms = const [],
    Iterable<String> antonyms = const [],
    Iterable<String> wordFamily = const [],
    Iterable<String> collocations = const [],
    int limit = 24,
  }) {
    if (limit <= 0) return const [];
    final result = <LexicalRelation>[];
    final seen = <String>{};

    void add(Iterable<String> terms, LexicalRelationType type) {
      for (final raw in terms) {
        final term = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
        if (term.isEmpty) continue;
        final key = term.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
        if (seen.add(key)) {
          result.add(LexicalRelation(term: term, type: type));
          if (result.length >= limit) return;
        }
      }
    }

    add(synonyms, LexicalRelationType.synonym);
    if (result.length < limit) add(antonyms, LexicalRelationType.antonym);
    if (result.length < limit) add(wordFamily, LexicalRelationType.wordFamily);
    if (result.length < limit) add(collocations, LexicalRelationType.collocation);
    return List.unmodifiable(result.take(limit));
  }
}



class CollocationExercise {
  const CollocationExercise({
    required this.wordId,
    required this.headword,
    required this.answer,
    required this.choices,
  });

  final String wordId;
  final String headword;
  final String answer;
  final List<String> choices;
}

/// Builds deterministic collocation-retrieval questions from curated phrases.
/// Distractors come from other supplied entries; no phrases are fabricated.
class CollocationExercisePlanner {
  const CollocationExercisePlanner._();

  static List<CollocationExercise> build({
    required Iterable<StudyWord> words,
    int limit = 20,
    int distractorCount = 3,
  }) {
    if (limit <= 0 || distractorCount < 1) return const [];
    final wordList = words.toList(growable: false);
    final entries = <({String wordId, String headword, String phrase})>[];
    final seenPhrases = <String>{};

    for (final word in wordList) {
      final localSeen = <String>{};
      for (final raw in word.collocations) {
        final phrase = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
        final key = phrase.toLowerCase();
        if (phrase.isEmpty || !localSeen.add(key) || !seenPhrases.add(key)) continue;
        entries.add((wordId: word.id, headword: word.word, phrase: phrase));
      }
    }
    if (entries.length <= 1) return const [];

    final exercises = <CollocationExercise>[];
    for (var index = 0; index < entries.length && exercises.length < limit; index++) {
      final target = entries[index];
      final distractors = <String>[];
      for (var offset = 1;
          offset < entries.length && distractors.length < distractorCount;
          offset++) {
        final candidate = entries[(index + offset) % entries.length];
        if (candidate.wordId == target.wordId ||
            candidate.phrase.toLowerCase() == target.phrase.toLowerCase() ||
            distractors.any((item) => item.toLowerCase() == candidate.phrase.toLowerCase())) {
          continue;
        }
        distractors.add(candidate.phrase);
      }
      if (distractors.isEmpty) continue;
      final choices = <String>[target.phrase, ...distractors];
      // Rotate the correct answer position so it is not always the first option.
      final answerIndex = index % choices.length;
      final ordered = <String>[
        ...choices.skip(answerIndex),
        ...choices.take(answerIndex),
      ];
      exercises.add(CollocationExercise(
        wordId: target.wordId,
        headword: target.headword,
        answer: target.phrase,
        choices: List.unmodifiable(ordered),
      ));
    }
    return List.unmodifiable(exercises.take(limit));
  }
}


class WordFamilyExercise {
  const WordFamilyExercise({
    required this.wordId,
    required this.headword,
    required this.answer,
    required this.choices,
  });

  final String wordId;
  final String headword;
  final String answer;
  final List<String> choices;
}

/// Builds word-formation retrieval questions only from curated word-family data.
class WordFamilyExercisePlanner {
  const WordFamilyExercisePlanner._();

  static List<WordFamilyExercise> build({
    required Iterable<StudyWord> words,
    int limit = 20,
    int distractorCount = 3,
  }) {
    if (limit <= 0 || distractorCount < 1) return const [];
    final wordList = words.toList(growable: false);
    final entries = <({String wordId, String headword, String term})>[];
    final seenTerms = <String>{};

    for (final word in wordList) {
      for (final raw in word.wordFamily) {
        final term = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
        final key = term.toLowerCase();
        if (term.isEmpty || key == word.word.trim().toLowerCase() ||
            !seenTerms.add(key)) {
          continue;
        }
        entries.add((wordId: word.id, headword: word.word, term: term));
      }
    }
    if (entries.length <= 1) return const [];

    final exercises = <WordFamilyExercise>[];
    for (var index = 0; index < entries.length && exercises.length < limit; index++) {
      final target = entries[index];
      final distractors = <String>[];
      for (var offset = 1;
          offset < entries.length && distractors.length < distractorCount;
          offset++) {
        final candidate = entries[(index + offset) % entries.length];
        if (candidate.wordId == target.wordId ||
            candidate.term.toLowerCase() == target.term.toLowerCase() ||
            distractors.any((item) => item.toLowerCase() == candidate.term.toLowerCase())) {
          continue;
        }
        distractors.add(candidate.term);
      }
      if (distractors.isEmpty) continue;
      final choices = <String>[target.term, ...distractors];
      final answerIndex = index % choices.length;
      final ordered = <String>[
        ...choices.skip(answerIndex),
        ...choices.take(answerIndex),
      ];
      exercises.add(WordFamilyExercise(
        wordId: target.wordId,
        headword: target.headword,
        answer: target.term,
        choices: List.unmodifiable(ordered),
      ));
    }
    return List.unmodifiable(exercises.take(limit));
  }
}

class ContextualVocabularyExercise {
  const ContextualVocabularyExercise({
    required this.wordId,
    required this.prompt,
    required this.answer,
    required this.translation,
    required this.choices,
    this.senseId,
  });

  final String wordId;
  final String? senseId;
  /// Sentence with the target headword replaced by a blank.
  final String prompt;
  final String answer;
  final String translation;
  final List<String> choices;
}

/// Creates sentence-based retrieval practice from curated examples.
/// Distractors are drawn only from the supplied vocabulary and matched by
/// part of speech; no invented translations or AI-generated claims are used.
class ContextualVocabularyExercisePlanner {
  const ContextualVocabularyExercisePlanner._();

  static List<ContextualVocabularyExercise> build({
    required Iterable<StudyWord> words,
    int limit = 20,
    int distractorCount = 3,
  }) {
    if (limit <= 0) return const [];
    final wordList = words.toList(growable: false);
    final exercises = <ContextualVocabularyExercise>[];

    for (var index = 0; index < wordList.length; index++) {
      final word = wordList[index];
      void addExercise({
        required String example,
        required String translation,
        required String partOfSpeech,
        String? senseId,
      }) {
        if (example.trim().isEmpty || translation.trim().isEmpty) return;
        final pattern = RegExp(
          '\\b${RegExp.escape(word.word)}\\b',
          caseSensitive: false,
        );
        if (!pattern.hasMatch(example)) return;
        final prompt = example.replaceFirst(pattern, '_____');
        final distractors = <String>[];
        final seen = <String>{word.word.toLowerCase()};
        for (var offset = 0;
            offset < wordList.length && distractors.length < distractorCount;
            offset++) {
          final candidate = wordList[(index + offset) % wordList.length];
          if (candidate.id == word.id) continue;
          final matchesPartOfSpeech = candidate.partOfSpeech == partOfSpeech ||
              candidate.senses.any((sense) => sense.partOfSpeech == partOfSpeech);
          final key = candidate.word.trim().toLowerCase();
          if (!matchesPartOfSpeech || key.isEmpty || !seen.add(key)) continue;
          distractors.add(candidate.word);
        }
        final choices = List<String>.unmodifiable([word.word, ...distractors]);
        exercises.add(ContextualVocabularyExercise(
          wordId: word.id,
          senseId: senseId,
          prompt: prompt,
          answer: word.word,
          translation: translation,
          choices: choices,
        ));
      }

      if (word.senses.isEmpty) {
        addExercise(
          example: word.example,
          translation: word.translation,
          partOfSpeech: word.partOfSpeech,
        );
      } else {
        for (final sense in word.senses) {
          addExercise(
            example: sense.example,
            translation: sense.translation,
            partOfSpeech: sense.partOfSpeech,
            senseId: sense.id,
          );
        }
      }
      if (exercises.length >= limit) break;
    }

    return List.unmodifiable(exercises.take(limit));
  }
}
), '').toLowerCase();
}
class XpPolicy {
  const XpPolicy._();

  static int pointsFor(LearningActivityType activity) => switch (activity) {
        LearningActivityType.vocabularyLesson => 20,
        LearningActivityType.vocabularyReview => 15,
        LearningActivityType.grammarLesson => 25,
        LearningActivityType.grammarMixedPractice => 0,
        LearningActivityType.listeningLesson => 20,
        LearningActivityType.speakingPractice => 20,
        LearningActivityType.readingLesson => 20,
        LearningActivityType.collocationPractice => 15,
        LearningActivityType.wordFamilyPractice => 15,
        LearningActivityType.vocabularyMatchingPractice => 10,
      };
}

class WordReviewState {
  const WordReviewState({
    required this.wordId,
    this.repetitions = 0,
    this.intervalDays = 0,
    this.stabilityDays = 0,
    this.easeFactor = 2.5,
    this.dueAt,
    this.lastReviewedAt,
    this.correctCount = 0,
    this.againCount = 0,
  });

  final String wordId;
  final int repetitions;
  final int intervalDays;
  /// Last scheduled interval in days; zero means a legacy state without it.
  final double stabilityDays;
  final double easeFactor;
  final DateTime? dueAt;
  final DateTime? lastReviewedAt;
  final int correctCount;
  final int againCount;

  bool isDueAt(DateTime date) => dueAt == null || !dueAt!.isAfter(date);

  WordReviewState review(ReviewRating rating, DateTime now) {
    final safeEase = easeFactor.isFinite
        ? easeFactor.clamp(1.3, 3.2).toDouble()
        : 2.5;
    final nextEase = switch (rating) {
      ReviewRating.again => math.max(1.3, safeEase - 0.2).toDouble(),
      ReviewRating.hard => math.max(1.3, safeEase - 0.15).toDouble(),
      ReviewRating.good => safeEase,
      ReviewRating.easy => math.min(3.2, safeEase + 0.15).toDouble(),
    };

    final nextRepetitions =
        rating == ReviewRating.again ? 0 : repetitions + 1;
    final previousStability = stabilityDays.isFinite && stabilityDays > 0
        ? stabilityDays
        : math.max(1, intervalDays).toDouble();
    final attempts = correctCount + againCount;
    final lapseRate = attempts <= 0 ? 0.0 : againCount / attempts;
    // A history of lapses shortens future intervals conservatively.
    final retentionFactor = (1 - (lapseRate.clamp(0.0, 1.0) * 0.25))
        .clamp(0.75, 1.0)
        .toDouble();

    final double nextStability = switch (rating) {
      ReviewRating.again => 0.5,
      ReviewRating.hard => repetitions == 0
          ? 1
          : (previousStability * 1.2 * retentionFactor)
              .clamp(1.0, 3650.0)
              .toDouble(),
      ReviewRating.good => repetitions == 0
          ? 1
          : (previousStability * nextEase * retentionFactor)
              .clamp(1.0, 3650.0)
              .toDouble(),
      ReviewRating.easy => repetitions == 0
          ? 2
          : (previousStability * nextEase * 1.3 * retentionFactor)
              .clamp(2.0, 3650.0)
              .toDouble(),
    };
    final nextInterval = rating == ReviewRating.again
        ? 0
        : nextStability.round().clamp(1, 3650).toInt();

    return WordReviewState(
      wordId: wordId,
      repetitions: nextRepetitions,
      intervalDays: nextInterval,
      stabilityDays: nextStability,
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
        'stabilityDays': stabilityDays,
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
      stabilityDays: (json['stabilityDays'] as num?)?.toDouble() ?? 0,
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



enum WordMasteryLevel {
  newWord,
  developing,
  familiar,
  mastered,
  needsPractice,
}

/// A conservative, explainable mastery estimate derived from saved self-ratings.
/// It is a progress indicator, not an objective test of language proficiency.
class WordMasteryAssessment {
  const WordMasteryAssessment({
    required this.level,
    required this.score,
    required this.totalRatings,
    required this.isReliable,
  });

  final WordMasteryLevel level;
  /// Percentage of positive self-ratings, from 0 to 100.
  final int score;
  final int totalRatings;
  /// At least three ratings are required before showing a confident label.
  final bool isReliable;

  factory WordMasteryAssessment.fromState(WordReviewState state) {
    final correct = state.correctCount < 0 ? 0 : state.correctCount;
    final again = state.againCount < 0 ? 0 : state.againCount;
    final total = correct + again;
    if (total == 0) {
      return const WordMasteryAssessment(
        level: WordMasteryLevel.newWord,
        score: 0,
        totalRatings: 0,
        isReliable: false,
      );
    }

    final score = ((correct / total) * 100).round().clamp(0, 100).toInt();
    final reliable = total >= 3;
    final lapseRate = again / total;
    final level = !reliable
        ? WordMasteryLevel.developing
        : lapseRate >= 0.4
            ? WordMasteryLevel.needsPractice
            : total >= 8 &&
                    correct >= 6 &&
                    lapseRate <= 0.1 &&
                    state.repetitions >= 5
                ? WordMasteryLevel.mastered
                : score >= 75
                    ? WordMasteryLevel.familiar
                    : WordMasteryLevel.developing;

    return WordMasteryAssessment(
      level: level,
      score: score,
      totalRatings: total,
      isReliable: reliable,
    );
  }
}

enum WordDifficultyLevel { newWord, easy, medium, hard }

/// Estimates practice difficulty from a learner's own review history.
/// It is a prioritization signal, not an objective measure of ability.
class WordDifficultyAssessment {
  const WordDifficultyAssessment({
    required this.level,
    required this.score,
    required this.totalRatings,
  });

  final WordDifficultyLevel level;
  final int score;
  final int totalRatings;

  factory WordDifficultyAssessment.fromState(WordReviewState state) {
    final total = state.correctCount + state.againCount;
    if (total == 0) {
      return const WordDifficultyAssessment(
        level: WordDifficultyLevel.newWord,
        score: 0,
        totalRatings: 0,
      );
    }

    final lapseRate = state.againCount / total;
    final easePenalty =
        ((2.5 - state.easeFactor).clamp(0.0, 1.2) / 1.2);
    final score = ((lapseRate * 70) + (easePenalty * 30))
        .round()
        .clamp(0, 100)
        .toInt();
    final level = score >= 60
        ? WordDifficultyLevel.hard
        : score >= 30
            ? WordDifficultyLevel.medium
            : WordDifficultyLevel.easy;

    return WordDifficultyAssessment(
      level: level,
      score: score,
      totalRatings: total,
    );
  }
}

/// Deterministic planner for a manageable daily review queue.
///
/// Overdue cards come first. When cards are equally overdue, cards with more
/// lapses and lower ease are prioritized, followed by the oldest review.
/// The cap prevents a large backlog from overwhelming one study session.
class ReviewQueuePlanner {
  const ReviewQueuePlanner._();

  static List<WordReviewState> selectDue({
    required Iterable<WordReviewState> states,
    required DateTime now,
    int limit = 20,
  }) {
    if (limit <= 0) return const [];
    final due = states.where((state) => state.isDueAt(now)).toList()
      ..sort((a, b) {
        final aDue = a.dueAt;
        final bDue = b.dueAt;
        if (aDue == null && bDue != null) return -1;
        if (aDue != null && bDue == null) return 1;
        if (aDue != null && bDue != null) {
          final overdueOrder = aDue.compareTo(bDue);
          if (overdueOrder != 0) return overdueOrder;
        }
        final difficultyOrder =
            WordDifficultyAssessment.fromState(b).score.compareTo(
                  WordDifficultyAssessment.fromState(a).score,
                );
        if (difficultyOrder != 0) return difficultyOrder;
        final aLast = a.lastReviewedAt;
        final bLast = b.lastReviewedAt;
        if (aLast == null && bLast != null) return -1;
        if (aLast != null && bLast == null) return 1;
        if (aLast != null && bLast != null) {
          final oldestOrder = aLast.compareTo(bLast);
          if (oldestOrder != 0) return oldestOrder;
        }
        return a.wordId.compareTo(b.wordId);
      });
    return List.unmodifiable(due.take(limit));
  }
}



/// Orders vocabulary for an adaptive session using only recorded review data.
/// Priority is: repeated lapses, due reviews, unseen words, then other words.
/// Missing history is treated as unseen, never as poor performance.
class AdaptiveVocabularyQuizPlanner {
  const AdaptiveVocabularyQuizPlanner._();

  static List<StudyWord> selectWords({
    required Iterable<StudyWord> words,
    required Iterable<WordReviewState> states,
    required DateTime now,
    int limit = 10,
  }) {
    if (limit <= 0) return const [];
    final stateById = <String, WordReviewState>{
      for (final state in states) state.wordId: state,
    };
    final candidates = <({
      StudyWord word,
      int priority,
      int difficulty,
      DateTime? dueAt,
      int attempts,
    })>[];

    final seenIds = <String>{};
    for (final word in words) {
      if (!seenIds.add(word.id)) continue;
      final relatedIds = <String>{word.id, ...word.senses.map((sense) => sense.id)};
      final relatedStates = relatedIds
          .map((id) => stateById[id])
          .whereType<WordReviewState>()
          .toList(growable: false);
      final attempts = relatedStates.fold<int>(
        0,
        (sum, state) => sum + state.correctCount + state.againCount,
      );
      final repeatedLapses = relatedStates.any(
        (state) => state.correctCount + state.againCount >= 3 &&
            state.againCount >= 2,
      );
      final dueStates = relatedStates.where((state) => state.isDueAt(now));
      final dueAt = dueStates
          .map((state) => state.dueAt)
          .whereType<DateTime>()
          .fold<DateTime?>(null, (earliest, date) =>
              earliest == null || date.isBefore(earliest) ? date : earliest);
      final difficulty = relatedStates.isEmpty
          ? 0
          : relatedStates
              .map((state) => WordDifficultyAssessment.fromState(state).score)
              .fold<int>(0, (highest, score) => score > highest ? score : highest);
      final priority = repeatedLapses
          ? 0
          : dueAt != null || relatedStates.any((state) => state.dueAt == null)
              ? 1
              : attempts == 0
                  ? 2
                  : 3;
      candidates.add((
        word: word,
        priority: priority,
        difficulty: difficulty,
        dueAt: dueAt,
        attempts: attempts,
      ));
    }

    candidates.sort((a, b) {
      final priorityOrder = a.priority.compareTo(b.priority);
      if (priorityOrder != 0) return priorityOrder;
      final difficultyOrder = b.difficulty.compareTo(a.difficulty);
      if (difficultyOrder != 0) return difficultyOrder;
      if (a.dueAt != null && b.dueAt != null) {
        final dueOrder = a.dueAt!.compareTo(b.dueAt!);
        if (dueOrder != 0) return dueOrder;
      } else if (a.dueAt == null && b.dueAt != null) {
        return 1;
      } else if (a.dueAt != null && b.dueAt == null) {
        return -1;
      }
      final attemptsOrder = a.attempts.compareTo(b.attempts);
      if (attemptsOrder != 0) return attemptsOrder;
      return a.word.id.compareTo(b.word.id);
    });

    return List.unmodifiable(candidates.take(limit).map((item) => item.word));
  }
}

/// Selects repeatedly difficult words for a focused practice session.
class WordPracticePlanner {
  const WordPracticePlanner._();

  static List<WordReviewState> select({
    required Iterable<WordReviewState> states,
    int limit = 5,
  }) {
    if (limit <= 0) return const [];
    final candidates = states.where((state) {
      final attempts = state.correctCount + state.againCount;
      return attempts >= 3 && state.againCount >= 2;
    }).toList()
      ..sort((a, b) {
        final scoreOrder = WordDifficultyAssessment.fromState(b)
            .score
            .compareTo(WordDifficultyAssessment.fromState(a).score);
        if (scoreOrder != 0) return scoreOrder;
        return a.wordId.compareTo(b.wordId);
      });
    return List.unmodifiable(candidates.take(limit));
  }
}



/// Summarizes the last seven calendar days without extrapolating missing data.
class WeeklyLearningReport {
  const WeeklyLearningReport({
    required this.activeDays,
    required this.totalStudySeconds,
    required this.totalWordsReviewed,
  });

  final int activeDays;
  final int totalStudySeconds;
  final int totalWordsReviewed;

  int get averageSecondsPerActiveDay =>
      activeDays == 0 ? 0 : totalStudySeconds ~/ activeDays;

  static WeeklyLearningReport fromDailyTotals({
    required Iterable<int> studySeconds,
    required Iterable<int> wordsReviewed,
  }) {
    final seconds = studySeconds.map((value) => value < 0 ? 0 : value).toList();
    final words = wordsReviewed.map((value) => value < 0 ? 0 : value).toList();
    final days = seconds.length > words.length ? seconds.length : words.length;
    var activeDays = 0;
    var totalSeconds = 0;
    var totalWords = 0;
    for (var index = 0; index < days; index++) {
      final daySeconds = index < seconds.length ? seconds[index] : 0;
      final dayWords = index < words.length ? words[index] : 0;
      if (daySeconds > 0 || dayWords > 0) activeDays++;
      totalSeconds += daySeconds;
      totalWords += dayWords;
    }
    return WeeklyLearningReport(
      activeDays: activeDays,
      totalStudySeconds: totalSeconds,
      totalWordsReviewed: totalWords,
    );
  }
}

/// Returns the most recently reviewed words for a compact learning-history view.
/// Words without a review timestamp are excluded; ties use a stable word ID.
class WordLearningHistoryPlanner {
  const WordLearningHistoryPlanner._();

  static List<WordReviewState> latest({
    required Iterable<WordReviewState> states,
    int limit = 10,
  }) {
    if (limit <= 0) return const [];
    final reviewed = states
        .where((state) => state.lastReviewedAt != null)
        .toList()
      ..sort((a, b) {
        final timeOrder = b.lastReviewedAt!.compareTo(a.lastReviewedAt!);
        if (timeOrder != 0) return timeOrder;
        return a.wordId.compareTo(b.wordId);
      });
    return List.unmodifiable(reviewed.take(limit));
  }
}

/// A transparent daily workload suggestion. It is a heuristic, not a
/// prediction of learning ability; learners can still choose any activity.
class DailyStudyPlan {
  const DailyStudyPlan({
    required this.remainingMinutes,
    required this.reviewWords,
    required this.newWords,
  });

  final int remainingMinutes;
  final int reviewWords;
  final int newWords;

  static DailyStudyPlan build({
    required int dailyGoalMinutes,
    required int studiedSeconds,
    required int dueReviewCount,
    required int unseenWordCount,
    double? recallRate,
    int maxReviewWords = 20,
  }) {
    final goal = dailyGoalMinutes < 0 ? 0 : dailyGoalMinutes;
    final studiedMinutes = (studiedSeconds < 0 ? 0 : studiedSeconds) ~/ 60;
    final remaining = (goal - studiedMinutes).clamp(0, goal).toInt();
    final reviewLimit = maxReviewWords < 0 ? 0 : maxReviewWords;
    final reviews = dueReviewCount.clamp(0, reviewLimit).toInt();

    if (remaining == 0 || unseenWordCount <= 0) {
      return DailyStudyPlan(
        remainingMinutes: remaining,
        reviewWords: reviews,
        newWords: 0,
      );
    }

    // Keep first-time learning modest while a large review backlog exists.
    var suggestedNewWords = remaining >= 10 ? 5 : (remaining >= 5 ? 3 : 1);
    if (dueReviewCount >= 10) {
      suggestedNewWords = (suggestedNewWords / 2).ceil();
    }
    // When recent self-ratings show low recall, reduce new material rather
    // than increasing workload. Missing data leaves the default plan intact.
    if (recallRate != null &&
        recallRate.isFinite &&
        recallRate >= 0 &&
        recallRate <= 1 &&
        recallRate < 0.5) {
      suggestedNewWords = (suggestedNewWords / 2).ceil();
    }
    suggestedNewWords = suggestedNewWords.clamp(0, unseenWordCount).toInt();

    return DailyStudyPlan(
      remainingMinutes: remaining,
      reviewWords: reviews,
      newWords: suggestedNewWords,
    );
  }
}


/// Aggregate, self-reported recall signals from saved word ratings.
/// A word is flagged for extra practice only after enough observations,
/// avoiding strong conclusions from a single difficult answer.
class WordRecallAnalytics {
  const WordRecallAnalytics({
    required this.wordsTracked,
    required this.totalRatings,
    required this.correctRatings,
    required this.againRatings,
    required this.wordsNeedingPractice,
  });

  final int wordsTracked;
  final int totalRatings;
  final int correctRatings;
  final int againRatings;
  final int wordsNeedingPractice;

  double? get recallRate =>
      totalRatings == 0 ? null : correctRatings / totalRatings;

  static WordRecallAnalytics fromStates(
    Iterable<WordReviewState> states,
  ) {
    var wordsTracked = 0;
    var totalRatings = 0;
    var correctRatings = 0;
    var againRatings = 0;
    var wordsNeedingPractice = 0;

    for (final state in states) {
      final attempts = state.correctCount + state.againCount;
      if (attempts == 0) continue;
      wordsTracked++;
      totalRatings += attempts;
      correctRatings += state.correctCount;
      againRatings += state.againCount;
      if (attempts >= 3 && state.againCount >= 2) {
        wordsNeedingPractice++;
      }
    }

    return WordRecallAnalytics(
      wordsTracked: wordsTracked,
      totalRatings: totalRatings,
      correctRatings: correctRatings,
      againRatings: againRatings,
      wordsNeedingPractice: wordsNeedingPractice,
    );
  }
}

class GrammarTopicPerformance {
  const GrammarTopicPerformance({
    required this.topicId,
    required this.attempts,
    required this.correct,
  });

  final String topicId;
  final int attempts;
  final int correct;

  double? get accuracy => attempts <= 0
      ? null
      : correct.clamp(0, attempts) / attempts;
}

class GrammarTopicMastery {
  const GrammarTopicMastery({
    required this.topicId,
    required this.lifetimeAttempts,
    required this.lifetimeCorrect,
    required this.recentAttempts,
    required this.recentCorrect,
    required this.lastPracticedAt,
  });

  final String topicId;
  final int lifetimeAttempts;
  final int lifetimeCorrect;
  final int recentAttempts;
  final int recentCorrect;
  final DateTime? lastPracticedAt;

  double get lifetimeAccuracy =>
      lifetimeAttempts <= 0 ? 0 : lifetimeCorrect / lifetimeAttempts;

  double? get recentAccuracy =>
      recentAttempts <= 0 ? null : recentCorrect / recentAttempts;

  /// Recent evidence is weighted more heavily only after three observations.
  double get effectiveAccuracy {
    final recent = recentAccuracy;
    if (recent == null || recentAttempts < 3) return lifetimeAccuracy;
    return (recent * 0.65) + (lifetimeAccuracy * 0.35);
  }

  int get priority => ((1 - effectiveAccuracy) * 100).round();

  GrammarMasteryStage get stage {
    if (lifetimeAttempts < 3) return GrammarMasteryStage.developing;
    final recent = recentAccuracy;
    if (lifetimeAttempts >= 10 &&
        effectiveAccuracy >= 0.9 &&
        recentAttempts >= 3 &&
        recent != null &&
        recent >= 0.85) {
      return GrammarMasteryStage.mastered;
    }
    if (lifetimeAttempts >= 5 && effectiveAccuracy >= 0.75) {
      return GrammarMasteryStage.secure;
    }
    return GrammarMasteryStage.developing;
  }
}

enum GrammarMasteryStage {
  newlyLearned,
  developing,
  secure,
  mastered,
}

extension GrammarMasteryStageLabels on GrammarMasteryStage {
  String get label => switch (this) {
        GrammarMasteryStage.newlyLearned => 'Yeni öğrenildi',
        GrammarMasteryStage.developing => 'Gelişiyor',
        GrammarMasteryStage.secure => 'İyi öğrenildi',
        GrammarMasteryStage.mastered => 'Ustalaşıldı',
      };

  String get nextAction => switch (this) {
        GrammarMasteryStage.newlyLearned =>
          'Temel açıklamayı öğren ve ilk kısa alıştırmayı tamamla.',
        GrammarMasteryStage.developing =>
          'Kısa konu tekrarı yap ve farklı soru tipleri çöz.',
        GrammarMasteryStage.secure =>
          'Bilgiyi korumak için aralıklı tekrar yap.',
        GrammarMasteryStage.mastered =>
          'Şimdilik yeni konuya geç; ileride karma testle kontrol et.',
      };
}

class GrammarMasteryRouteItem {
  const GrammarMasteryRouteItem({
    required this.topicId,
    required this.stage,
    required this.accuracy,
    required this.attempts,
    required this.action,
  });

  final String topicId;
  final GrammarMasteryStage stage;
  final double accuracy;
  final int attempts;
  final String action;
}

/// Keeps adaptive grammar recommendations inside the learner's selected CEFR level.
/// Grammar topic IDs use the stable `en-tr-<level>-...` content convention.
class GrammarTopicLevelFilter {
  const GrammarTopicLevelFilter._();

  static List<GrammarTopicPerformance> filter({
    required Iterable<GrammarTopicPerformance> topics,
    required String level,
  }) {
    const supportedLevels = {'a1', 'a2', 'b1', 'b2', 'c1', 'c2'};
    final normalizedLevel = level.trim().toLowerCase();
    if (!supportedLevels.contains(normalizedLevel)) return const [];
    final prefix = 'en-tr-$normalizedLevel-';
    final seen = <String>{};
    return List.unmodifiable(topics.where((topic) {
      final id = topic.topicId.trim().toLowerCase();
      return id.startsWith(prefix) && seen.add(id);
    }));
  }
}

/// Creates a deterministic topic route from recorded evidence only.
class GrammarMasteryRoutePlanner {
  const GrammarMasteryRoutePlanner._();

  static List<GrammarMasteryRouteItem> build({
    required Iterable<GrammarTopicPerformance> topics,
    required Iterable<GrammarTopicMastery> masteries,
    int limit = 8,
  }) {
    if (limit <= 0) return const [];
    final masteryById = {
      for (final item in masteries) item.topicId: item,
    };
    final result = <GrammarMasteryRouteItem>[];
    final seen = <String>{};
    for (final topic in topics) {
      final id = topic.topicId.trim();
      if (id.isEmpty || !seen.add(id)) continue;
      final mastery = masteryById[id];
      final attempts = mastery?.lifetimeAttempts ?? topic.attempts;
      final accuracy = mastery?.effectiveAccuracy ?? topic.accuracy ?? 0;
      final stage = mastery?.stage ??
          (attempts <= 0
              ? GrammarMasteryStage.newlyLearned
              : GrammarMasteryStage.developing);
      result.add(GrammarMasteryRouteItem(
        topicId: id,
        stage: stage,
        accuracy: accuracy.clamp(0.0, 1.0).toDouble(),
        attempts: attempts < 0 ? 0 : attempts,
        action: stage.nextAction,
      ));
    }
    result.sort((a, b) {
      final stageOrder = a.stage.index.compareTo(b.stage.index);
      if (stageOrder != 0) return stageOrder;
      final accuracyOrder = a.accuracy.compareTo(b.accuracy);
      if (accuracyOrder != 0) return accuracyOrder;
      final attemptOrder = a.attempts.compareTo(b.attempts);
      if (attemptOrder != 0) return attemptOrder;
      return a.topicId.compareTo(b.topicId);
    });
    return List.unmodifiable(result.take(limit));
  }
}

/// Builds transparent topic mastery signals from dated daily aggregates.
class GrammarTopicMasteryPlanner {
  const GrammarTopicMasteryPlanner._();

  static List<GrammarTopicMastery> build({
    required Map<String, Map<String, GrammarTopicPerformance>> dailyTopicStats,
    required DateTime now,
    int recentWindowDays = 14,
    int minimumLifetimeAttempts = 1,
    int limit = 100,
  }) {
    if (limit <= 0) return const [];
    final window = recentWindowDays.clamp(1, 365).toInt();
    final minimum = minimumLifetimeAttempts < 1 ? 1 : minimumLifetimeAttempts;
    final today = DateTime(now.year, now.month, now.day);
    final cutoff = today.subtract(Duration(days: window - 1));
    final totals = <String, _GrammarTopicMasteryTotals>{};

    for (final dayEntry in dailyTopicStats.entries) {
      final parsed = DateTime.tryParse(dayEntry.key);
      if (parsed == null) continue;
      final day = DateTime(parsed.year, parsed.month, parsed.day);
      if (day.isAfter(today)) continue;
      for (final topicEntry in dayEntry.value.entries) {
        final id = topicEntry.key.trim();
        final value = topicEntry.value;
        if (id.isEmpty ||
            value.attempts <= 0 ||
            value.correct < 0 ||
            value.correct > value.attempts) {
          continue;
        }
        final total = totals.putIfAbsent(id, () => _GrammarTopicMasteryTotals());
        total.lifetimeAttempts += value.attempts;
        total.lifetimeCorrect += value.correct;
        if (!day.isBefore(cutoff) && !day.isAfter(today)) {
          total.recentAttempts += value.attempts;
          total.recentCorrect += value.correct;
        }
        if (total.lastPracticedAt == null ||
            day.isAfter(total.lastPracticedAt!)) {
          total.lastPracticedAt = day;
        }
      }
    }

    final result = <GrammarTopicMastery>[];
    for (final entry in totals.entries) {
      final value = entry.value;
      if (value.lifetimeAttempts < minimum) continue;
      result.add(GrammarTopicMastery(
        topicId: entry.key,
        lifetimeAttempts: value.lifetimeAttempts,
        lifetimeCorrect: value.lifetimeCorrect,
        recentAttempts: value.recentAttempts,
        recentCorrect: value.recentCorrect,
        lastPracticedAt: value.lastPracticedAt,
      ));
    }
    result.sort((a, b) {
      final priorityOrder = b.priority.compareTo(a.priority);
      if (priorityOrder != 0) return priorityOrder;
      final sampleOrder = b.lifetimeAttempts.compareTo(a.lifetimeAttempts);
      if (sampleOrder != 0) return sampleOrder;
      return a.topicId.compareTo(b.topicId);
    });
    return List.unmodifiable(result.take(limit));
  }
}

class _GrammarTopicMasteryTotals {
  int lifetimeAttempts = 0;
  int lifetimeCorrect = 0;
  int recentAttempts = 0;
  int recentCorrect = 0;
  DateTime? lastPracticedAt;
}

class GrammarPracticeRecommendation {
  const GrammarPracticeRecommendation({
    required this.topicId,
    required this.accuracy,
    required this.attempts,
    required this.priority,
  });

  final String topicId;
  final double accuracy;
  final int attempts;
  final int priority;
}

class GrammarTopicSchedule {
  const GrammarTopicSchedule({
    required this.topicId,
    required this.accuracy,
    required this.attempts,
    required this.nextReviewAt,
    required this.intervalDays,
    required this.isDue,
    this.recentAccuracy,
  });

  final String topicId;
  final double accuracy;
  final int attempts;
  final DateTime nextReviewAt;
  final int intervalDays;
  final bool isDue;
  final double? recentAccuracy;
}

/// A transparent heuristic schedule. It uses the last recorded practice date
/// and measured accuracy; it is not a calibrated memory model.
class GrammarTopicSchedulePlanner {
  const GrammarTopicSchedulePlanner._();

  static List<GrammarTopicSchedule> build({
    required Iterable<GrammarTopicPerformance> topics,
    required Map<String, DateTime> lastPracticedAt,
    required DateTime now,
    Map<String, GrammarTopicMastery> masteryByTopic = const {},
    int minimumAttempts = 5,
    int limit = 5,
  }) {
    if (limit <= 0) return const [];
    final minimum = minimumAttempts < 1 ? 1 : minimumAttempts;
    final schedules = <GrammarTopicSchedule>[];
    for (final topic in topics) {
      final id = topic.topicId.trim();
      if (id.isEmpty ||
          topic.attempts < minimum ||
          topic.attempts <= 0 ||
          topic.correct < 0 ||
          topic.correct > topic.attempts) {
        continue;
      }
      final lifetimeAccuracy = topic.accuracy;
      if (lifetimeAccuracy == null) continue;
      final mastery = masteryByTopic[id];
      final accuracy = mastery?.effectiveAccuracy ?? lifetimeAccuracy;
      final intervalDays = accuracy < 0.5
          ? 1
          : accuracy < 0.7
              ? 3
              : accuracy < 0.85
                  ? 7
                  : 14;
      final last = lastPracticedAt[id];
      final dueAt = last == null
          ? now
          : DateTime(last.year, last.month, last.day)
              .add(Duration(days: intervalDays));
      schedules.add(GrammarTopicSchedule(
        topicId: id,
        accuracy: accuracy,
        attempts: topic.attempts,
        nextReviewAt: dueAt,
        intervalDays: intervalDays,
        isDue: !dueAt.isAfter(now),
        recentAccuracy: mastery?.recentAccuracy,
      ));
    }
    schedules.sort((a, b) {
      if (a.isDue != b.isDue) return a.isDue ? -1 : 1;
      final dueOrder = a.nextReviewAt.compareTo(b.nextReviewAt);
      if (dueOrder != 0) return dueOrder;
      final accuracyOrder = a.accuracy.compareTo(b.accuracy);
      if (accuracyOrder != 0) return accuracyOrder;
      return a.topicId.compareTo(b.topicId);
    });
    return List.unmodifiable(schedules.take(limit));
  }
}

/// Orders grammar topics by observed difficulty, ignoring topics with too
/// little evidence. This is a practice aid, not a grade or ability diagnosis.
class GrammarTopicPlanner {
  const GrammarTopicPlanner._();

  static List<GrammarPracticeRecommendation> prioritize({
    required Iterable<GrammarTopicPerformance> topics,
    int minimumAttempts = 5,
    int limit = 5,
  }) {
    if (limit <= 0) return const [];
    final minimum = minimumAttempts < 1 ? 1 : minimumAttempts;
    final candidates = <GrammarPracticeRecommendation>[];
    for (final topic in topics) {
      final id = topic.topicId.trim();
      if (id.isEmpty ||
          topic.attempts < minimum ||
          topic.attempts <= 0 ||
          topic.correct < 0 ||
          topic.correct > topic.attempts) {
        continue;
      }
      final accuracy = topic.accuracy;
      if (accuracy == null) continue;
      candidates.add(GrammarPracticeRecommendation(
        topicId: id,
        accuracy: accuracy,
        attempts: topic.attempts,
        priority: ((1 - accuracy) * 100).round(),
      ));
    }
    candidates.sort((a, b) {
      final priorityOrder = b.priority.compareTo(a.priority);
      if (priorityOrder != 0) return priorityOrder;
      final sampleOrder = b.attempts.compareTo(a.attempts);
      if (sampleOrder != 0) return sampleOrder;
      return a.topicId.compareTo(b.topicId);
    });
    return List.unmodifiable(candidates.take(limit));
  }
}


enum StudyRouteActivity { vocabularyReview, vocabularyNew, grammarPractice }

class StudyRouteStep {
  const StudyRouteStep({
    required this.activity,
    required this.title,
    required this.targetCount,
    required this.minutes,
    required this.reason,
  });

  final StudyRouteActivity activity;
  final String title;
  final int targetCount;
  final int minutes;
  final String reason;
}

class AdaptiveStudyRoute {
  const AdaptiveStudyRoute({
    required this.steps,
    required this.totalMinutes,
    required this.focus,
  });

  final List<StudyRouteStep> steps;
  final int totalMinutes;
  final String focus;
}

/// Builds a practical daily route from available work and recorded weaknesses.
/// It never invents listening/speaking scores when those domains lack data.
class AdaptiveStudyRoutePlanner {
  const AdaptiveStudyRoutePlanner._();

  static AdaptiveStudyRoute build({
    required int remainingMinutes,
    required int dueReviewCount,
    required int unseenWordCount,
    Iterable<GrammarPracticeRecommendation> grammarRecommendations = const [],
  }) {
    final budget = remainingMinutes.clamp(0, 180).toInt();
    if (budget == 0) {
      return const AdaptiveStudyRoute(
        steps: [],
        totalMinutes: 0,
        focus: 'Bugünkü çalışma hedefin tamamlandı.',
      );
    }

    final steps = <StudyRouteStep>[];
    var remaining = budget;
    final due = dueReviewCount.clamp(0, 10000);
    final unseen = unseenWordCount.clamp(0, 10000);
    final grammar = grammarRecommendations.toList(growable: false)
      ..sort((a, b) {
        final priorityOrder = b.priority.compareTo(a.priority);
        if (priorityOrder != 0) return priorityOrder;
        return a.topicId.compareTo(b.topicId);
      });

    if (due > 0 && remaining >= 2) {
      final minutes = remaining >= 8
          ? (remaining * 0.4).round().clamp(2, 12).toInt()
          : remaining;
      final count = due.clamp(1, minutes * 3).toInt();
      steps.add(StudyRouteStep(
        activity: StudyRouteActivity.vocabularyReview,
        title: 'Kelime tekrarı',
        targetCount: count,
        minutes: minutes,
        reason: 'Tekrar zamanı gelen $due kelime var.',
      ));
      remaining -= minutes;
    }

    if (grammar.isNotEmpty && remaining >= 3) {
      final recommendation = grammar.first;
      final minutes = remaining >= 8
            ? (remaining * 0.35).round().clamp(3, 10).toInt()
            : remaining;
      steps.add(StudyRouteStep(
        activity: StudyRouteActivity.grammarPractice,
        title: 'Gramer pratiği',
        targetCount: recommendation.attempts.clamp(1, 10).toInt(),
        minutes: minutes,
        reason: 'Öncelikli konu: ${recommendation.topicId} (%${(recommendation.accuracy * 100).round()} başarı).',
      ));
      remaining -= minutes;
    }

    if (unseen > 0 && remaining >= 2) {
      final minutes = remaining;
      final count = unseen.clamp(1, (minutes * 1.5).ceil()).toInt();
      steps.add(StudyRouteStep(
        activity: StudyRouteActivity.vocabularyNew,
        title: 'Yeni kelimeler',
        targetCount: count,
        minutes: minutes,
        reason: 'Yeni kelime öğrenmek için kalan süreni kullan.',
      ));
      remaining = 0;
    }

    if (steps.isEmpty && remaining > 0) {
      steps.add(StudyRouteStep(
        activity: StudyRouteActivity.vocabularyNew,
        title: 'Serbest kelime çalışması',
        targetCount: 0,
        minutes: remaining,
        reason: 'Hazır tekrar veya gramer görevi bulunamadı.',
      ));
    }

    final total = steps.fold<int>(0, (sum, step) => sum + step.minutes);
    final focus = grammar.isNotEmpty && due > 0
        ? 'Kelime tekrarını ve zayıf gramer konunu birlikte güçlendir.'
        : due > 0
            ? 'Öncelik: zamanında tekrar.'
            : grammar.isNotEmpty
                ? 'Öncelik: gelişime açık gramer konusu.'
                : 'Yeni kelimelerle kelime dağarcığını geliştir.';
    return AdaptiveStudyRoute(
      steps: List.unmodifiable(steps),
      totalMinutes: total,
      focus: focus,
    );
  }
}

enum LearningDomain { vocabulary, grammar, listening, speaking, reading }

class LearningDomainMetric {
  const LearningDomainMetric({
    required this.domain,
    required this.attempts,
    required this.correct,
  });

  final LearningDomain domain;
  final int attempts;
  final int correct;

  double? get accuracy =>
      attempts <= 0 ? null : correct.clamp(0, attempts) / attempts;
}

/// Compares only domains with enough recorded answers; missing data is not
/// treated as poor performance and never receives a fabricated score.
class LearningProfileReport {
  const LearningProfileReport({
    required this.metrics,
    required this.minimumAttempts,
  });

  final List<LearningDomainMetric> metrics;
  final int minimumAttempts;

  LearningDomainMetric? get recommendedFocus {
    final measured = metrics
        .where((metric) =>
            metric.attempts >= minimumAttempts && metric.accuracy != null)
        .toList()
      ..sort((a, b) {
        final accuracyOrder = a.accuracy!.compareTo(b.accuracy!);
        if (accuracyOrder != 0) return accuracyOrder;
        return a.domain.index.compareTo(b.domain.index);
      });
    return measured.isEmpty ? null : measured.first;
  }

  static LearningProfileReport build({
    required int vocabularyAttempts,
    required int vocabularyCorrect,
    required int grammarAttempts,
    required int grammarCorrect,
    int minimumAttempts = 5,
  }) {
    final safeMinimum = minimumAttempts < 1 ? 1 : minimumAttempts;
    return LearningProfileReport(
      minimumAttempts: safeMinimum,
      metrics: List.unmodifiable([
        LearningDomainMetric(
          domain: LearningDomain.vocabulary,
          attempts: vocabularyAttempts < 0 ? 0 : vocabularyAttempts,
          correct: vocabularyCorrect < 0 ? 0 : vocabularyCorrect,
        ),
        LearningDomainMetric(
          domain: LearningDomain.grammar,
          attempts: grammarAttempts < 0 ? 0 : grammarAttempts,
          correct: grammarCorrect < 0 ? 0 : grammarCorrect,
        ),
        const LearningDomainMetric(
          domain: LearningDomain.listening,
          attempts: 0,
          correct: 0,
        ),
        const LearningDomainMetric(
          domain: LearningDomain.speaking,
          attempts: 0,
          correct: 0,
        ),
        const LearningDomainMetric(
          domain: LearningDomain.reading,
          attempts: 0,
          correct: 0,
        ),
      ]),
    );
  }
}

class StudySessionResult {
  const StudySessionResult({
    required this.reviewedWords,
    required this.knownWords,
    required this.reviewAgainWords,
  });

  final int reviewedWords;
  final int knownWords;
  final int reviewAgainWords;

  /// A learning-quality metric, not an XP multiplier.
  double get selfReportedRecallRate =>
      reviewedWords == 0 ? 0 : knownWords / reviewedWords;
}

/// XP-based motivation level. This is a progress marker, not a CEFR level.
class LearnerLevel {
  const LearnerLevel({
    required this.level,
    required this.xpIntoLevel,
    required this.xpForNextLevel,
    required this.totalXp,
  });

  static const List<int> _thresholds = [
    0,
    100,
    250,
    500,
    900,
    1400,
    2100,
    3000,
  ];

  final int level;
  final int xpIntoLevel;
  final int xpForNextLevel;
  final int totalXp;

  double get progress => xpForNextLevel <= 0
      ? 1
      : (xpIntoLevel / xpForNextLevel).clamp(0, 1).toDouble();

  static LearnerLevel fromTotalXp(int totalXp) {
    final safeXp = totalXp < 0 ? 0 : totalXp;
    var levelIndex = 0;
    for (var i = 1; i < _thresholds.length; i++) {
      if (safeXp < _thresholds[i]) break;
      levelIndex = i;
    }

    final start = _thresholds[levelIndex];
    final next = levelIndex + 1 < _thresholds.length
        ? _thresholds[levelIndex + 1]
        : _thresholds.last + 1000;

    return LearnerLevel(
      level: levelIndex + 1,
      xpIntoLevel: safeXp - start,
      xpForNextLevel: next - start,
      totalXp: safeXp,
    );
  }
}


enum LexicalRelationType { synonym, antonym, wordFamily, collocation }

class LexicalRelation {
  const LexicalRelation({required this.term, required this.type});
  final String term;
  final LexicalRelationType type;
}

/// Builds a stable, de-duplicated relationship map for a vocabulary entry.
/// The result is a learning aid, not a claim that related terms are
/// interchangeable in every context.
class WordRelationshipEngine {
  const WordRelationshipEngine._();

  static List<LexicalRelation> build({
    Iterable<String> synonyms = const [],
    Iterable<String> antonyms = const [],
    Iterable<String> wordFamily = const [],
    Iterable<String> collocations = const [],
    int limit = 24,
  }) {
    if (limit <= 0) return const [];
    final result = <LexicalRelation>[];
    final seen = <String>{};

    void add(Iterable<String> terms, LexicalRelationType type) {
      for (final raw in terms) {
        final term = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
        if (term.isEmpty) continue;
        final key = term.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
        if (seen.add(key)) {
          result.add(LexicalRelation(term: term, type: type));
          if (result.length >= limit) return;
        }
      }
    }

    add(synonyms, LexicalRelationType.synonym);
    if (result.length < limit) add(antonyms, LexicalRelationType.antonym);
    if (result.length < limit) add(wordFamily, LexicalRelationType.wordFamily);
    if (result.length < limit) add(collocations, LexicalRelationType.collocation);
    return List.unmodifiable(result.take(limit));
  }
}



class CollocationExercise {
  const CollocationExercise({
    required this.wordId,
    required this.headword,
    required this.answer,
    required this.choices,
  });

  final String wordId;
  final String headword;
  final String answer;
  final List<String> choices;
}

/// Builds deterministic collocation-retrieval questions from curated phrases.
/// Distractors come from other supplied entries; no phrases are fabricated.
class CollocationExercisePlanner {
  const CollocationExercisePlanner._();

  static List<CollocationExercise> build({
    required Iterable<StudyWord> words,
    int limit = 20,
    int distractorCount = 3,
  }) {
    if (limit <= 0 || distractorCount < 1) return const [];
    final wordList = words.toList(growable: false);
    final entries = <({String wordId, String headword, String phrase})>[];
    final seenPhrases = <String>{};

    for (final word in wordList) {
      final localSeen = <String>{};
      for (final raw in word.collocations) {
        final phrase = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
        final key = phrase.toLowerCase();
        if (phrase.isEmpty || !localSeen.add(key) || !seenPhrases.add(key)) continue;
        entries.add((wordId: word.id, headword: word.word, phrase: phrase));
      }
    }
    if (entries.length <= 1) return const [];

    final exercises = <CollocationExercise>[];
    for (var index = 0; index < entries.length && exercises.length < limit; index++) {
      final target = entries[index];
      final distractors = <String>[];
      for (var offset = 1;
          offset < entries.length && distractors.length < distractorCount;
          offset++) {
        final candidate = entries[(index + offset) % entries.length];
        if (candidate.wordId == target.wordId ||
            candidate.phrase.toLowerCase() == target.phrase.toLowerCase() ||
            distractors.any((item) => item.toLowerCase() == candidate.phrase.toLowerCase())) {
          continue;
        }
        distractors.add(candidate.phrase);
      }
      if (distractors.isEmpty) continue;
      final choices = <String>[target.phrase, ...distractors];
      // Rotate the correct answer position so it is not always the first option.
      final answerIndex = index % choices.length;
      final ordered = <String>[
        ...choices.skip(answerIndex),
        ...choices.take(answerIndex),
      ];
      exercises.add(CollocationExercise(
        wordId: target.wordId,
        headword: target.headword,
        answer: target.phrase,
        choices: List.unmodifiable(ordered),
      ));
    }
    return List.unmodifiable(exercises.take(limit));
  }
}


class WordFamilyExercise {
  const WordFamilyExercise({
    required this.wordId,
    required this.headword,
    required this.answer,
    required this.choices,
  });

  final String wordId;
  final String headword;
  final String answer;
  final List<String> choices;
}

/// Builds word-formation retrieval questions only from curated word-family data.
class WordFamilyExercisePlanner {
  const WordFamilyExercisePlanner._();

  static List<WordFamilyExercise> build({
    required Iterable<StudyWord> words,
    int limit = 20,
    int distractorCount = 3,
  }) {
    if (limit <= 0 || distractorCount < 1) return const [];
    final wordList = words.toList(growable: false);
    final entries = <({String wordId, String headword, String term})>[];
    final seenTerms = <String>{};

    for (final word in wordList) {
      for (final raw in word.wordFamily) {
        final term = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
        final key = term.toLowerCase();
        if (term.isEmpty || key == word.word.trim().toLowerCase() ||
            !seenTerms.add(key)) {
          continue;
        }
        entries.add((wordId: word.id, headword: word.word, term: term));
      }
    }
    if (entries.length <= 1) return const [];

    final exercises = <WordFamilyExercise>[];
    for (var index = 0; index < entries.length && exercises.length < limit; index++) {
      final target = entries[index];
      final distractors = <String>[];
      for (var offset = 1;
          offset < entries.length && distractors.length < distractorCount;
          offset++) {
        final candidate = entries[(index + offset) % entries.length];
        if (candidate.wordId == target.wordId ||
            candidate.term.toLowerCase() == target.term.toLowerCase() ||
            distractors.any((item) => item.toLowerCase() == candidate.term.toLowerCase())) {
          continue;
        }
        distractors.add(candidate.term);
      }
      if (distractors.isEmpty) continue;
      final choices = <String>[target.term, ...distractors];
      final answerIndex = index % choices.length;
      final ordered = <String>[
        ...choices.skip(answerIndex),
        ...choices.take(answerIndex),
      ];
      exercises.add(WordFamilyExercise(
        wordId: target.wordId,
        headword: target.headword,
        answer: target.term,
        choices: List.unmodifiable(ordered),
      ));
    }
    return List.unmodifiable(exercises.take(limit));
  }
}

class ContextualVocabularyExercise {
  const ContextualVocabularyExercise({
    required this.wordId,
    required this.prompt,
    required this.answer,
    required this.translation,
    required this.choices,
    this.senseId,
  });

  final String wordId;
  final String? senseId;
  /// Sentence with the target headword replaced by a blank.
  final String prompt;
  final String answer;
  final String translation;
  final List<String> choices;
}

/// Creates sentence-based retrieval practice from curated examples.
/// Distractors are drawn only from the supplied vocabulary and matched by
/// part of speech; no invented translations or AI-generated claims are used.
class ContextualVocabularyExercisePlanner {
  const ContextualVocabularyExercisePlanner._();

  static List<ContextualVocabularyExercise> build({
    required Iterable<StudyWord> words,
    int limit = 20,
    int distractorCount = 3,
  }) {
    if (limit <= 0) return const [];
    final wordList = words.toList(growable: false);
    final exercises = <ContextualVocabularyExercise>[];

    for (var index = 0; index < wordList.length; index++) {
      final word = wordList[index];
      void addExercise({
        required String example,
        required String translation,
        required String partOfSpeech,
        String? senseId,
      }) {
        if (example.trim().isEmpty || translation.trim().isEmpty) return;
        final pattern = RegExp(
          '\\b${RegExp.escape(word.word)}\\b',
          caseSensitive: false,
        );
        if (!pattern.hasMatch(example)) return;
        final prompt = example.replaceFirst(pattern, '_____');
        final distractors = <String>[];
        final seen = <String>{word.word.toLowerCase()};
        for (var offset = 0;
            offset < wordList.length && distractors.length < distractorCount;
            offset++) {
          final candidate = wordList[(index + offset) % wordList.length];
          if (candidate.id == word.id) continue;
          final matchesPartOfSpeech = candidate.partOfSpeech == partOfSpeech ||
              candidate.senses.any((sense) => sense.partOfSpeech == partOfSpeech);
          final key = candidate.word.trim().toLowerCase();
          if (!matchesPartOfSpeech || key.isEmpty || !seen.add(key)) continue;
          distractors.add(candidate.word);
        }
        final choices = List<String>.unmodifiable([word.word, ...distractors]);
        exercises.add(ContextualVocabularyExercise(
          wordId: word.id,
          senseId: senseId,
          prompt: prompt,
          answer: word.word,
          translation: translation,
          choices: choices,
        ));
      }

      if (word.senses.isEmpty) {
        addExercise(
          example: word.example,
          translation: word.translation,
          partOfSpeech: word.partOfSpeech,
        );
      } else {
        for (final sense in word.senses) {
          addExercise(
            example: sense.example,
            translation: sense.translation,
            partOfSpeech: sense.partOfSpeech,
            senseId: sense.id,
          );
        }
      }
      if (exercises.length >= limit) break;
    }

    return List.unmodifiable(exercises.take(limit));
  }
}
