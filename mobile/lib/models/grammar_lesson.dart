class GrammarLesson {
  const GrammarLesson({
    required this.id,
    required this.title,
    required this.level,
    required this.status,
    required this.reviewRequiredBeforePublication,
    required this.explanation,
    required this.examples,
    required this.questions,
  });

  final String id;
  final String title;
  final String level;
  final String status;
  final bool reviewRequiredBeforePublication;
  final String explanation;
  final List<String> examples;
  final List<GrammarQuestion> questions;

  factory GrammarLesson.fromJson(Map<String, dynamic> json) {
    return GrammarLesson(
      id: json['id'] as String,
      title: json['title'] as String,
      level: json['level'] as String,
      status: json['status'] as String? ?? 'prototype_draft',
      reviewRequiredBeforePublication:
          json['reviewRequiredBeforePublication'] as bool? ?? true,
      explanation: json['explanation'] as String,
      examples: (json['examples'] as List<dynamic>).cast<String>(),
      questions: (json['questions'] as List<dynamic>)
          .map((item) => GrammarQuestion.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
    );
  }
}

class GrammarQuestion {
  const GrammarQuestion({
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });

  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String explanation;

  factory GrammarQuestion.fromJson(Map<String, dynamic> json) {
    final options = (json['options'] as List<dynamic>).cast<String>();
    final correctIndex = json['correctIndex'] as int;
    if (options.length < 2 ||
        correctIndex < 0 ||
        correctIndex >= options.length) {
      throw FormatException('Invalid grammar question: ${json['prompt']}');
    }
    return GrammarQuestion(
      prompt: json['prompt'] as String,
      options: options,
      correctIndex: correctIndex,
      explanation: json['explanation'] as String,
    );
  }
}
