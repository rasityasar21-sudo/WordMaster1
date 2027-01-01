import 'dart:convert';

import 'package:flutter/services.dart';

import 'grammar_lesson.dart';

enum ReadingSkill {
  detail,
  mainIdea,
  inference,
  vocabularyInContext,
  authorPurposeAndTone;

  static ReadingSkill parse(Object? value) {
    switch ((value as String? ?? 'detail').trim()) {
      case 'detail': return ReadingSkill.detail;
      case 'mainIdea': return ReadingSkill.mainIdea;
      case 'inference': return ReadingSkill.inference;
      case 'vocabularyInContext': return ReadingSkill.vocabularyInContext;
      case 'authorPurposeAndTone': return ReadingSkill.authorPurposeAndTone;
      default: throw FormatException('Unsupported reading skill: $value');
    }
  }

  String get label {
    switch (this) {
      case ReadingSkill.detail: return 'Detay';
      case ReadingSkill.mainIdea: return 'Ana fikir';
      case ReadingSkill.inference: return 'Çıkarım';
      case ReadingSkill.vocabularyInContext: return 'Bağlamdan kelime';
      case ReadingSkill.authorPurposeAndTone: return 'Yazarın amacı ve tutumu';
    }
  }
}

class ReadingQuestion {
  const ReadingQuestion({
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    required this.skill,
  });

  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final ReadingSkill skill;

  factory ReadingQuestion.fromJson(Map<String, dynamic> json) {
    final base = GrammarQuestion.fromJson(json);
    if (base.type != GrammarExerciseType.multipleChoice) {
      throw const FormatException('Reading questions must be multiple choice.');
    }
    return ReadingQuestion(
      prompt: base.prompt,
      options: base.options,
      correctIndex: base.correctIndex,
      explanation: base.explanation,
      skill: ReadingSkill.parse(json['skill']),
    );
  }
}

class ReadingSkillResult {
  const ReadingSkillResult({
    required this.skill,
    required this.total,
    required this.correct,
  });

  final ReadingSkill skill;
  final int total;
  final int correct;

  int get accuracyPercent => total == 0 ? 0 : (correct * 100 / total).round();

  static List<ReadingSkillResult> summarize(
    Iterable<ReadingQuestion> questions,
    Map<ReadingSkill, int> correctBySkill,
  ) {
    final totals = <ReadingSkill, int>{};
    for (final question in questions) {
      totals.update(question.skill, (value) => value + 1, ifAbsent: () => 1);
    }
    return List.unmodifiable(
      totals.entries.map(
        (entry) => ReadingSkillResult(
          skill: entry.key,
          total: entry.value,
          correct: (correctBySkill[entry.key] ?? 0).clamp(0, entry.value).toInt(),
        ),
      ),
    );
  }
}

class ReadingLesson {
  const ReadingLesson({
    required this.id,
    required this.title,
    required this.level,
    required this.passage,
    required this.questions,
  });

  final String id;
  final String title;
  final String level;
  final String passage;
  final List<ReadingQuestion> questions;

  factory ReadingLesson.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String? ?? '').trim();
    final title = (json['title'] as String? ?? '').trim();
    final level = (json['level'] as String? ?? '').trim().toUpperCase();
    final passage = (json['passage'] as String? ?? '').trim();
    final rawQuestions = json['questions'];
    const supportedLevels = {'A1', 'A2', 'B1', 'B2', 'C1', 'C2'};
    if (id.isEmpty || title.isEmpty || !supportedLevels.contains(level) ||
        passage.isEmpty || rawQuestions is! List || rawQuestions.isEmpty) {
      throw FormatException('Invalid reading lesson: $id');
    }

    final questions = rawQuestions.map((item) {
      if (item is! Map<String, dynamic>) {
        throw FormatException('Invalid reading question in lesson: $id');
      }
      try {
        return ReadingQuestion.fromJson(item);
      } on FormatException catch (error) {
        throw FormatException('Invalid reading question in $id: $error');
      }
    }).toList(growable: false);

    return ReadingLesson(
      id: id,
      title: title,
      level: level,
      passage: passage,
      questions: List.unmodifiable(questions),
    );
  }
}

class ReadingContentRepository {
  const ReadingContentRepository();

  static const Map<String, String> _assetPaths = {
    'A1': 'assets/data/reading/en_tr_reading_a1.json',
    'A2': 'assets/data/reading/en_tr_reading_a2.json',
    'B1': 'assets/data/reading/en_tr_reading_b1.json',
    'B2': 'assets/data/reading/en_tr_reading_b2.json',
    'C1': 'assets/data/reading/en_tr_reading_c1.json',
    'C2': 'assets/data/reading/en_tr_reading_c2.json',
  };

  static void validateLessons(Iterable<ReadingLesson> source) {
    final seenIds = <String>{};
    for (final lesson in source) {
      if (!seenIds.add(lesson.id)) {
        throw FormatException('Duplicate reading lesson ID: ${lesson.id}');
      }
    }
  }

  Future<List<ReadingLesson>> loadLessons({String? level}) async {
    final normalizedLevel = (level ?? 'A1').trim().toUpperCase();
    final assetPath = _assetPaths[normalizedLevel];
    if (assetPath == null) return const [];
    final source = await rootBundle.loadString(assetPath);
    return parseLessons(source, level: normalizedLevel);
  }

  /// Parses and validates the entire selected level pack before returning it.
  ///
  /// Duplicate IDs and mismatched CEFR labels must not be hidden by filtering.
  static List<ReadingLesson> parseLessons(
    String source, {
    required String level,
  }) {
    final normalizedLevel = level.trim().toUpperCase();
    if (!_assetPaths.containsKey(normalizedLevel)) return const [];

    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Reading content root must be an object.');
    }
    final rawLessons = decoded['lessons'];
    if (rawLessons is! List) {
      throw const FormatException('Reading lessons must be a list.');
    }

    final lessons = rawLessons.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Reading lesson entries must be objects.');
      }
      final lesson = ReadingLesson.fromJson(item);
      if (lesson.level != normalizedLevel) {
        throw FormatException(
          'Reading lesson ${lesson.id} has level ${lesson.level}; '
          'expected $normalizedLevel.',
        );
      }
      return lesson;
    }).toList(growable: false);

    validateLessons(lessons);
    return List.unmodifiable(lessons);
  }
}
