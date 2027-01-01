import 'dart:convert';

import 'package:flutter/services.dart';

const _supportedSpeakingLevels = {'A1', 'A2', 'B1', 'B2', 'C1', 'C2'};

class SpeakingPrompt {
  const SpeakingPrompt({
    required this.id,
    required this.title,
    required this.level,
    required this.instruction,
    required this.questions,
    required this.usefulPhrases,
    this.sampleAnswer,
    this.answerTips = const [],
  });

  final String id;
  final String title;
  final String level;
  final String instruction;
  final List<String> questions;
  final List<String> usefulPhrases;
  final String? sampleAnswer;
  final List<String> answerTips;

  factory SpeakingPrompt.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String? ?? '').trim();
    final title = (json['title'] as String? ?? '').trim();
    final level = (json['level'] as String? ?? '').trim().toUpperCase();
    final instruction = (json['instruction'] as String? ?? '').trim();
    final rawQuestions = json['questions'];
    final rawPhrases = json['usefulPhrases'];
    final rawSampleAnswer = json['sampleAnswer'];
    final rawAnswerTips = json['answerTips'] ?? const [];

    if (id.isEmpty ||
        title.isEmpty ||
        !_supportedSpeakingLevels.contains(level) ||
        instruction.isEmpty ||
        rawQuestions is! List ||
        rawQuestions.isEmpty ||
        rawPhrases is! List ||
        (rawSampleAnswer != null &&
            (rawSampleAnswer is! String || rawSampleAnswer.trim().isEmpty)) ||
        rawAnswerTips is! List) {
      throw FormatException('Invalid speaking prompt: $id');
    }

    List<String> parseNonEmptyStrings(List<dynamic> values, String field) {
      final parsed = <String>[];
      for (final value in values) {
        if (value is! String || value.trim().isEmpty) {
          throw FormatException('Invalid $field in speaking prompt: $id');
        }
        parsed.add(value.trim());
      }
      return List.unmodifiable(parsed);
    }

    return SpeakingPrompt(
      id: id,
      title: title,
      level: level,
      instruction: instruction,
      questions: parseNonEmptyStrings(rawQuestions, 'questions'),
      usefulPhrases: parseNonEmptyStrings(rawPhrases, 'usefulPhrases'),
      sampleAnswer: (rawSampleAnswer as String?)?.trim(),
      answerTips: parseNonEmptyStrings(rawAnswerTips, 'answerTips'),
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
    return parsePrompts(source, level: normalizedLevel);
  }

  /// Parses and validates every prompt in the selected CEFR pack.
  static List<SpeakingPrompt> parsePrompts(
    String source, {
    required String level,
  }) {
    final normalizedLevel = level.trim().toUpperCase();
    if (!_assetPaths.containsKey(normalizedLevel)) return const [];

    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Speaking content root must be an object.');
    }
    final rawPrompts = decoded['prompts'];
    if (rawPrompts is! List) {
      throw const FormatException('Speaking prompts must be a list.');
    }

    final prompts = rawPrompts.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Speaking prompt must be an object.');
      }
      final prompt = SpeakingPrompt.fromJson(item);
      if (prompt.level != normalizedLevel) {
        throw FormatException(
          'Speaking prompt ${prompt.id} has level ${prompt.level}; '
          'expected $normalizedLevel.',
        );
      }
      return prompt;
    }).toList(growable: false);

    final ids = <String>{};
    for (final prompt in prompts) {
      if (!ids.add(prompt.id)) {
        throw FormatException('Duplicate speaking prompt id: ${prompt.id}');
      }
    }
    return List.unmodifiable(prompts);
  }
}
