import 'learning_engine.dart';
import 'progress_repository.dart';

enum LearningSkillModule { reading, listening }

class LearningSkillRecommendation {
  const LearningSkillRecommendation({
    required this.module,
    required this.skillId,
    required this.skillLabel,
    required this.accuracy,
    required this.attempts,
    required this.guidance,
    this.trendDelta,
  });

  final LearningSkillModule module;
  final String skillId;
  final String skillLabel;
  final double accuracy;
  final int attempts;
  final String guidance;
  final double? trendDelta;

  String? get trendLabel {
    final delta = trendDelta;
    if (delta == null) return null;
    final points = (delta.abs() * 100).round();
    if (delta >= 0.05) return 'Son 7 gün: önceki döneme göre %$points puan ilerleme';
    if (delta <= -0.05) return 'Son 7 gün: önceki döneme göre %$points puan düşüş';
    return 'Son 7 gün: performansın benzer seviyede';
  }

  String get moduleLabel => switch (module) {
        LearningSkillModule.reading => 'Reading',
        LearningSkillModule.listening => 'Listening',
      };
}

enum LearningModule { vocabulary, grammar, reading, listening, speaking, writing }

class LearningModuleSnapshot {
  const LearningModuleSnapshot({
    required this.module,
    required this.activityCount,
    required this.description,
  });

  final LearningModule module;
  final int activityCount;
  final String description;

  String get label => switch (module) {
        LearningModule.vocabulary => 'Vocabulary',
        LearningModule.grammar => 'Grammar',
        LearningModule.reading => 'Reading',
        LearningModule.listening => 'Listening',
        LearningModule.speaking => 'Speaking',
        LearningModule.writing => 'Writing',
      };

  bool get hasActivity => activityCount > 0;
}

class WeeklyLearningPlanDay {
  const WeeklyLearningPlanDay({
    required this.date,
    required this.module,
    required this.focus,
    required this.reason,
    required this.durationMinutes,
    this.completed = false,
  });

  final DateTime date;
  final LearningModule module;
  final String focus;
  final String reason;
  final int durationMinutes;
  final bool completed;

  String get moduleLabel => switch (module) {
        LearningModule.vocabulary => 'Vocabulary',
        LearningModule.grammar => 'Grammar',
        LearningModule.reading => 'Reading',
        LearningModule.listening => 'Listening',
        LearningModule.speaking => 'Speaking',
        LearningModule.writing => 'Writing',
      };
}


class WeeklyLearningPlanProgress {
  const WeeklyLearningPlanProgress({
    required this.plannedDays,
    required this.completedDays,
    required this.targetMinutes,
    required this.actualMinutes,
  });

  final int plannedDays;
  final int completedDays;
  final int targetMinutes;
  final int actualMinutes;

  double get completionRate =>
      plannedDays <= 0 ? 0 : (completedDays / plannedDays).clamp(0, 1).toDouble();

  double get timeProgress =>
      targetMinutes <= 0 ? 0 : (actualMinutes / targetMinutes).clamp(0, 1).toDouble();

  int get remainingMinutes =>
      (targetMinutes - actualMinutes).clamp(0, targetMinutes).toInt();
}

class _SkillWindow {
  const _SkillWindow(this.attempts, this.correct);
  final int attempts;
  final int correct;
  double? get accuracy => attempts == 0 ? null : correct / attempts;
}

class LearningSkillRecommendationPlanner {
  const LearningSkillRecommendationPlanner._();

  static const int defaultMinimumAttempts = 3;
  static const int defaultLimit = 3;
  static const int defaultWindowDays = 7;

  static const Map<String, String> _readingLabels = {
    'detail': 'Okumada detayları anlama',
    'mainIdea': 'Okumada ana fikri bulma',
    'inference': 'Okumada çıkarım yapma',
    'vocabularyInContext': 'Okumada bağlamdan kelime anlama',
    'authorPurposeAndTone': 'Yazarın amacı ve tutumu',
  };

