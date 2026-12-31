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

  test('normalizes level input and returns no tasks for unsupported levels', () async {
    final tasks = await const WritingContentRepository().loadTasks(level: ' b2 ');
    final unsupported = await const WritingContentRepository().loadTasks(level: 'D1');
    expect(tasks, hasLength(2));
    expect(unsupported, isEmpty);
  });
}
