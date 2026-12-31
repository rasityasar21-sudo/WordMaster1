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
    final id = (json['id'] as String? ?? '').trim();
    final title = (json['title'] as String? ?? '').trim();
    final level = (json['level'] as String? ?? '').trim();
    final explanation = (json['explanation'] as String? ?? '').trim();
    final examples = (json['examples'] as List<dynamic>? ?? const [])
        .map((item) => (item as String).trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
    final questions = (json['questions'] as List<dynamic>? ?? const [])
        .map((item) => GrammarQuestion.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);

    if (id.isEmpty ||
        title.isEmpty ||
        level.isEmpty ||
        explanation.isEmpty ||
        questions.isEmpty) {
      throw FormatException('Invalid grammar lesson metadata: $id');
    }
    return GrammarLesson(
      id: id,
      title: title,
      level: level,
      status: json['status'] as String? ?? 'prototype_draft',
      reviewRequiredBeforePublication:
          json['reviewRequiredBeforePublication'] as bool? ?? true,
      explanation: explanation,
      examples: List.unmodifiable(examples),
      questions: List.unmodifiable(questions),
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
    final prompt = (json['prompt'] as String? ?? '').trim();
    final explanation = (json['explanation'] as String? ?? '').trim();
    final options = (json['options'] as List<dynamic>? ?? const [])
        .map((item) => (item as String).trim())
        .toList(growable: false);
    final correctIndex = json['correctIndex'] as int? ?? -1;
    final normalizedOptions = options.map((item) => item.toLowerCase()).toSet();

    if (prompt.isEmpty ||
        explanation.isEmpty ||
        options.length < 2 ||
        options.any((item) => item.isEmpty) ||
        normalizedOptions.length != options.length ||
        correctIndex < 0 ||
        correctIndex >= options.length) {
      throw FormatException('Invalid grammar question: $prompt');
    }
    return GrammarQuestion(
      prompt: prompt,
      options: List.unmodifiable(options),
      correctIndex: correctIndex,
      explanation: explanation,
    );
  }
}
