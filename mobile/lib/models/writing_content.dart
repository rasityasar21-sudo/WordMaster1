import 'dart:convert';

import 'package:flutter/services.dart';

class WritingTask {
  const WritingTask({
    required this.id,
    required this.title,
    required this.level,
    required this.instruction,
    required this.prompt,
    required this.minimumWords,
    required this.maximumWords,
    required this.outline,
    required this.usefulPhrases,
    required this.selfReview,
  });

  final String id;
  final String title;
  final String level;
  final String instruction;
  final String prompt;
  final int minimumWords;
  final int maximumWords;
  final List<String> outline;
  final List<String> usefulPhrases;
  final List<String> selfReview;

  factory WritingTask.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String? ?? '').trim();
    final title = (json['title'] as String? ?? '').trim();
    final level = (json['level'] as String? ?? '').trim().toUpperCase();
    final instruction = (json['instruction'] as String? ?? '').trim();
    final prompt = (json['prompt'] as String? ?? '').trim();
    final rawMinimumWords = json['minimumWords'];
    final rawMaximumWords = json['maximumWords'];

    List<String> parseStringList(String field, {bool required = false}) {
      final raw = json[field];
      if (raw == null && !required) return const [];
      if (raw is! List) {
        throw FormatException('Writing task $id has invalid $field.');
      }
      final values = <String>[];
      for (final value in raw) {
        if (value is! String || value.trim().isEmpty) {
          throw FormatException('Writing task $id has an empty or invalid $field item.');
        }
        values.add(value.trim());
      }
      if (required && values.isEmpty) {
        throw FormatException('Writing task $id requires $field.');
      }
      return List.unmodifiable(values);
    }

    final outline = parseStringList('outline', required: true);
    final phrases = parseStringList('usefulPhrases');
    final review = parseStringList('selfReview', required: true);
    const supportedLevels = {'A1', 'A2', 'B1', 'B2', 'C1', 'C2'};
    if (id.isEmpty ||
        title.isEmpty ||
        !supportedLevels.contains(level) ||
        instruction.isEmpty ||
        prompt.isEmpty ||
        rawMinimumWords is! int ||
        rawMaximumWords is! int ||
        rawMinimumWords <= 0 ||
        rawMaximumWords < rawMinimumWords ||
        rawMaximumWords > 1000) {
      throw FormatException('Invalid writing task: $id');
    }
    return WritingTask(
      id: id,
      title: title,
      level: level,
      instruction: instruction,
      prompt: prompt,
      minimumWords: rawMinimumWords,
      maximumWords: rawMaximumWords,
      outline: outline,
      usefulPhrases: phrases,
      selfReview: review,
    );
  }
}

class WritingContentRepository {
  const WritingContentRepository();

  Future<List<WritingTask>> loadTasks({String? level}) async {
    final normalizedLevel = (level ?? 'A1').trim().toUpperCase();
    const assetPath = 'assets/data/writing/en_tr_writing.json';
    final source = await rootBundle.loadString(assetPath);
    final decoded = jsonDecode(source) as Map<String, dynamic>;
    final rawTasks = decoded['tasks'];
    if (rawTasks is! List) throw const FormatException('Writing tasks must be a list.');
    final tasks = rawTasks.map((item) => WritingTask.fromJson(item as Map<String, dynamic>));
    return List.unmodifiable(tasks.where((task) => task.level == normalizedLevel));
  }
}
