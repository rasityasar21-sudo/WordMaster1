import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'learning_engine.dart';

class DailyLearningStats {
  const DailyLearningStats({
    this.vocabularyWordsReviewed = 0,
    this.vocabularyKnown = 0,
    this.grammarQuestionsAnswered = 0,
    this.grammarCorrectAnswers = 0,
    this.vocabularySessionsCompleted = 0,
    this.grammarLessonsCompleted = 0,
    this.readingQuestionsAnswered = 0,
    this.readingCorrectAnswers = 0,
    this.readingLessonsCompleted = 0,
    this.speakingPromptsCompleted = 0,
    this.speakingPracticesCompleted = 0,
    this.listeningQuestionsAnswered = 0,
    this.listeningCorrectAnswers = 0,
    this.listeningLessonsCompleted = 0,
    this.writingTasksCompleted = 0,
    this.writingWordsWritten = 0,
    this.writingSelfReviewItemsCompleted = 0,
    this.grammarTopicStats = const {},
    this.readingSkillStats = const {},
    this.listeningSkillStats = const {},
  });

  final int vocabularyWordsReviewed;
  final int vocabularyKnown;
  final int grammarQuestionsAnswered;
  final int grammarCorrectAnswers;
  final int vocabularySessionsCompleted;
  final int grammarLessonsCompleted;
  final int readingQuestionsAnswered;
  final int readingCorrectAnswers;
  final int readingLessonsCompleted;
  final int speakingPromptsCompleted;
  final int speakingPracticesCompleted;
  final int listeningQuestionsAnswered;
  final int listeningCorrectAnswers;
  final int listeningLessonsCompleted;
  final int writingTasksCompleted;
  final int writingWordsWritten;
  final int writingSelfReviewItemsCompleted;
  final Map<String, GrammarTopicPerformance> grammarTopicStats;
  final Map<String, GrammarTopicPerformance> readingSkillStats;
  final Map<String, GrammarTopicPerformance> listeningSkillStats;

  bool get hasActivity =>
      vocabularyWordsReviewed > 0 ||
      vocabularySessionsCompleted > 0 ||
      grammarQuestionsAnswered > 0 ||
      grammarLessonsCompleted > 0 ||
      readingQuestionsAnswered > 0 ||
      readingLessonsCompleted > 0 ||
      speakingPromptsCompleted > 0 ||
      speakingPracticesCompleted > 0 ||
      listeningQuestionsAnswered > 0 ||
      listeningLessonsCompleted > 0 ||
      writingTasksCompleted > 0 ||
      writingWordsWritten > 0 ||
      writingSelfReviewItemsCompleted > 0;

  double get grammarAccuracy => grammarQuestionsAnswered == 0
      ? 0
      : grammarCorrectAnswers / grammarQuestionsAnswered;

  double get readingAccuracy => readingQuestionsAnswered == 0
      ? 0
      : readingCorrectAnswers / readingQuestionsAnswered;

  double get listeningAccuracy => listeningQuestionsAnswered == 0
      ? 0
      : listeningCorrectAnswers / listeningQuestionsAnswered;

  Map<String, Object?> toJson() => {
        'vocabularyWordsReviewed': vocabularyWordsReviewed,
        'vocabularyKnown': vocabularyKnown,
        'grammarQuestionsAnswered': grammarQuestionsAnswered,
        'grammarCorrectAnswers': grammarCorrectAnswers,
        'vocabularySessionsCompleted': vocabularySessionsCompleted,
        'grammarLessonsCompleted': grammarLessonsCompleted,
        'readingQuestionsAnswered': readingQuestionsAnswered,
        'readingCorrectAnswers': readingCorrectAnswers,
        'readingLessonsCompleted': readingLessonsCompleted,
        'speakingPromptsCompleted': speakingPromptsCompleted,
        'speakingPracticesCompleted': speakingPracticesCompleted,
        'listeningQuestionsAnswered': listeningQuestionsAnswered,
        'listeningCorrectAnswers': listeningCorrectAnswers,
        'listeningLessonsCompleted': listeningLessonsCompleted,
        'writingTasksCompleted': writingTasksCompleted,
        'writingWordsWritten': writingWordsWritten,
        'writingSelfReviewItemsCompleted': writingSelfReviewItemsCompleted,
        'grammarTopicStats': grammarTopicStats.map((key, value) =>
            MapEntry(key, {'attempts': value.attempts, 'correct': value.correct})),
        'readingSkillStats': readingSkillStats.map((key, value) =>
            MapEntry(key, {'attempts': value.attempts, 'correct': value.correct})),
        'listeningSkillStats': listeningSkillStats.map((key, value) =>
            MapEntry(key, {'attempts': value.attempts, 'correct': value.correct})),
      };

