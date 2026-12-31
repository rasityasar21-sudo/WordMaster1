import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/grammar_lesson.dart';

class GrammarContentRepository {
  const GrammarContentRepository();

  Future<List<GrammarLesson>> loadLessons({String? level}) async {
    const paths = [
      'assets/data/grammar/en_tr_a1_present_simple.json',
      'assets/data/grammar/en_tr_grammar_expansion.json',
      'assets/data/grammar/en_tr_grammar_advanced.json',
      'assets/data/grammar/en_tr_grammar_conditions_and_wishes.json',
      'assets/data/grammar/en_tr_grammar_b2_c1.json',
      'assets/data/grammar/en_tr_c2_grammar.json',
    ];
    final lessons = <GrammarLesson>[];
    for (final path in paths) {
      final source = await rootBundle.loadString(path);
      final decoded = jsonDecode(source) as List<dynamic>;
      lessons.addAll(decoded.map(
        (item) => GrammarLesson.fromJson(item as Map<String, dynamic>),
      ));
    }
    final ids = lessons.map((lesson) => lesson.id).toSet();
    for (final lesson in lessons) {
      for (final prerequisiteId in lesson.prerequisiteIds) {
        if (!ids.contains(prerequisiteId)) {
          throw FormatException(
            'Unknown grammar prerequisite $prerequisiteId for ${lesson.id}',
          );
        }
      }
    }
    final filtered = level == null
        ? lessons
        : lessons.where((lesson) => lesson.level == level).toList();
    return List<GrammarLesson>.unmodifiable(filtered);
  }

  Future<List<GrammarLesson>> loadAvailableLessons({
    required Set<String> completedLessonIds,
    String? level,
  }) async {
    final lessons = await loadLessons(level: level);
    return GrammarCurriculumPlanner.availableLessons(
      lessons: lessons,
      completedLessonIds: completedLessonIds,
    );
  }
}
