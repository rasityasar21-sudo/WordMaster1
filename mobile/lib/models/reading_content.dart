import 'dart:convert';

import 'package:flutter/services.dart';

import 'grammar_lesson.dart';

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
  final List<GrammarQuestion> questions;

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
      final question = GrammarQuestion.fromJson(item);
      if (question.type != GrammarExerciseType.multipleChoice) {
        throw FormatException('Reading questions must be multiple choice: $id');
      }
      return question;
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
    final decoded = jsonDecode(source) as Map<String, dynamic>;
    final rawLessons = decoded['lessons'];
    if (rawLessons is! List) {
      throw const FormatException('Reading lessons must be a list.');
    }
    final lessons = rawLessons.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Reading lesson entries must be objects.');
      }
      return ReadingLesson.fromJson(item);
    }).where((lesson) => lesson.level == normalizedLevel).toList(growable: false);
    validateLessons(lessons);
    return List.unmodifiable(lessons);
  }
}