  factory DailyLearningStats.fromJson(Map<String, dynamic> json) =>
      DailyLearningStats(
        vocabularyWordsReviewed: json['vocabularyWordsReviewed'] as int? ?? 0,
        vocabularyKnown: json['vocabularyKnown'] as int? ?? 0,
        grammarQuestionsAnswered: json['grammarQuestionsAnswered'] as int? ?? 0,
        grammarCorrectAnswers: json['grammarCorrectAnswers'] as int? ?? 0,
        vocabularySessionsCompleted: json['vocabularySessionsCompleted'] as int? ?? 0,
        grammarLessonsCompleted: json['grammarLessonsCompleted'] as int? ?? 0,
        readingQuestionsAnswered: json['readingQuestionsAnswered'] as int? ?? 0,
        readingCorrectAnswers: json['readingCorrectAnswers'] as int? ?? 0,
        readingLessonsCompleted: json['readingLessonsCompleted'] as int? ?? 0,
        speakingPromptsCompleted: json['speakingPromptsCompleted'] as int? ?? 0,
        speakingPracticesCompleted: json['speakingPracticesCompleted'] as int? ?? 0,
        listeningQuestionsAnswered: json['listeningQuestionsAnswered'] as int? ?? 0,
        listeningCorrectAnswers: json['listeningCorrectAnswers'] as int? ?? 0,
        listeningLessonsCompleted: json['listeningLessonsCompleted'] as int? ?? 0,
        writingTasksCompleted: json['writingTasksCompleted'] as int? ?? 0,
        writingWordsWritten: json['writingWordsWritten'] as int? ?? 0,
        writingSelfReviewItemsCompleted: json['writingSelfReviewItemsCompleted'] as int? ?? 0,
        grammarTopicStats: (json['grammarTopicStats'] as Map<String, dynamic>? ?? const {})
            .map((key, value) => MapEntry(key, GrammarTopicPerformance(
                  topicId: key,
                  attempts: (value['attempts'] as num?)?.toInt() ?? 0,
                  correct: (value['correct'] as num?)?.toInt() ?? 0,
                ))),
        readingSkillStats: (json['readingSkillStats'] as Map<String, dynamic>? ?? const {})
            .map((key, value) => MapEntry(key, GrammarTopicPerformance(
                  topicId: key,
                  attempts: (value['attempts'] as num?)?.toInt() ?? 0,
                  correct: (value['correct'] as num?)?.toInt() ?? 0,
                ))),
        listeningSkillStats: (json['listeningSkillStats'] as Map<String, dynamic>? ?? const {})
            .map((key, value) => MapEntry(key, GrammarTopicPerformance(
                  topicId: key,
                  attempts: (value['attempts'] as num?)?.toInt() ?? 0,
                  correct: (value['correct'] as num?)?.toInt() ?? 0,
                ))),
      );

