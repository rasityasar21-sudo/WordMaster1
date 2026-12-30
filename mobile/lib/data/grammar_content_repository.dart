import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/grammar_lesson.dart';

class GrammarContentRepository {
  const GrammarContentRepository();

  Future<List<GrammarLesson>> loadLessons() async {
    final source = await rootBundle.loadString(
      'assets/data/grammar/en_tr_a1_present_simple.json',
    );
    final decoded = jsonDecode(source) as List<dynamic>;
    return decoded
        .map((item) => GrammarLesson.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }
}
