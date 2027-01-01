import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/learning_engine.dart';
import 'package:wordmaster/models/reading_content.dart';

void main() {
  group('Reading lesson exercise evaluation', () {
    test('reading choices use the shared evaluator', () {
      expect(PracticeAnswerEvaluator.choice(selectedIndex: 0, correctIndex: 0), isTrue);
      expect(PracticeAnswerEvaluator.choice(selectedIndex: 1, correctIndex: 0), isFalse);
    });
    test('reading session result exposes a useful summary', () {
      const result = PracticeSessionResult(totalItems: 5, correctAnswers: 4);
      expect(result.incorrectAnswers, 1);
      expect(result.accuracyPercent, 80);
      expect(result.isPerfect, isFalse);
    });
  });

  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads the complete A1 reading pilot catalogue', () async {
    final lessons = await const ReadingContentRepository().loadLessons();
    expect(lessons, hasLength(5));
    expect(lessons.every((lesson) => lesson.level == 'A1'), isTrue);
    expect(lessons.fold<int>(0, (sum, lesson) => sum + lesson.questions.length), 25);
  });
  test('loads A2 reading lessons from the A2 pack', () async {
    final lessons = await const ReadingContentRepository().loadLessons(level: 'A2');
    expect(lessons, hasLength(3));
    expect(lessons.every((lesson) => lesson.level == 'A2'), isTrue);
    expect(lessons.fold<int>(0, (sum, lesson) => sum + lesson.questions.length), 15);
  });
  test('loads B1 reading lessons from the B1 pack', () async {
    final lessons = await const ReadingContentRepository().loadLessons(level: 'B1');
    expect(lessons, hasLength(3));
    expect(lessons.every((lesson) => lesson.level == 'B1'), isTrue);
    expect(lessons.fold<int>(0, (sum, lesson) => sum + lesson.questions.length), 15);
  });
  test('loads B2 reading pack', () async {
    final lessons = await const ReadingContentRepository().loadLessons(level: 'B2');
    expect(lessons, hasLength(2));
    expect(lessons.every((lesson) => lesson.level == 'B2'), isTrue);
  });
  test('loads C1 reading pack', () async {
    final lessons = await const ReadingContentRepository().loadLessons(level: 'C1');
    expect(lessons, hasLength(2));
    expect(lessons.every((lesson) => lesson.level == 'C1'), isTrue);
  });
  test('loads C2 reading pack', () async {
    final lessons = await const ReadingContentRepository().loadLessons(level: 'C2');
    expect(lessons, hasLength(2));
    expect(lessons.every((lesson) => lesson.level == 'C2'), isTrue);
  });
  test('normalizes CEFR level input and rejects unsupported levels', () async {
    final lowercase = await const ReadingContentRepository().loadLessons(level: ' b2 ');
    final unsupported = await const ReadingContentRepository().loadLessons(level: 'D1');
    expect(lowercase, hasLength(2));
    expect(lowercase.every((lesson) => lesson.level == 'B2'), isTrue);
    expect(unsupported, isEmpty);
  });
  test('reading catalogue only returns lessons for the requested level', () async {
    final a1 = await const ReadingContentRepository().loadLessons(level: 'A1');
    final b1 = await const ReadingContentRepository().loadLessons(level: 'B1');
    expect(a1, hasLength(5));
    expect(a1.every((lesson) => lesson.level == 'A1'), isTrue);
    expect(b1, hasLength(3));
    expect(b1.every((lesson) => lesson.level == 'B1'), isTrue);
  });
  test('summarizes first-pass accuracy by reading skill', () {
    const questions = [
      ReadingQuestion(
        prompt: 'Detail?', options: ['A', 'B'], correctIndex: 0,
        explanation: 'Text detail.', skill: ReadingSkill.detail,
      ),
      ReadingQuestion(
        prompt: 'Main idea?', options: ['A', 'B'], correctIndex: 1,
        explanation: 'Central idea.', skill: ReadingSkill.mainIdea,
      ),
      ReadingQuestion(
        prompt: 'Another detail?', options: ['A', 'B'], correctIndex: 1,
        explanation: 'Text detail.', skill: ReadingSkill.detail,
      ),
    ];
    final results = ReadingSkillResult.summarize(
      questions,
      {ReadingSkill.detail: 1, ReadingSkill.mainIdea: 1},
    );
    expect(results, hasLength(2));
    expect(results.first.skill, ReadingSkill.detail);
    expect(results.first.total, 2);
    expect(results.first.correct, 1);
    expect(results.first.accuracyPercent, 50);
    expect(results.last.accuracyPercent, 100);
  });

  test('clamps skill correct counts to available questions', () {
    const questions = [
      ReadingQuestion(
        prompt: 'Detail?', options: ['A', 'B'], correctIndex: 0,
        explanation: 'Text detail.', skill: ReadingSkill.detail,
      ),
    ];
    final result = ReadingSkillResult.summarize(
      questions,
      {ReadingSkill.detail: 8},
    ).single;
    expect(result.correct, 1);
    expect(result.accuracyPercent, 100);
  });

  test('parses a reading lesson and keeps questions immutable', () {
    final lesson = ReadingLesson.fromJson({
      'id': 'a1-routine', 'title': 'A Routine', 'level': 'A1',
      'passage': 'I get up early.',
      'questions': [{
        'prompt': 'When do I get up?', 'options': ['Early', 'Late'],
        'correctIndex': 0, 'explanation': 'The text says early.',
      }],
    });
    expect(lesson.passage, 'I get up early.');
    expect(lesson.questions.single.correctIndex, 0);
    expect(lesson.questions.single.skill, ReadingSkill.detail);
    expect(() => lesson.questions.add(lesson.questions.single), throwsUnsupportedError);
  });
  test('rejects incomplete reading lessons', () {
    expect(() => ReadingLesson.fromJson({
      'id': 'broken', 'title': 'Broken', 'level': 'A1',
      'passage': '', 'questions': [],
    }), throwsFormatException);
  });
  test('rejects unsupported CEFR levels', () {
    expect(() => ReadingLesson.fromJson({
      'id': 'bad-level', 'title': 'Bad level', 'level': 'D1',
      'passage': 'A passage.',
      'questions': [{
        'prompt': 'Question?', 'options': ['A', 'B'],
        'correctIndex': 0, 'explanation': 'Because.',
      }],
    }), throwsFormatException);
  });
  test('rejects exercise types unsupported by the reading screen', () {
    expect(() => ReadingLesson.fromJson({
      'id': 'bad-type', 'title': 'Bad type', 'level': 'A1',
      'passage': 'A passage.',
      'questions': [{
        'type': 'fillBlank', 'prompt': 'Complete: I ___ happy.',
        'expectedAnswer': 'am', 'explanation': 'Use am with I.',
      }],
    }), throwsFormatException);
  });
  test('parses skill categories and rejects unknown values', () {
    final question = ReadingQuestion.fromJson({
      'prompt': 'What is the central idea?',
      'options': ['A', 'B'],
      'correctIndex': 0,
      'explanation': 'The passage focuses on A.',
      'skill': 'mainIdea',
    });
    expect(question.skill, ReadingSkill.mainIdea);
    expect(question.skill.label, 'Ana fikir');
    expect(() => ReadingQuestion.fromJson({
      'prompt': 'What is the central idea?',
      'options': ['A', 'B'],
      'correctIndex': 0,
      'explanation': 'Explanation.',
      'skill': 'unsupported',
    }), throwsFormatException);
  });

  test('rejects duplicate reading lesson IDs in one pack', () {
    final lesson = ReadingLesson.fromJson({
      'id': 'same-id', 'title': 'A Routine', 'level': 'A1',
      'passage': 'I get up early.',
      'questions': [{
        'prompt': 'When do I get up?', 'options': ['Early', 'Late'],
        'correctIndex': 0, 'explanation': 'The text says early.',
      }],
    });
    expect(() => ReadingContentRepository.validateLessons([lesson, lesson]),
        throwsFormatException);
  });
  test('parses and validates the full reading pack before returning lessons', () {
    const source = '''
      {
        "lessons": [
          {
            "id": "a1-one", "title": "One", "level": "A1",
            "passage": "A short passage.",
            "questions": [{
              "prompt": "Question?", "options": ["A", "B"],
              "correctIndex": 0, "explanation": "The passage says A."
            }]
          },
          {
            "id": "a1-two", "title": "Two", "level": "A1",
            "passage": "Another short passage.",
            "questions": [{
              "prompt": "Question?", "options": ["A", "B"],
              "correctIndex": 1, "explanation": "The passage says B."
            }]
          }
        ]
      }
    ''';
    final lessons = ReadingContentRepository.parseLessons(source, level: ' a1 ');
    expect(lessons, hasLength(2));
    expect(lessons.every((lesson) => lesson.level == 'A1'), isTrue);
    expect(() => lessons.add(lessons.first), throwsUnsupportedError);
  });

  test('rejects a lesson whose CEFR level does not match its pack', () {
    const source = '''
      {
        "lessons": [{
          "id": "a2-in-a1-pack", "title": "Wrong level", "level": "A2",
          "passage": "A short passage.",
          "questions": [{
            "prompt": "Question?", "options": ["A", "B"],
            "correctIndex": 0, "explanation": "Explanation."
          }]
        }]
      }
    ''';
    expect(
      () => ReadingContentRepository.parseLessons(source, level: 'A1'),
      throwsFormatException,
    );
  });

  test('rejects malformed reading pack roots and lesson collections', () {
    expect(
      () => ReadingContentRepository.parseLessons('[]', level: 'A1'),
      throwsFormatException,
    );
    expect(
      () => ReadingContentRepository.parseLessons('{"lessons": {}}', level: 'A1'),
      throwsFormatException,
    );
  });

}