  DailyLearningStats add({
    required LearningActivityType activity,
    required int itemsCompleted,
    required int correctAnswers,
    String? grammarTopicId,
    Map<String, GrammarTopicPerformance> readingSkillResults = const {},
    Map<String, GrammarTopicPerformance> listeningSkillResults = const {},
  }) {
    final isGrammar = activity == LearningActivityType.grammarLesson ||
        activity == LearningActivityType.grammarMixedPractice;
    final isVocabulary = activity == LearningActivityType.vocabularyLesson ||
        activity == LearningActivityType.vocabularyReview ||
        activity == LearningActivityType.vocabularyMatchingPractice;
    final isReading = activity == LearningActivityType.readingLesson;
    final isSpeaking = activity == LearningActivityType.speakingPractice;
    final isListening = activity == LearningActivityType.listeningLesson;
    final isWriting = activity == LearningActivityType.writingPractice;
    final nextGrammarTopics = Map<String, GrammarTopicPerformance>.from(grammarTopicStats);
    final nextReadingSkills = Map<String, GrammarTopicPerformance>.from(readingSkillStats);
    final nextListeningSkills = Map<String, GrammarTopicPerformance>.from(listeningSkillStats);
    if (isListening) {
      for (final entry in listeningSkillResults.entries) {
        final id = entry.key.trim();
        if (id.isEmpty) continue;
        final previous = nextListeningSkills[id] ?? GrammarTopicPerformance(topicId: id, attempts: 0, correct: 0);
        final attempts = entry.value.attempts < 0 ? 0 : entry.value.attempts;
        final correct = entry.value.correct.clamp(0, attempts).toInt();
        nextListeningSkills[id] = GrammarTopicPerformance(topicId: id, attempts: previous.attempts + attempts, correct: previous.correct + correct);
      }
    }
    if (isReading) {
      for (final entry in readingSkillResults.entries) {
        final id = entry.key.trim();
        if (id.isEmpty) continue;
        final previous = nextReadingSkills[id] ??
            GrammarTopicPerformance(topicId: id, attempts: 0, correct: 0);
        final attempts = entry.value.attempts < 0 ? 0 : entry.value.attempts;
        final correct = entry.value.correct.clamp(0, attempts).toInt();
        nextReadingSkills[id] = GrammarTopicPerformance(
          topicId: id,
          attempts: previous.attempts + attempts,
          correct: previous.correct + correct,
        );
      }
    }
    if (isGrammar && grammarTopicId != null && grammarTopicId.trim().isNotEmpty) {
      final id = grammarTopicId.trim();
      final previous = nextGrammarTopics[id] ??
          GrammarTopicPerformance(topicId: id, attempts: 0, correct: 0);
      nextGrammarTopics[id] = GrammarTopicPerformance(
        topicId: id,
        attempts: previous.attempts + itemsCompleted,
        correct: previous.correct + correctAnswers,
      );
    }
    return DailyLearningStats(
      vocabularyWordsReviewed: vocabularyWordsReviewed +
          (isVocabulary ? itemsCompleted : 0),
      vocabularyKnown: vocabularyKnown +
          (isVocabulary ? correctAnswers : 0),
      grammarQuestionsAnswered: grammarQuestionsAnswered +
          (isGrammar ? itemsCompleted : 0),
      grammarCorrectAnswers: grammarCorrectAnswers +
          (isGrammar ? correctAnswers : 0),
      vocabularySessionsCompleted: vocabularySessionsCompleted +
          (isVocabulary ? 1 : 0),
      grammarLessonsCompleted: grammarLessonsCompleted +
          (activity == LearningActivityType.grammarLesson ? 1 : 0),
      readingQuestionsAnswered: readingQuestionsAnswered +
          (isReading ? itemsCompleted : 0),
      readingCorrectAnswers: readingCorrectAnswers +
          (isReading ? correctAnswers : 0),
      readingLessonsCompleted: readingLessonsCompleted +
          (isReading ? 1 : 0),
      speakingPromptsCompleted: speakingPromptsCompleted +
          (isSpeaking ? itemsCompleted : 0),
      speakingPracticesCompleted: speakingPracticesCompleted +
          (isSpeaking ? 1 : 0),
      listeningQuestionsAnswered: listeningQuestionsAnswered +
          (isListening ? itemsCompleted : 0),
      listeningCorrectAnswers: listeningCorrectAnswers +
          (isListening ? correctAnswers : 0),
      listeningLessonsCompleted: listeningLessonsCompleted +
          (isListening ? 1 : 0),
      writingTasksCompleted: writingTasksCompleted + (isWriting ? 1 : 0),
      writingWordsWritten: writingWordsWritten + (isWriting ? itemsCompleted : 0),
      writingSelfReviewItemsCompleted: writingSelfReviewItemsCompleted +
          (isWriting ? correctAnswers : 0),
      grammarTopicStats: Map.unmodifiable(nextGrammarTopics),
      readingSkillStats: Map.unmodifiable(nextReadingSkills),
      listeningSkillStats: Map.unmodifiable(nextListeningSkills),
    );
  }
}

class LearnerProgress {
  const LearnerProgress({
    this.totalXp = 0,
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.lastStudyDate,
    this.reviewStates = const {},
    this.completedActivityKeys = const {},
    this.dailyStudySeconds = const {},
    this.recordedStudySessionIds = const {},
    this.dailyLearningStats = const {},
    this.recordedLearningSessionIds = const {},
  });

  final int totalXp;
  final int currentStreak;
  final int longestStreak;
  final DateTime? lastStudyDate;
  final Map<String, WordReviewState> reviewStates;
  final Set<String> completedActivityKeys;
  final Map<String, int> dailyStudySeconds;
  final Set<String> recordedStudySessionIds;
  final Map<String, DailyLearningStats> dailyLearningStats;
  final Set<String> recordedLearningSessionIds;

  DailyLearningStats statsFor(DateTime date) {
    final key = _dateKey(date);
    return dailyLearningStats[key] ?? const DailyLearningStats();
  }

