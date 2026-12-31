import 'dart:convert';

import 'package:flutter/services.dart';

class SpeakingPrompt {
  const SpeakingPrompt({
    required this.id,
    required this.title,
    required this.level,
    required this.instruction,
    required this.questions,
    required this.usefulPhrases,
  });

  final String id;
  final String title;
  final String level;
  final String instruction;
  final List<String> questions;
  final List<String> usefulPhrases;

  factory SpeakingPrompt.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String? ?? '').trim();
    final title = (json['title'] as String? ?? '').trim();
    final level = (json['level'] as String? ?? '').trim();
    final instruction = (json['instruction'] as String? ?? '').trim();
    final questions = json['questions'];
    final phrases = json['usefulPhrases'];
    if (id.isEmpty ||
        title.isEmpty ||
        level.isEmpty ||
        instruction.isEmpty ||
        questions is! List ||
        questions.isEmpty ||
        phrases is! List) {
      throw FormatException('Invalid speaking prompt: $id');
    }
    return SpeakingPrompt(
      id: id,
      title: title,
      level: level,
      instruction: instruction,
      questions: List.unmodifiable(questions.map((value) => value as String)),
      usefulPhrases: List.unmodifiable(phrases.map((value) => value as String)),
    );
  }
}

class SpeakingContentRepository {
  const SpeakingContentRepository();

  static const Map<String, String> _assetPaths = {
    'A1': 'assets/data/speaking/en_tr_speaking_a1.json',
    'A2': 'assets/data/speaking/en_tr_speaking_a2.json',
    'B1': 'assets/data/speaking/en_tr_speaking_b1.json',
    'B2': 'assets/data/speaking/en_tr_speaking_b2.json',
    'C1': 'assets/data/speaking/en_tr_speaking_c1.json',
    'C2': 'assets/data/speaking/en_tr_speaking_c2.json',
  };

  Future<List<SpeakingPrompt>> loadPrompts({String? level}) async {
    final normalizedLevel = (level ?? 'A1').trim().toUpperCase();
    final assetPath = _assetPaths[normalizedLevel];
    if (assetPath == null) return const [];
    final source = await rootBundle.loadString(assetPath);
    final decoded = jsonDecode(source) as Map<String, dynamic>;
    final rawPrompts = decoded['prompts'];
    if (rawPrompts is! List) {
      throw const FormatException('Speaking prompts must be a list.');
    }
    final prompts = rawPrompts.map(
      (item) => SpeakingPrompt.fromJson(item as Map<String, dynamic>),
    );
    return List.unmodifiable(
      prompts.where((prompt) => prompt.level == normalizedLevel),
    );
  }
}
