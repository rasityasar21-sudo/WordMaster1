import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/study_content.dart';

/// Loads curated learning catalogues and lesson content from bundled assets.
class StudyContentRepository {
  const StudyContentRepository();

  Future<List<LearningLanguage>> loadLanguages() async {
    final source = await rootBundle.loadString('assets/data/languages.json');
    final decoded = jsonDecode(source) as List<dynamic>;
    return decoded
        .map((item) => LearningLanguage.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<List<StudyWord>> loadStarterWords() async {
    final source = await rootBundle
        .loadString('assets/data/content/en_tr_a1_starter.json');
    final decoded = jsonDecode(source) as Map<String, dynamic>;
    final items = decoded['words'] as List<dynamic>;
    return items
        .map((item) => StudyWord.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }
}
