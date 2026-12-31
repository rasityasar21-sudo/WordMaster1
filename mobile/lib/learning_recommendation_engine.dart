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