  /// Combines each topic's daily records into lifetime totals. Older saved
  /// progress remains compatible because missing topic maps simply contribute
  /// no observations.
  Map<String, GrammarTopicPerformance> get grammarTopicPerformance {
    final totals = <String, GrammarTopicPerformance>{};
    for (final daily in dailyLearningStats.values) {
      for (final entry in daily.grammarTopicStats.entries) {
        final id = entry.key.trim();
        if (id.isEmpty) continue;
        final previous = totals[id];
        totals[id] = GrammarTopicPerformance(
          topicId: id,
          attempts: (previous?.attempts ?? 0) + entry.value.attempts,
          correct: (previous?.correct ?? 0) + entry.value.correct,
        );
      }
    }
    return Map.unmodifiable(totals);
  }

  /// Lifetime listening comprehension performance grouped by skill.
  Map<String, GrammarTopicPerformance> get listeningSkillPerformance {
    final totals = <String, GrammarTopicPerformance>{};
    for (final daily in dailyLearningStats.values) {
      for (final entry in daily.listeningSkillStats.entries) {
        final previous = totals[entry.key];
        totals[entry.key] = GrammarTopicPerformance(
          topicId: entry.key,
          attempts: (previous?.attempts ?? 0) + entry.value.attempts,
          correct: (previous?.correct ?? 0) + entry.value.correct,
        );
      }
    }
    return Map.unmodifiable(totals);
  }

  /// Lifetime reading comprehension performance grouped by skill.
  Map<String, GrammarTopicPerformance> get readingSkillPerformance {
    final totals = <String, GrammarTopicPerformance>{};
    for (final daily in dailyLearningStats.values) {
      for (final entry in daily.readingSkillStats.entries) {
        final id = entry.key.trim();
        if (id.isEmpty) continue;
        final previous = totals[id];
        totals[id] = GrammarTopicPerformance(
          topicId: id,
          attempts: (previous?.attempts ?? 0) + entry.value.attempts,
          correct: (previous?.correct ?? 0) + entry.value.correct,
        );
      }
    }
    return Map.unmodifiable(totals);
  }

  /// Topic mastery combines lifetime and recent dated performance.
  List<GrammarTopicMastery> grammarTopicMasteryAt(
    DateTime now, {
    int recentWindowDays = 14,
  }) {
    final daily = <String, Map<String, GrammarTopicPerformance>>{};
    for (final entry in dailyLearningStats.entries) {
      daily[entry.key] = entry.value.grammarTopicStats;
    }
    return GrammarTopicMasteryPlanner.build(
      dailyTopicStats: daily,
      now: now,
      recentWindowDays: recentWindowDays,
    );
  }

  /// Last calendar day on which each grammar topic was practiced.
  Map<String, DateTime> get grammarTopicLastPracticedAt {
    final latest = <String, DateTime>{};
    for (final entry in dailyLearningStats.entries) {
      final date = DateTime.tryParse(entry.key);
      if (date == null) continue;
      for (final topicId in entry.value.grammarTopicStats.keys) {
        final id = topicId.trim();
        if (id.isEmpty) continue;
        final previous = latest[id];
        if (previous == null || date.isAfter(previous)) {
          latest[id] = DateTime(date.year, date.month, date.day);
        }
      }
    }
    return Map.unmodifiable(latest);
  }

  int studySecondsFor(DateTime date) {
    final key = '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    return dailyStudySeconds[key] ?? 0;
  }

