class UserLearningSettings {
  const UserLearningSettings({
    required this.learningLanguageCode,
    required this.level,
    required this.dailyGoalMinutes,
  });

  final String learningLanguageCode;
  final String level;
  final int dailyGoalMinutes;

  Map<String, Object?> toJson() => {
        'learningLanguageCode': learningLanguageCode,
        'level': level,
        'dailyGoalMinutes': dailyGoalMinutes,
      };

  factory UserLearningSettings.fromJson(Map<String, dynamic> json) {
    final language = json['learningLanguageCode'] as String?;
    final level = json['level'] as String?;
    final goal = json['dailyGoalMinutes'] as int?;
    const validLevels = {'A1', 'A2', 'B1', 'B2', 'C1', 'C2'};
    const validGoals = {5, 10, 15, 20, 30};
    if (language == null ||
        language.isEmpty ||
        level == null ||
        !validLevels.contains(level) ||
        goal == null ||
        !validGoals.contains(goal)) {
      throw const FormatException('Invalid learner settings');
    }
    return UserLearningSettings(
      learningLanguageCode: language,
      level: level,
      dailyGoalMinutes: goal,
    );
  }
}
