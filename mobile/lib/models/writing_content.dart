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
    String readRequiredString(String field) {
      final value = json[field];
      if (value is! String) {
        throw FormatException('Writing task has an invalid $field value.');
      }
      return value.trim();
    }

    final id = readRequiredString('id');
    final title = readRequiredString('title');
    final level = readRequiredString('level').toUpperCase();
    final instruction = readRequiredString('instruction');
    final prompt = readRequiredString('prompt');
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
    const assetPath = 'assets/data/writing/en_tr_writing.json';
    final source = await rootBundle.loadString(assetPath);
    return parseTasks(source, level: level);
  }

  /// Parses and validates the complete content pack before filtering by level.
  ///
  /// Keeping validation independent from [rootBundle] makes malformed-pack
  /// and duplicate-ID behaviour straightforward to test.
  static List<WritingTask> parseTasks(String source, {String? level}) {
    final normalizedLevel = (level ?? 'A1').trim().toUpperCase();
    const supportedLevels = {'A1', 'A2', 'B1', 'B2', 'C1', 'C2'};
    if (!supportedLevels.contains(normalizedLevel)) {
      return const [];
    }

    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Writing content root must be an object.');
    }
    final rawTasks = decoded['tasks'];
    if (rawTasks is! List) {
      throw const FormatException('Writing tasks must be a list.');
    }

    final tasks = <WritingTask>[];
    final ids = <String>{};
    for (final item in rawTasks) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Every writing task must be an object.');
      }
      final task = WritingTask.fromJson(item);
      if (!ids.add(task.id)) {
        throw FormatException('Duplicate writing task id: ${task.id}');
      }
      tasks.add(task);
    }
    return List.unmodifiable(
      tasks.where((task) => task.level == normalizedLevel),
    );
  }
}