  /// Recomputes the visible streak against the report's calendar date.
  /// A streak may end yesterday, but expires after one full missed day.
  int currentStreakAt(DateTime endDate) {
    final activeDays = <String>{
      for (final entry in dailyStudySeconds.entries)
        if (entry.value > 0) entry.key,
      for (final entry in dailyLearningStats.entries)
        if (entry.value.hasActivity) entry.key,
    };
    if (activeDays.isEmpty) {
      final last = lastStudyDate;
      if (last == null) return 0;
      final distance = _calendarDayDistance(last, endDate);
      return distance <= 1 ? currentStreak : 0;
    }

    var cursor = DateTime(endDate.year, endDate.month, endDate.day);
    if (!activeDays.contains(_dateKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!activeDays.contains(_dateKey(cursor))) return 0;
    }

    var streak = 0;
    while (activeDays.contains(_dateKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  int get dueReviewCount =>
      reviewStates.values.where((state) => state.isDueAt(DateTime.now())).length;

  Map<String, Object?> toJson() => {
        'schemaVersion': 1,
        'totalXp': totalXp,
        'currentStreak': currentStreak,
        'longestStreak': longestStreak,
        'lastStudyDate': lastStudyDate?.toIso8601String(),
        'reviewStates': reviewStates.map(
          (key, value) => MapEntry(key, value.toJson()),
        ),
        'completedActivityKeys': completedActivityKeys.toList(),
        'dailyStudySeconds': dailyStudySeconds,
        'recordedStudySessionIds': recordedStudySessionIds.toList(),
        'dailyLearningStats': dailyLearningStats.map((key, value) => MapEntry(key, value.toJson())),
        'recordedLearningSessionIds': recordedLearningSessionIds.toList(),
      };

  factory LearnerProgress.fromJson(Map<String, dynamic> json) {
    final rawReviews =
        json['reviewStates'] as Map<String, dynamic>? ?? const {};
    return LearnerProgress(
      totalXp: json['totalXp'] as int? ?? 0,
      currentStreak: json['currentStreak'] as int? ?? 0,
      longestStreak: json['longestStreak'] as int? ?? 0,
      lastStudyDate: json['lastStudyDate'] == null
          ? null
          : DateTime.parse(json['lastStudyDate'] as String),
      reviewStates: rawReviews.map(
        (key, value) => MapEntry(
          key,
          WordReviewState.fromJson(value as Map<String, dynamic>),
        ),
      ),
      completedActivityKeys:
          (json['completedActivityKeys'] as List<dynamic>? ?? const [])
              .map((value) => value as String)
              .toSet(),
      dailyStudySeconds: (json['dailyStudySeconds'] as Map<String, dynamic>? ?? const {})
          .map((key, value) => MapEntry(key, value as int)),
      recordedStudySessionIds:
          (json['recordedStudySessionIds'] as List<dynamic>? ?? const [])
              .map((value) => value as String)
              .toSet(),
      dailyLearningStats: (json['dailyLearningStats'] as Map<String, dynamic>? ?? const {}).map(
        (key, value) => MapEntry(key, DailyLearningStats.fromJson(value as Map<String, dynamic>)),
      ),
      recordedLearningSessionIds:
          (json['recordedLearningSessionIds'] as List<dynamic>? ?? const [])
              .map((value) => value as String)
              .toSet(),
    );
  }
}

/// A seven-day, calendar-based learning summary derived from persisted progress.
class WeeklyLearningSummary {
  const WeeklyLearningSummary({
    required this.days,
    required this.totalStudySeconds,
    required this.vocabularyWordsReviewed,
    required this.vocabularyKnown,
    required this.grammarQuestionsAnswered,
    required this.grammarCorrectAnswers,
    required this.readingLessonsCompleted,
    required this.speakingPracticesCompleted,
    required this.listeningLessonsCompleted,
    required this.listeningQuestionsAnswered,
    required this.listeningCorrectAnswers,
    required this.writingTasksCompleted,
    required this.writingWordsWritten,
    required this.writingSelfReviewItemsCompleted,
    required this.activeDays,
    this.currentStreakDays = 0,
    this.longestStreakDays = 0,
    this.weeklyStudyMinutes = const [],
  });

  final List<DailyLearningPoint> days;
  final int currentStreakDays;
  final int longestStreakDays;
  final List<int> weeklyStudyMinutes;
  final int totalStudySeconds;
  final int vocabularyWordsReviewed;
  final int vocabularyKnown;
  final int grammarQuestionsAnswered;
  final int grammarCorrectAnswers;
  final int readingLessonsCompleted;
  final int speakingPracticesCompleted;
  final int listeningLessonsCompleted;
  final int listeningQuestionsAnswered;
  final int listeningCorrectAnswers;
  final int writingTasksCompleted;
  final int writingWordsWritten;
  final int writingSelfReviewItemsCompleted;
  final int activeDays;

  double get listeningAccuracy => listeningQuestionsAnswered == 0
      ? 0
      : listeningCorrectAnswers / listeningQuestionsAnswered;

  double get vocabularyRecallRate => vocabularyWordsReviewed == 0
      ? 0
      : vocabularyKnown / vocabularyWordsReviewed;

  double get grammarAccuracy => grammarQuestionsAnswered == 0
      ? 0
      : grammarCorrectAnswers / grammarQuestionsAnswered;

  factory WeeklyLearningSummary.fromProgress(
    LearnerProgress progress, {
    required DateTime endDate,
  }) {
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    final points = List<DailyLearningPoint>.generate(7, (index) {
      final date = end.subtract(Duration(days: 6 - index));
      final stats = progress.statsFor(date);
      return DailyLearningPoint(
        date: date,
        studySeconds: progress.studySecondsFor(date),
        vocabularyWordsReviewed: stats.vocabularyWordsReviewed,
        vocabularyKnown: stats.vocabularyKnown,
        grammarQuestionsAnswered: stats.grammarQuestionsAnswered,
        grammarCorrectAnswers: stats.grammarCorrectAnswers,
        readingLessonsCompleted: stats.readingLessonsCompleted,
        speakingPracticesCompleted: stats.speakingPracticesCompleted,
        listeningLessonsCompleted: stats.listeningLessonsCompleted,
        listeningQuestionsAnswered: stats.listeningQuestionsAnswered,
        listeningCorrectAnswers: stats.listeningCorrectAnswers,
        writingTasksCompleted: stats.writingTasksCompleted,
        writingWordsWritten: stats.writingWordsWritten,
        writingSelfReviewItemsCompleted: stats.writingSelfReviewItemsCompleted,
      );
    }, growable: false);
    return WeeklyLearningSummary(
      days: List.unmodifiable(points),
      totalStudySeconds: points.fold(0, (sum, day) => sum + day.studySeconds),
      vocabularyWordsReviewed: points.fold(
        0, (sum, day) => sum + day.vocabularyWordsReviewed),
      vocabularyKnown: points.fold(
        0, (sum, day) => sum + day.vocabularyKnown),
      grammarQuestionsAnswered: points.fold(
        0, (sum, day) => sum + day.grammarQuestionsAnswered),
      grammarCorrectAnswers: points.fold(
        0, (sum, day) => sum + day.grammarCorrectAnswers),
      readingLessonsCompleted: points.fold(
        0, (sum, day) => sum + day.readingLessonsCompleted),
      speakingPracticesCompleted: points.fold(
        0, (sum, day) => sum + day.speakingPracticesCompleted),
      listeningLessonsCompleted: points.fold(
        0, (sum, day) => sum + day.listeningLessonsCompleted),
      listeningQuestionsAnswered: points.fold(
        0, (sum, day) => sum + day.listeningQuestionsAnswered),
      listeningCorrectAnswers: points.fold(
        0, (sum, day) => sum + day.listeningCorrectAnswers),
      writingTasksCompleted: points.fold(
        0, (sum, day) => sum + day.writingTasksCompleted),
      writingWordsWritten: points.fold(
        0, (sum, day) => sum + day.writingWordsWritten),
      writingSelfReviewItemsCompleted: points.fold(
        0, (sum, day) => sum + day.writingSelfReviewItemsCompleted),
      activeDays: points.where((day) =>
        day.studySeconds > 0 ||
        day.vocabularyWordsReviewed > 0 ||
        day.grammarQuestionsAnswered > 0 ||
        day.readingLessonsCompleted > 0 ||
        day.speakingPracticesCompleted > 0 ||
        day.listeningLessonsCompleted > 0 ||
        day.writingTasksCompleted > 0).length,
      currentStreakDays: progress.currentStreakAt(end),
      longestStreakDays: progress.longestStreak,
      weeklyStudyMinutes: List<int>.generate(4, (weekIndex) {
        final weekEnd = end.subtract(Duration(days: (3 - weekIndex) * 7));
        var seconds = 0;
        for (var dayIndex = 0; dayIndex < 7; dayIndex++) {
          final date = weekEnd.subtract(Duration(days: 6 - dayIndex));
          seconds += progress.studySecondsFor(date);
        }
        return (seconds / 60).round();
      }, growable: false),
    );
  }
}

class DailyLearningPoint {
  const DailyLearningPoint({
    required this.date,
    required this.studySeconds,
    required this.vocabularyWordsReviewed,
    required this.vocabularyKnown,
    required this.grammarQuestionsAnswered,
    required this.grammarCorrectAnswers,
    required this.readingLessonsCompleted,
    required this.speakingPracticesCompleted,
    required this.listeningLessonsCompleted,
    required this.listeningQuestionsAnswered,
    required this.listeningCorrectAnswers,
    required this.writingTasksCompleted,
    required this.writingWordsWritten,
    required this.writingSelfReviewItemsCompleted,
  });

  final DateTime date;
  final int studySeconds;
  final int vocabularyWordsReviewed;
  final int vocabularyKnown;
  final int grammarQuestionsAnswered;
  final int grammarCorrectAnswers;
  final int readingLessonsCompleted;
  final int speakingPracticesCompleted;
  final int listeningLessonsCompleted;
  final int listeningQuestionsAnswered;
  final int listeningCorrectAnswers;
  final int writingTasksCompleted;
  final int writingWordsWritten;
  final int writingSelfReviewItemsCompleted;
}

class ActivityCompletion {
  const ActivityCompletion({
    required this.progress,
    required this.xpAwarded,
    required this.alreadyRewarded,
  });

  final LearnerProgress progress;
  final int xpAwarded;
  final bool alreadyRewarded;
}

abstract interface class ProgressRepository {
  Future<LearnerProgress> load();

  Future<void> saveWordReview(WordReviewState state);

  Future<LearnerProgress> recordStudyDuration({
    required String sessionId,
    required Duration duration,
    required DateTime completedAt,
  });

  Future<LearnerProgress> recordLearningResult({
    required String sessionId,
    required LearningActivityType activity,
    required int itemsCompleted,
    required int correctAnswers,
    required DateTime completedAt,
    String? grammarTopicId,
    Map<String, GrammarTopicPerformance> readingSkillResults = const {},
    Map<String, GrammarTopicPerformance> listeningSkillResults = const {},
  });

  Future<ActivityCompletion> completeActivity({
    required LearningActivityType activity,
    required String activityId,
    required DateTime completedAt,
  });
}

String _dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

int _calendarDayDistance(DateTime earlier, DateTime later) {
  final earlierDay = DateTime.utc(earlier.year, earlier.month, earlier.day);
  final laterDay = DateTime.utc(later.year, later.month, later.day);
  return laterDay.difference(earlierDay).inDays;
}

/// Shared implementation used by the device store and deterministic tests.
class InMemoryProgressRepository implements ProgressRepository {
  LearnerProgress _progress;

  InMemoryProgressRepository({LearnerProgress? initial})
      : _progress = initial ?? const LearnerProgress();

  @override
  Future<LearnerProgress> load() async => _progress;

  Future<void> persist() async {}

  @override
  Future<void> saveWordReview(WordReviewState state) async {
    _progress = LearnerProgress(
      totalXp: _progress.totalXp,
      currentStreak: _progress.currentStreak,
      longestStreak: _progress.longestStreak,
      lastStudyDate: _progress.lastStudyDate,
      reviewStates: {
        ..._progress.reviewStates,
        state.wordId: state,
      },
      completedActivityKeys: _progress.completedActivityKeys,
      dailyStudySeconds: _progress.dailyStudySeconds,
      recordedStudySessionIds: _progress.recordedStudySessionIds,
      dailyLearningStats: _progress.dailyLearningStats,
      recordedLearningSessionIds: _progress.recordedLearningSessionIds,
    );
    await persist();
  }

  @override
  Future<LearnerProgress> recordStudyDuration({
    required String sessionId,
    required Duration duration,
    required DateTime completedAt,
  }) async {
    if (_progress.recordedStudySessionIds.contains(sessionId)) return _progress;
    final seconds = duration.inSeconds.clamp(0, 24 * 60 * 60).toInt();
    if (seconds <= 0) return _progress;
    final day = DateTime(
      completedAt.year,
      completedAt.month,
      completedAt.day,
    );
    final dayKey = _dateKey(day);
    final previousDay = _progress.lastStudyDate == null
        ? null
        : DateTime(
            _progress.lastStudyDate!.year,
            _progress.lastStudyDate!.month,
            _progress.lastStudyDate!.day,
          );
    var nextStreak = _progress.currentStreak;
    if (previousDay == null) {
      nextStreak = 1;
    } else if (day.isAtSameMomentAs(previousDay)) {
      nextStreak = _progress.currentStreak;
    } else if (_calendarDayDistance(previousDay, day) == 1) {
      nextStreak = _progress.currentStreak + 1;
    } else if (day.isAfter(previousDay)) {
      nextStreak = 1;
    }
    final nextLastStudyDate = day.isAfter(previousDay ?? DateTime(1))
        ? day
        : _progress.lastStudyDate;
    final nextLongestStreak = nextStreak > _progress.longestStreak
        ? nextStreak
        : _progress.longestStreak;
    _progress = LearnerProgress(
      totalXp: _progress.totalXp,
      currentStreak: nextStreak,
      longestStreak: nextLongestStreak,
      lastStudyDate: nextLastStudyDate,
      reviewStates: _progress.reviewStates,
      completedActivityKeys: _progress.completedActivityKeys,
      dailyStudySeconds: {
        ..._progress.dailyStudySeconds,
        dayKey: (_progress.dailyStudySeconds[dayKey] ?? 0) + seconds,
      },
      recordedStudySessionIds: {..._progress.recordedStudySessionIds, sessionId},
      dailyLearningStats: _progress.dailyLearningStats,
      recordedLearningSessionIds: _progress.recordedLearningSessionIds,
    );
    await persist();
    return _progress;
  }

  @override
  Future<LearnerProgress> recordLearningResult({
    required String sessionId,
    required LearningActivityType activity,
    required int itemsCompleted,
    required int correctAnswers,
    required DateTime completedAt,
    String? grammarTopicId,
    Map<String, GrammarTopicPerformance> readingSkillResults = const {},
    Map<String, GrammarTopicPerformance> listeningSkillResults = const {},
  }) async {
    if (_progress.recordedLearningSessionIds.contains(sessionId)) return _progress;
    final itemCount = itemsCompleted < 0 ? 0 : itemsCompleted;
    final correctCount = correctAnswers.clamp(0, itemCount).toInt();
    final dayKey = _dateKey(completedAt);
    final current = _progress.dailyLearningStats[dayKey] ??
        const DailyLearningStats();
    _progress = LearnerProgress(
      totalXp: _progress.totalXp,
      currentStreak: _progress.currentStreak,
      longestStreak: _progress.longestStreak,
      lastStudyDate: _progress.lastStudyDate,
      reviewStates: _progress.reviewStates,
      completedActivityKeys: _progress.completedActivityKeys,
      dailyStudySeconds: _progress.dailyStudySeconds,
      recordedStudySessionIds: _progress.recordedStudySessionIds,
      dailyLearningStats: {
        ..._progress.dailyLearningStats,
        dayKey: current.add(
          activity: activity,
          itemsCompleted: itemCount,
          correctAnswers: correctCount,
          grammarTopicId: grammarTopicId,
          readingSkillResults: readingSkillResults,
          listeningSkillResults: listeningSkillResults,
        ),
      },
      recordedLearningSessionIds: {
        ..._progress.recordedLearningSessionIds,
        sessionId,
      },
    );
    await persist();
    return _progress;
  }

  @override
  Future<ActivityCompletion> completeActivity({
    required LearningActivityType activity,
    required String activityId,
    required DateTime completedAt,
  }) async {
    final day = DateTime(
      completedAt.year,
      completedAt.month,
      completedAt.day,
    );
    final dayKey =
        '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    final completionKey = '${activity.name}:$activityId:$dayKey';

    if (_progress.completedActivityKeys.contains(completionKey)) {
      return ActivityCompletion(
        progress: _progress,
        xpAwarded: 0,
        alreadyRewarded: true,
      );
    }

    var nextStreak = _progress.currentStreak;
    final previousDay = _progress.lastStudyDate == null
        ? null
        : DateTime(
            _progress.lastStudyDate!.year,
            _progress.lastStudyDate!.month,
            _progress.lastStudyDate!.day,
          );

    if (previousDay == null) {
      nextStreak = 1;
    } else if (day.isAtSameMomentAs(previousDay)) {
      nextStreak = _progress.currentStreak;
    } else if (_calendarDayDistance(previousDay, day) == 1) {
      nextStreak = _progress.currentStreak + 1;
    } else if (day.isAfter(previousDay)) {
      nextStreak = 1;
    }

    final points = XpPolicy.pointsFor(activity);
    _progress = LearnerProgress(
      totalXp: _progress.totalXp + points,
      currentStreak: nextStreak,
      longestStreak: nextStreak > _progress.longestStreak
          ? nextStreak
          : _progress.longestStreak,
      lastStudyDate: day.isAfter(previousDay ?? DateTime(1))
          ? day
          : _progress.lastStudyDate,
      reviewStates: _progress.reviewStates,
      completedActivityKeys: {
        ..._progress.completedActivityKeys,
        completionKey,
      },
      dailyStudySeconds: _progress.dailyStudySeconds,
      recordedStudySessionIds: _progress.recordedStudySessionIds,
      dailyLearningStats: _progress.dailyLearningStats,
      recordedLearningSessionIds: _progress.recordedLearningSessionIds,
    );
    await persist();

    return ActivityCompletion(
      progress: _progress,
      xpAwarded: points,
      alreadyRewarded: false,
    );
  }
}

class SharedPreferencesProgressRepository extends InMemoryProgressRepository {
  SharedPreferencesProgressRepository._(this._preferences, {LearnerProgress? initial})
      : super(initial: initial);

  static const _storageKey = 'wordmaster.learner_progress.v1';
  final SharedPreferences _preferences;

  static Future<SharedPreferencesProgressRepository> create(
    SharedPreferences preferences,
  ) async {
    final raw = preferences.getString(_storageKey);
    LearnerProgress? restored;
    if (raw != null) {
      try {
        restored = LearnerProgress.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
      } on FormatException {
        restored = null;
      } on TypeError {
        restored = null;
      }
    }
    return SharedPreferencesProgressRepository._(
      preferences,
      initial: restored,
    );
  }

  @override
  Future<void> persist() async {
    final snapshot = await load();
    await _preferences.setString(
      _storageKey,
      jsonEncode(snapshot.toJson()),
    );
  }
}