  static const Map<String, String> _listeningLabels = {
    'detail': 'Dinlemede detayları anlama',
    'mainIdea': 'Dinlemede ana fikri anlama',
    'inference': 'Dinlemede çıkarım yapma',
    'vocabularyInContext': 'Dinlemede bağlamdan kelime anlama',
    'speakerIntentAndTone': 'Konuşmacının amacı ve tutumu',
  };

  static const Map<String, String> _guidance = {
    'detail': 'Kısa metin veya konuşmalarda kim, ne, nerede ve ne zaman bilgilerini yakalamaya odaklan.',
    'mainIdea': 'İçeriğin tamamını tek cümleyle özetlemeyi dene; tek tek ayrıntılardan önce ana mesajı bul.',
    'inference': 'Doğrudan söylenmeyen bilgileri, metindeki veya konuşmadaki ipuçlarından çıkarmaya çalış.',
    'vocabularyInContext': 'Bilinmeyen kelimeyi hemen çevirmeden önce çevresindeki cümlelerden anlamını tahmin et.',
    'authorPurposeAndTone': 'Yazarın amacını ve metnin tonunu belirlemek için kelime seçimine ve anlatım biçimine dikkat et.',
    'speakerIntentAndTone': 'Konuşmacının amacını ve tutumunu anlamak için vurguya, kelime seçimine ve konuşma bağlamına dikkat et.',
  };

  /// Builds a seven-day learning overview without treating activity counts
  /// as proficiency scores for modules that do not have objective scoring.
  static List<LearningModuleSnapshot> buildModuleOverview({
    required Map<String, DailyLearningStats> dailyLearningStats,
    DateTime? now,
    int windowDays = 7,
  }) {
    if (windowDays < 1) return const [];
    final referenceDate = now ?? DateTime.now();
    final today = DateTime(referenceDate.year, referenceDate.month, referenceDate.day);
    var vocabularyReviewed = 0;
    var vocabularyKnown = 0;
    var grammarAttempts = 0;
    var grammarCorrect = 0;
    var readingAttempts = 0;
    var readingCorrect = 0;
    var listeningAttempts = 0;
    var listeningCorrect = 0;
    var speakingPrompts = 0;
    var speakingPractices = 0;
    var writingTasks = 0;
    var writingWords = 0;
    int boundedCorrect(int correct, int attempts) =>
        attempts <= 0 ? 0 : correct.clamp(0, attempts).toInt();
    for (final entry in dailyLearningStats.entries) {
      final parsedDate = DateTime.tryParse(entry.key);
      if (parsedDate == null) continue;
      final date = DateTime(parsedDate.year, parsedDate.month, parsedDate.day);
      final age = today.difference(date).inDays;
      if (age < 0 || age >= windowDays) continue;
      final day = entry.value;
      vocabularyReviewed += day.vocabularyWordsReviewed;
      vocabularyKnown += day.vocabularyKnown;
      grammarAttempts += day.grammarQuestionsAnswered;
      grammarCorrect += boundedCorrect(day.grammarCorrectAnswers, day.grammarQuestionsAnswered);
      readingAttempts += day.readingQuestionsAnswered;
      readingCorrect += boundedCorrect(day.readingCorrectAnswers, day.readingQuestionsAnswered);
      listeningAttempts += day.listeningQuestionsAnswered;
      listeningCorrect += boundedCorrect(day.listeningCorrectAnswers, day.listeningQuestionsAnswered);
      speakingPrompts += day.speakingPromptsCompleted;
      speakingPractices += day.speakingPracticesCompleted;
      writingTasks += day.writingTasksCompleted;
      writingWords += day.writingWordsWritten;
    }
    String accuracy(int correct, int attempts) =>
        attempts == 0 ? 'Henüz ölçülebilir cevap yok' : '$correct/$attempts doğru • ${(correct / attempts * 100).round()}%';
    return List.unmodifiable([
      LearningModuleSnapshot(
        module: LearningModule.vocabulary,
        activityCount: vocabularyReviewed,
        description: vocabularyReviewed == 0
            ? 'Henüz kelime tekrarı kaydı yok'
            : '$vocabularyReviewed kelime tekrarlandı • $vocabularyKnown bilinen olarak işaretlendi',
      ),
      LearningModuleSnapshot(
        module: LearningModule.grammar,
        activityCount: grammarAttempts,
        description: accuracy(grammarCorrect, grammarAttempts),
      ),
      LearningModuleSnapshot(
        module: LearningModule.reading,
        activityCount: readingAttempts,
        description: accuracy(readingCorrect, readingAttempts),
      ),
      LearningModuleSnapshot(
        module: LearningModule.listening,
        activityCount: listeningAttempts,
        description: accuracy(listeningCorrect, listeningAttempts),
      ),
      LearningModuleSnapshot(
        module: LearningModule.speaking,
        activityCount: speakingPrompts,
        description: speakingPractices == 0
            ? 'Henüz konuşma çalışması kaydı yok'
            : '$speakingPractices çalışma • $speakingPrompts konuşma istemi tamamlandı',
      ),
      LearningModuleSnapshot(
        module: LearningModule.writing,
        activityCount: writingTasks,
        description: writingTasks == 0
            ? 'Henüz yazma görevi kaydı yok'
            : '$writingTasks görev • $writingWords kelime yazıldı',
      ),
    ]);
  }

