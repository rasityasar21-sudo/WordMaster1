import 'learning_engine.dart';

enum LearningSkillModule { reading, listening }

class LearningSkillRecommendation {
  const LearningSkillRecommendation({
    required this.module,
    required this.skillId,
    required this.skillLabel,
    required this.accuracy,
    required this.attempts,
    required this.guidance,
  });

  final LearningSkillModule module;
  final String skillId;
  final String skillLabel;
  final double accuracy;
  final int attempts;
  final String guidance;

  String get moduleLabel => switch (module) {
        LearningSkillModule.reading => 'Reading',
        LearningSkillModule.listening => 'Listening',
      };
}

class LearningSkillRecommendationPlanner {
  const LearningSkillRecommendationPlanner._();

  static const int defaultMinimumAttempts = 3;
  static const int defaultLimit = 3;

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
    'detail':
        'Kısa metin veya konuşmalarda kim, ne, nerede ve ne zaman bilgilerini yakalamaya odaklan.',
    'mainIdea':
        'İçeriğin tamamını tek cümleyle özetlemeyi dene; tek tek ayrıntılardan önce ana mesajı bul.',
    'inference':
        'Doğrudan söylenmeyen bilgileri, metindeki veya konuşmadaki ipuçlarından çıkarmaya çalış.',
    'vocabularyInContext':
        'Bilinmeyen kelimeyi hemen çevirmeden önce çevresindeki cümlelerden anlamını tahmin et.',
    'authorPurposeAndTone':
        'Yazarın amacını ve metnin tonunu belirlemek için kelime seçimine ve anlatım biçimine dikkat et.',
    'speakerIntentAndTone':
        'Konuşmacının amacını ve tutumunu anlamak için vurguya, kelime seçimine ve konuşma bağlamına dikkat et.',
  };

  static List<LearningSkillRecommendation> build({
    required List<GrammarTopicPerformance> readingSkills,
    required List<GrammarTopicPerformance> listeningSkills,
    int minimumAttempts = defaultMinimumAttempts,
    int limit = defaultLimit,
  }) {
    if (minimumAttempts < 1 || limit < 1) return const [];
    final recommendations = <LearningSkillRecommendation>[];
    void add(
      List<GrammarTopicPerformance> skills,
      LearningSkillModule module,
      Map<String, String> labels,
    ) {
      for (final skill in skills) {
        final accuracy = skill.accuracy;
        if (skill.topicId.trim().isEmpty ||
            skill.attempts < minimumAttempts ||
            skill.correct < 0 ||
            skill.correct > skill.attempts ||
            accuracy == null) {
          continue;
        }
        final label = labels[skill.topicId];
        final guidance = _guidance[skill.topicId];
        if (label == null || guidance == null) continue;
        recommendations.add(LearningSkillRecommendation(
          module: module,
          skillId: skill.topicId,
          skillLabel: label,
          accuracy: accuracy,
          attempts: skill.attempts,
          guidance: guidance,
        ));
      }
    }

    add(readingSkills, LearningSkillModule.reading, _readingLabels);
    add(listeningSkills, LearningSkillModule.listening, _listeningLabels);
    recommendations.sort((a, b) {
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
