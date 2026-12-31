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
    final level = (json['level'] as String? ?? '').trim();
    final passage = (json['passage'] as String? ?? '').trim();
    final rawQuestions = json['questions'];
    if (id.isEmpty || title.isEmpty || level.isEmpty || passage.isEmpty ||
        rawQuestions is! List || rawQuestions.isEmpty) {
      throw FormatException('Invalid reading lesson: $id');
    }
    return ReadingLesson(
      id: id,
      title: title,
      level: level,
      passage: passage,
      questions: List.unmodifiable(rawQuestions.map(
        (item) => GrammarQuestion.fromJson(item as Map<String, dynamic>),
      )),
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
    final lessons = rawLessons.map(
      (item) => ReadingLesson.fromJson(item as Map<String, dynamic>),
    );
    return List.unmodifiable(
      lessons.where((lesson) => lesson.level == normalizedLevel),
    );
  }
}
