/// Curated listening content models and validation.
library;

const supportedListeningLevels = <String>{
  'A1',
  'A2',
  'B1',
  'B2',
  'C1',
  'C2',
};

class ListeningOption {
  const ListeningOption({required this.id, required this.text});

  final String id;
  final String text;

  factory ListeningOption.fromJson(Map<String, dynamic> json) {
    return ListeningOption(
      id: json['id'] as String,
      text: json['text'] as String,
    );
  }
}

class ListeningQuestion {
  const ListeningQuestion({
    required this.id,
    required this.prompt,
    required this.options,
    required this.correctOptionId,
    required this.explanation,
  });

  final String id;
  final String prompt;
  final List<ListeningOption> options;
  final String correctOptionId;
  final String explanation;

  factory ListeningQuestion.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'];
    if (rawOptions is! List) {
      throw const FormatException('Question options must be a list.');
    }
    return ListeningQuestion(
      id: json['id'] as String,
      prompt: json['prompt'] as String,
      options: rawOptions
          .map((item) => ListeningOption.fromJson(
                Map<String, dynamic>.from(item as Map),
              ))
          .toList(growable: false),
      correctOptionId: json['correctOptionId'] as String,
      explanation: json['explanation'] as String,
    );
  }
}

class ListeningExercise {
  const ListeningExercise({
    required this.id,
    required this.title,
    required this.level,
    required this.audioAsset,
    required this.durationSeconds,
    required this.transcript,
    required this.questions,
  });

  final String id;
  final String title;
  final String level;
  final String audioAsset;
  final int durationSeconds;
  final String transcript;
  final List<ListeningQuestion> questions;

  factory ListeningExercise.fromJson(Map<String, dynamic> json) {
    final rawQuestions = json['questions'];
    if (rawQuestions is! List) {
      throw const FormatException('Exercise questions must be a list.');
    }
    return ListeningExercise(
      id: json['id'] as String,
      title: json['title'] as String,
      level: json['level'] as String,
      audioAsset: json['audioAsset'] as String,
      durationSeconds: (json['durationSeconds'] as num).toInt(),
      transcript: json['transcript'] as String,
      questions: rawQuestions
          .map((item) => ListeningQuestion.fromJson(
                Map<String, dynamic>.from(item as Map),
              ))
          .toList(growable: false),
    );
  }
}

class ListeningContentAudit {
  const ListeningContentAudit(this.issues);

  final List<String> issues;

  bool get isPublishable => issues.isEmpty;
}

class ListeningContentValidator {
  const ListeningContentValidator();

  ListeningContentAudit audit(Map<String, dynamic> pack) {
    final issues = <String>[];
    if (pack['contentId'] is! String ||
        (pack['contentId'] as String).trim().isEmpty) {
      issues.add('contentId is required.');
    }
    if (pack['status'] != 'approved') {
      issues.add('Listening content must be approved.');
    }
    if (pack['reviewRequiredBeforePublication'] != false) {
      issues.add('Expert review must be completed before publication.');
    }
    final level = pack['level'];
    if (level is! String || !supportedListeningLevels.contains(level)) {
      issues.add('A supported CEFR level is required.');
    }
    final rawExercises = pack['exercises'];
    if (rawExercises is! List || rawExercises.isEmpty) {
      issues.add('At least one listening exercise is required.');
      return ListeningContentAudit(List.unmodifiable(issues));
    }

    final exerciseIds = <String>{};
    for (var i = 0; i < rawExercises.length; i++) {
      final raw = rawExercises[i];
      if (raw is! Map) {
        issues.add('Exercise at index $i must be an object.');
        continue;
      }
      final id = raw['id'];
      if (id is! String || id.trim().isEmpty) {
        issues.add('Exercise at index $i has no valid id.');
      } else if (!exerciseIds.add(id.trim())) {
        issues.add('Duplicate exercise id: ${id.trim()}.');
      }
      for (final field in ['title', 'audioAsset', 'transcript']) {
        final value = raw[field];
        if (value is! String || value.trim().isEmpty) {
          issues.add('Exercise ${id ?? i} requires $field.');
        }
      }
      if (raw['level'] != level) {
        issues.add('Exercise ${id ?? i} level must match pack level.');
      }
      final duration = raw['durationSeconds'];
      if (duration is! num || !duration.isFinite || duration <= 0) {
        issues.add('Exercise ${id ?? i} has invalid durationSeconds.');
      }
      final questions = raw['questions'];
      if (questions is! List || questions.isEmpty) {
        issues.add('Exercise ${id ?? i} needs at least one question.');
        continue;
      }
      final questionIds = <String>{};
      for (var q = 0; q < questions.length; q++) {
        final question = questions[q];
        if (question is! Map) {
          issues.add('Question $q in exercise ${id ?? i} must be an object.');
          continue;
        }
        final questionId = question['id'];
        if (questionId is! String || questionId.trim().isEmpty) {
          issues.add('Question $q in exercise ${id ?? i} needs an id.');
        } else if (!questionIds.add(questionId.trim())) {
          issues.add('Duplicate question id: ${questionId.trim()}.');
        }
        for (final field in ['prompt', 'explanation', 'correctOptionId']) {
          final value = question[field];
          if (value is! String || value.trim().isEmpty) {
            issues.add('Question ${questionId ?? q} requires $field.');
          }
        }
        final options = question['options'];
        if (options is! List || options.length < 2) {
          issues.add('Question ${questionId ?? q} needs at least two options.');
          continue;
        }
        final optionIds = <String>{};
        for (final option in options) {
          if (option is! Map) {
            issues.add('Question ${questionId ?? q} has an invalid option.');
            continue;
          }
          final optionId = option['id'];
          final text = option['text'];
          if (optionId is! String ||
              optionId.trim().isEmpty ||
              text is! String ||
              text.trim().isEmpty) {
            issues.add('Question ${questionId ?? q} has an incomplete option.');
          } else if (!optionIds.add(optionId.trim())) {
            issues.add('Question ${questionId ?? q} has duplicate option ids.');
          }
        }
        if (question['correctOptionId'] is String &&
            !optionIds.contains(question['correctOptionId'])) {
          issues.add('Question ${questionId ?? q} references a missing answer.');
        }
      }
    }
    return ListeningContentAudit(List.unmodifiable(issues));
  }
}
