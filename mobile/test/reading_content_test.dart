import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/models/reading_content.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads the complete A1 reading pilot catalogue', () async {
    final lessons = await const ReadingContentRepository().loadLessons();
    expect(lessons, hasLength(5));
    expect(lessons.every((lesson) => lesson.level == 'A1'), isTrue);
    expect(lessons.fold<int>(0, (sum, lesson) => sum + lesson.questions.length), 25);
  });

  test('parses a reading lesson and keeps questions immutable', () {
    final lesson = ReadingLesson.fromJson({
      'id': 'a1-routine',
      'title': 'A Routine',
      'level': 'A1',
      'passage': 'I get up early.',
      'questions': [
        {
          'prompt': 'When do I get up?',
          'options': ['Early', 'Late'],
          'correctIndex': 0,
          'explanation': 'The text says early.',
        },
      ],
    });
    expect(lesson.passage, 'I get up early.');
    expect(lesson.questions.single.correctIndex, 0);
    expect(() => lesson.questions.add(lesson.questions.single),
        throwsUnsupportedError);
  });

  test('rejects incomplete reading lessons', () {
    expect(
      () => ReadingLesson.fromJson({
        'id': 'broken',
        'title': 'Broken',
        'level': 'A1',
        'passage': '',
        'questions': [],
      }),
      throwsFormatException,
    );
  });
}
