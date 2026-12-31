// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

class LearningLanguage {
  const LearningLanguage({
    required this.code,
    required this.nativeName,
    required this.englishName,
    required this.textDirection,
    String? locale,
  }) : locale = locale ?? code;

  final String code;
  final String locale;
  final String nativeName;
  final String englishName;
  final TextDirection textDirection;

  factory LearningLanguage.fromJson(Map<String, dynamic> json) {
    final code = json['code'] as String;
    return LearningLanguage(
      code: code,
      locale: json['locale'] as String? ?? code,
      nativeName: json['nativeName'] as String,
      englishName: json['englishName'] as String,
      textDirection: json['textDirection'] == 'rtl'
          ? TextDirection.rtl
          : TextDirection.ltr,
    );
  }
}

class StudyWordSense {
  const StudyWordSense({
    required this.id,
    required this.meaning,
    required this.partOfSpeech,
    required this.example,
    required this.translation,
  });

  final String id;
  final String meaning;
  final String partOfSpeech;
  final String example;
  final String translation;

  factory StudyWordSense.fromJson(Map<String, dynamic> json) {
    return StudyWordSense(
      id: json['id'] as String,
      meaning: json['meaning'] as String,
      partOfSpeech: json['partOfSpeech'] as String,
      example: json['example'] as String,
      translation: json['translation'] as String,
    );
  }
}

class StudyWord {
  const StudyWord({
    required this.id,
    required this.word,
    required this.meaning,
    required this.example,
    required this.translation,
    required this.partOfSpeech,
    this.category = 'uncategorized',
    this.countability,
    this.pluralForm,
    this.verbForms = const {},
    this.senses = const [],
    this.cefrLevel,
    this.ipa,
    this.synonyms = const [],
    this.antonyms = const [],
    this.collocations = const [],
    this.wordFamily = const [],
    this.usageNote,
  });

  final String id;
  final String word;
  final String meaning;
  final String example;
  final String translation;
  final String partOfSpeech;
  final String category;
  final String? countability;
  final String? pluralForm;
  final Map<String, String> verbForms;
  final List<StudyWordSense> senses;
  final String? cefrLevel;
  final String? ipa;
  final List<String> synonyms;
  final List<String> antonyms;
  final List<String> collocations;
  final List<String> wordFamily;
  final String? usageNote;

  factory StudyWord.fromJson(Map<String, dynamic> json) {
    return StudyWord(
      id: json['id'] as String,
      word: json['word'] as String,
      meaning: json['meaning'] as String,
      example: json['example'] as String,
      translation: json['translation'] as String,
      partOfSpeech: json['partOfSpeech'] as String,
      category: json['category'] as String? ?? 'uncategorized',
      countability: json['countability'] as String?,
      pluralForm: json['pluralForm'] as String?,
      verbForms: (json['verbForms'] as Map<String, dynamic>? ?? const {})
          .map((key, value) => MapEntry(key, value as String)),
      senses: (json['senses'] as List<dynamic>? ?? const [])
          .map((item) => StudyWordSense.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      cefrLevel: json['cefrLevel'] as String?,
      ipa: json['ipa'] as String?,
      synonyms: (json['synonyms'] as List<dynamic>? ?? const [])
          .map((value) => value as String).toList(growable: false),
      antonyms: (json['antonyms'] as List<dynamic>? ?? const [])
          .map((value) => value as String).toList(growable: false),
      collocations: (json['collocations'] as List<dynamic>? ?? const [])
          .map((value) => value as String).toList(growable: false),
      wordFamily: (json['wordFamily'] as List<dynamic>? ?? const [])
          .map((value) => value as String).toList(growable: false),
      usageNote: json['usageNote'] as String?,
    );
  }
}

class StudyContentPackDescriptor {
  const StudyContentPackDescriptor({
    required this.contentId,
    required this.learningLanguage,
    required this.explanationLanguage,
    required this.level,
    required this.assetPath,
    required this.status,
  });

  final String contentId;
  final String learningLanguage;
  final String explanationLanguage;
  final String level;
  final String assetPath;
  final String status;

  factory StudyContentPackDescriptor.fromJson(Map<String, dynamic> json) {
    const supportedLevels = {'A1', 'A2', 'B1', 'B2', 'C1', 'C2'};
    final level = json['level'] as String;
    if (!supportedLevels.contains(level)) {
      throw FormatException('Unsupported CEFR level: $level');
    }
    return StudyContentPackDescriptor(
      contentId: json['contentId'] as String,
      learningLanguage: json['learningLanguage'] as String,
      explanationLanguage: json['explanationLanguage'] as String,
      level: level,
      assetPath: json['assetPath'] as String,
      status: json['status'] as String,
    );
  }
}

