import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/models/writing_content.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads writing tasks for every CEFR level', () async {
    const repository = WritingContentRepository();
    for (final level in ['A1', 'A2', 'B1', 'B2', 'C1', 'C2']) {
      final tasks = await repository.loadTasks(level: level);
      expect(tasks, hasLength(2), reason: 'Expected two $level tasks');
      expect(tasks.every((task) => task.level == level), isTrue);
      expect(tasks.every((task) => task.minimumWords > 0 && task.maximumWords >= task.minimumWords), isTrue);
      expect(tasks.every((task) => task.outline.isNotEmpty && task.selfReview.isNotEmpty), isTrue);
    }
  });

  test('writing task collections and scaffolds are immutable', () async {
    final tasks = await const WritingContentRepository().loadTasks(level: 'A1');
    expect(() => tasks.add(tasks.first), throwsUnsupportedError);
    expect(() => tasks.first.outline.add('extra'), throwsUnsupportedError);
  });

  Map<String, dynamic> validTaskJson() => {
        'id': 'a1-test-task',
        'title': 'A test task',
        'level': 'A1',
        'instruction': 'Write a short paragraph.',
        'prompt': 'Describe your day.',
        'minimumWords': 40,
        'maximumWords': 60,
        'outline': ['Introduce the topic.', 'Give details.'],
        'usefulPhrases': ['First, ...'],
        'selfReview': ['Check your grammar.'],
      };

  test('rejects unsupported levels and invalid word-count boundaries', () {
    for (final changes in [
      {'level': 'D1'},
      {'minimumWords': 0},
      {'maximumWords': 39},
      {'maximumWords': 1001},
      {'minimumWords': 40.5},
    ]) {
      expect(
        () => WritingTask.fromJson({...validTaskJson(), ...changes}),
        throwsFormatException,
        reason: changes.toString(),
      );
    }
  });

  test('rejects blank checklist items and malformed phrase lists', () {
    for (final changes in [
      {'outline': ['   ']},
      {'selfReview': ['']},
      {'usefulPhrases': ['   ']},
      {'outline': 'not a list'},
    ]) {
      expect(
        () => WritingTask.fromJson({...validTaskJson(), ...changes}),
        throwsFormatException,
        reason: changes.toString(),
      );
    }
  });

  test('normalizes the task CEFR level and keeps all text lists immutable', () {
    final task = WritingTask.fromJson({
      ...validTaskJson(),
      'level': ' a1 ',
    });
    expect(task.level, 'A1');
    expect(() => task.usefulPhrases.add('extra'), throwsUnsupportedError);
    expect(() => task.selfReview.add('extra'), throwsUnsupportedError);
  });


  test('rejects malformed task entries and duplicate IDs in a content pack', () {
    const malformedEntry = '{"tasks": [null]}';
    expect(
      () => WritingContentRepository.parseTasks(malformedEntry),
      throwsFormatException,
    );

    final duplicatePack = {
      'tasks': [
        validTaskJson(),
        {...validTaskJson(), 'level': 'A2'},
      ],
    };
    expect(
      () => WritingContentRepository.parseTasks(
        jsonEncode(duplicatePack),
      ),
      throwsFormatException,
    );
  });

  test('rejects a non-object content-pack root and a non-list tasks field', () {
    expect(
      () => WritingContentRepository.parseTasks('[]'),
      throwsFormatException,
    );
    expect(
      () => WritingContentRepository.parseTasks('{"tasks": {}}'),
      throwsFormatException,
    );
  });

  test('normalizes level input and returns no tasks for unsupported levels', () async {
    final tasks = await const WritingContentRepository().loadTasks(level: ' b2 ');
    final unsupported = await const WritingContentRepository().loadTasks(level: 'D1');
    expect(tasks, hasLength(2));
    expect(unsupported, isEmpty);
  });
  test('rejects non-string required writing task fields cleanly', () {
    for (final field in [
      'id',
      'title',
      'level',
      'instruction',
      'prompt',
    ]) {
      expect(
        () => WritingTask.fromJson({...validTaskJson(), field: 42}),
        throwsFormatException,
        reason: 'Field $field must be a string.',
      );
    }
  });

}