  /// Builds a balanced seven-day plan from recent activity and scored practice.
  /// Speaking and writing use practice coverage, not invented accuracy scores.

  /// Moves overdue, incomplete plan items to consecutive dates after the
  /// current plan without changing completed or not-yet-due items.
  static List<WeeklyLearningPlanDay> rescheduleMissedDays({
    required List<WeeklyLearningPlanDay> plan,
    DateTime? now,
  }) {
    if (plan.isEmpty) return const [];
    final reference = now ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);
    final ordered = [...plan]..sort((a, b) => a.date.compareTo(b.date));
    var nextDate = ordered.last.date.isBefore(today)
        ? today
        : ordered.last.date.add(const Duration(days: 1));
    final result = <WeeklyLearningPlanDay>[];
    for (final day in ordered) {
      final date = DateTime(day.date.year, day.date.month, day.date.day);
      if (!day.completed && date.isBefore(today)) {
        result.add(WeeklyLearningPlanDay(
          date: nextDate,
          module: day.module,
          focus: day.focus,
          reason: 'Önceki gün tamamlanmadığı için sonraki uygun güne aktarıldı.',
          durationMinutes: day.durationMinutes,
          completed: false,
        ));
        nextDate = nextDate.add(const Duration(days: 1));
      } else {
        result.add(day);
      }
    }
    result.sort((a, b) => a.date.compareTo(b.date));
    return List.unmodifiable(result);
  }

  static WeeklyLearningPlanProgress summarizeWeeklyPlan({
    required List<WeeklyLearningPlanDay> plan,
    required int actualStudySeconds,
  }) {
    final targetMinutes = plan.fold<int>(
      0,
      (total, day) => total + day.durationMinutes,
    );
    return WeeklyLearningPlanProgress(
      plannedDays: plan.length,
      completedDays: plan.where((day) => day.completed).length,
      targetMinutes: targetMinutes,
      actualMinutes: actualStudySeconds <= 0 ? 0 : actualStudySeconds ~/ 60,
    );
  }

  static List<WeeklyLearningPlanDay> buildWeeklyPlan({
    required Map<String, DailyLearningStats> dailyLearningStats,
    DateTime? now,
    int weeklyGoalMinutes = 140,
  }) {
    final safeGoalMinutes = weeklyGoalMinutes.clamp(7, 1260).toInt();
    final baseDailyMinutes = safeGoalMinutes ~/ 7;
    final extraDailyMinutes = safeGoalMinutes % 7;
    final reference = now ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);
    final attempts = <LearningModule, int>{};
    final correct = <LearningModule, int>{};
    final activity = <LearningModule, int>{};

    for (final entry in dailyLearningStats.entries) {
      final parsed = DateTime.tryParse(entry.key);
      if (parsed == null) continue;
      final date = DateTime(parsed.year, parsed.month, parsed.day);
      final age = today.difference(date).inDays;
      if (age < 0 || age >= defaultWindowDays) continue;
      final stats = entry.value;

      void addScore(LearningModule module, int count, int right) {
        final safeCount = count < 0 ? 0 : count;
        final safeCorrect = safeCount == 0 ? 0 : right.clamp(0, safeCount).toInt();
        attempts.update(module, (value) => value + safeCount, ifAbsent: () => safeCount);
        correct.update(module, (value) => value + safeCorrect, ifAbsent: () => safeCorrect);
      }

      void addActivity(LearningModule module, int count) {
        final safeCount = count < 0 ? 0 : count;
        activity.update(module, (value) => value + safeCount, ifAbsent: () => safeCount);
      }

      addScore(LearningModule.grammar, stats.grammarQuestionsAnswered, stats.grammarCorrectAnswers);
      addScore(LearningModule.reading, stats.readingQuestionsAnswered, stats.readingCorrectAnswers);
      addScore(LearningModule.listening, stats.listeningQuestionsAnswered, stats.listeningCorrectAnswers);
      addActivity(LearningModule.vocabulary, stats.vocabularyWordsReviewed);
      addActivity(LearningModule.speaking, stats.speakingPracticesCompleted);
      addActivity(LearningModule.writing, stats.writingTasksCompleted);
    }

    final priorities = <LearningModule, double>{};
    for (final module in [LearningModule.grammar, LearningModule.reading, LearningModule.listening]) {
      final count = attempts[module] ?? 0;
      priorities[module] = count >= defaultMinimumAttempts
          ? 1 - ((correct[module] ?? 0) / count)
          : 0.45;
    }
    for (final module in [LearningModule.vocabulary, LearningModule.speaking, LearningModule.writing]) {
      priorities[module] = (activity[module] ?? 0) == 0 ? 0.8 : 0.35;
    }

    final focus = <LearningModule, String>{
      LearningModule.vocabulary: 'Önceki kelimeleri aralıklı tekrar et; birkaçını cümle içinde kullan.',
      LearningModule.grammar: 'Zorlandığın gramer konusunu tekrar et ve ardından kısa bir soru seti çöz.',
      LearningModule.reading: 'Seviyene uygun kısa bir metin oku; ana fikir ve ayrıntıları belirle.',
      LearningModule.listening: 'Kısa bir dinleme çalışması yap; önce genel anlamı, sonra ayrıntıları yakala.',
      LearningModule.speaking: 'Bir konuşma sorusuna sesli cevap ver; anlaşılır ve tam cümleler kur.',
      LearningModule.writing: 'Kısa bir paragraf yaz; giriş, ana fikir ve bağlayıcı ifadeleri kontrol et.',
    };
    String reasonFor(LearningModule module) {
      if (module == LearningModule.grammar ||
          module == LearningModule.reading ||
          module == LearningModule.listening) {
        final count = attempts[module] ?? 0;
        if (count < defaultMinimumAttempts) {
          return 'Başarı oranı belirlemek için son 7 günde henüz yeterli cevap yok.';
        }
        return 'Son 7 gündeki $count cevap ve doğruluk oranına göre önceliklendirildi.';
      }
      if ((activity[module] ?? 0) == 0) {
        return 'Son 7 günde bu modülde etkinlik kaydı olmadığı için plana eklendi.';
      }
      return 'Son 7 günde yapılan çalışmayı düzenli sürdürmek için plana eklendi.';
    }

    bool completedOn(LearningModule module, DateTime date) {
      final key = '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
      final day = dailyLearningStats[key];
      if (day == null) return false;
      return switch (module) {
        LearningModule.vocabulary => day.vocabularySessionsCompleted > 0 || day.vocabularyWordsReviewed > 0,
        LearningModule.grammar => day.grammarQuestionsAnswered > 0,
        LearningModule.reading => day.readingLessonsCompleted > 0 || day.readingQuestionsAnswered > 0,
        LearningModule.listening => day.listeningLessonsCompleted > 0 || day.listeningQuestionsAnswered > 0,
        LearningModule.speaking => day.speakingPracticesCompleted > 0,
        LearningModule.writing => day.writingTasksCompleted > 0,
      };
    }

    final ordered = LearningModule.values.toList()
      ..sort((a, b) {
        final priority = (priorities[b] ?? 0).compareTo(priorities[a] ?? 0);
        return priority != 0 ? priority : a.index.compareTo(b.index);
      });
    return List.unmodifiable(List.generate(7, (index) {
      final module = ordered[index % ordered.length];
      return WeeklyLearningPlanDay(
        date: today.add(Duration(days: index)),
        module: module,
        focus: focus[module]!,
        reason: reasonFor(module),
        durationMinutes: baseDailyMinutes + (index < extraDailyMinutes ? 1 : 0),
        completed: completedOn(module, today.add(Duration(days: index))),
      );
    }));
  }

  static List<LearningSkillRecommendation> build({
    required List<GrammarTopicPerformance> readingSkills,
    required List<GrammarTopicPerformance> listeningSkills,
    Map<String, DailyLearningStats> dailyLearningStats = const {},
    DateTime? now,
    int minimumAttempts = defaultMinimumAttempts,
    int limit = defaultLimit,
    int windowDays = defaultWindowDays,
  }) {
    if (minimumAttempts < 1 || limit < 1 || windowDays < 1) return const [];
    final referenceDate = now ?? DateTime.now();
    final today = DateTime(referenceDate.year, referenceDate.month, referenceDate.day);
    final recommendations = <LearningSkillRecommendation>[];

    _SkillWindow windowFor(String skillId, LearningSkillModule module, bool recent) {
      var attempts = 0;
      var correct = 0;
      for (final entry in dailyLearningStats.entries) {
        final date = DateTime.tryParse(entry.key);
        if (date == null) continue;
        final day = DateTime(date.year, date.month, date.day);
        final age = today.difference(day).inDays;
        final inWindow = recent ? age >= 0 && age < windowDays : age >= windowDays && age < windowDays * 2;
        if (!inWindow) continue;
        final stats = module == LearningSkillModule.reading
            ? entry.value.readingSkillStats
            : entry.value.listeningSkillStats;
        final performance = stats[skillId];
        if (performance == null || performance.attempts <= 0 || performance.correct < 0 || performance.correct > performance.attempts) continue;
        attempts += performance.attempts;
        correct += performance.correct;
      }
      return _SkillWindow(attempts, correct);
    }

    void add(List<GrammarTopicPerformance> skills, LearningSkillModule module, Map<String, String> labels) {
      for (final skill in skills) {
        final accuracy = skill.accuracy;
        if (skill.topicId.trim().isEmpty || skill.attempts < minimumAttempts || skill.correct < 0 || skill.correct > skill.attempts || accuracy == null) continue;
        final label = labels[skill.topicId];
        final guidance = _guidance[skill.topicId];
        if (label == null || guidance == null) continue;
        final recent = windowFor(skill.topicId, module, true);
        final previous = windowFor(skill.topicId, module, false);
        final trend = recent.attempts >= 2 && previous.attempts >= 2
            ? recent.accuracy! - previous.accuracy!
            : null;
        recommendations.add(LearningSkillRecommendation(
          module: module,
          skillId: skill.topicId,
          skillLabel: label,
          accuracy: accuracy,
          attempts: skill.attempts,
          guidance: guidance,
          trendDelta: trend,
        ));
      }
    }

    add(readingSkills, LearningSkillModule.reading, _readingLabels);
    add(listeningSkills, LearningSkillModule.listening, _listeningLabels);
    recommendations.sort((a, b) {
      final aPriority = a.accuracy + ((a.trendDelta ?? 0).clamp(-0.3, 0.3) * 0.5);
      final bPriority = b.accuracy + ((b.trendDelta ?? 0).clamp(-0.3, 0.3) * 0.5);
      final priorityOrder = aPriority.compareTo(bPriority);
      if (priorityOrder != 0) return priorityOrder;
      final accuracyOrder = a.accuracy.compareTo(b.accuracy);
      if (accuracyOrder != 0) return accuracyOrder;
      final evidenceOrder = b.attempts.compareTo(a.attempts);
      if (evidenceOrder != 0) return evidenceOrder;
      final moduleOrder = a.module.index.compareTo(b.module.index);
      if (moduleOrder != 0) return moduleOrder;
      return a.skillId.compareTo(b.skillId);
    });
    return List.unmodifiable(recommendations.take(limit));
  }
}