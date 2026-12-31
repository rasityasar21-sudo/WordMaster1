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
    final level = (json['level'] as String? ?? '').trim();
    final instruction = (json['instruction'] as String? ?? '').trim();
    final prompt = (json['prompt'] as String? ?? '').trim();
    final minimumWords = json['minimumWords'] as int? ?? 0;
    final maximumWords = json['maximumWords'] as int? ?? 0;
    final outline = (json['outline'] as List?)?.cast<String>() ?? const <String>[];
    final phrases = (json['usefulPhrases'] as List?)?.cast<String>() ?? const <String>[];
    final review = (json['selfReview'] as List?)?.cast<String>() ?? const <String>[];
    if (id.isEmpty || title.isEmpty || level.isEmpty || instruction.isEmpty ||
        prompt.isEmpty || minimumWords <= 0 || maximumWords < minimumWords ||
        outline.isEmpty || review.isEmpty) {
      throw FormatException('Invalid writing task: $id');
    }
    return WritingTask(
      id: id,
      title: title,
      level: level,
      instruction: instruction,
      prompt: prompt,
      minimumWords: minimumWords,
      maximumWords: maximumWords,
      outline: List.unmodifiable(outline),
      usefulPhrases: List.unmodifiable(phrases),
      selfReview: List.unmodifiable(review),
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
