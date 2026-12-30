// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

class LearningLanguage {
  const LearningLanguage({
    required this.code,
    required this.nativeName,
    required this.englishName,
    required this.textDirection,
  });

  final String code;
  final String nativeName;
  final String englishName;
  final TextDirection textDirection;

  factory LearningLanguage.fromJson(Map<String, dynamic> json) {
    return LearningLanguage(
      code: json['code'] as String,
      nativeName: json['nativeName'] as String,
      englishName: json['englishName'] as String,
      textDirection: json['textDirection'] == 'rtl'
          ? TextDirection.rtl
          : TextDirection.ltr,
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
  });

  final String id;
  final String word;
  final String meaning;
  final String example;
  final String translation;
  final String partOfSpeech;

  factory StudyWord.fromJson(Map<String, dynamic> json) {
    return StudyWord(
      id: json['id'] as String,
      word: json['word'] as String,
      meaning: json['meaning'] as String,
      example: json['example'] as String,
      translation: json['translation'] as String,
      partOfSpeech: json['partOfSpeech'] as String,
    );
  }
}
