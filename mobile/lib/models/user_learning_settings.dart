class UserLearningSettings {
  const UserLearningSettings({
    required this.learningLanguageCode,
    required this.level,
    required this.dailyGoalMinutes,
    this.interfaceLocale = 'tr',
    this.explanationLanguageCode = 'tr',
    String? contentLocale,
    int? weeklyGoalMinutes,
  })  : contentLocale = contentLocale ?? learningLanguageCode,
        weeklyGoalMinutes = weeklyGoalMinutes ?? dailyGoalMinutes * 7;

  /// Locale used by navigation, buttons, and system messages.
  final String interfaceLocale;

  /// Language being studied, independent from the interface language.
  final String learningLanguageCode;

  /// Language used for definitions, translations, and grammar explanations.
  final String explanationLanguageCode;

  /// Regional variant of the learning content, such as en-US or en-GB.
  final String contentLocale;

  final String level;
  final int dailyGoalMinutes;
  /// Weekly target in minutes. Defaults to seven times the daily target.
  final int weeklyGoalMinutes;

  Map<String, Object?> toJson() => {
        'schemaVersion': 2,
        'interfaceLocale': interfaceLocale,
        'learningLanguageCode': learningLanguageCode,
        'explanationLanguageCode': explanationLanguageCode,
        'contentLocale': contentLocale,
        'level': level,
        'dailyGoalMinutes': dailyGoalMinutes,
        'weeklyGoalMinutes': weeklyGoalMinutes,
      };

  factory UserLearningSettings.fromJson(Map<String, dynamic> json) {
    final learningLanguage = json['learningLanguageCode'] as String?;
    final interfaceLocale = json['interfaceLocale'] as String? ?? 'tr';
    final explanationLanguage =
        json['explanationLanguageCode'] as String? ?? 'tr';
    final contentLocale =
        json['contentLocale'] as String? ?? learningLanguage;
    final level = json['level'] as String?;
    final goal = json['dailyGoalMinutes'] as int?;
    final weeklyGoal = json['weeklyGoalMinutes'] as int? ?? (goal == null ? null : goal * 7);
    const validLevels = {'A1', 'A2', 'B1', 'B2', 'C1', 'C2'};
    const validGoals = {5, 10, 15, 20, 30};

    bool validLanguageTag(String? value) {
      if (value == null || value.isEmpty || value.trim() != value) {
        return false;
      }
      final parts = value.split('-');
      return parts.every((part) =>
          part.isNotEmpty &&
          part.length <= 8 &&
          RegExp(r'^[A-Za-z0-9]+$').hasMatch(part));
    }

    if (!validLanguageTag(learningLanguage) ||
        !validLanguageTag(interfaceLocale) ||
        !validLanguageTag(explanationLanguage) ||
        !validLanguageTag(contentLocale) ||
        level == null ||
        !validLevels.contains(level) ||
        goal == null ||
        !validGoals.contains(goal) ||
        weeklyGoal == null ||
        weeklyGoal < 35 ||
        weeklyGoal > 2100 ||
        weeklyGoal % 5 != 0) {
      throw const FormatException('Invalid learner settings');
    }

    return UserLearningSettings(
      interfaceLocale: interfaceLocale,
      learningLanguageCode: learningLanguage!,
      explanationLanguageCode: explanationLanguage,
      contentLocale: contentLocale!,
      level: level,
      dailyGoalMinutes: goal,
      weeklyGoalMinutes: weeklyGoal,
    );
  }
}
