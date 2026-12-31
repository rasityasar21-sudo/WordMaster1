import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/models/speaking_content.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every CEFR speaking prompt has a model answer and three useful tips', () async {
    for (final level in ['A1', 'A2', 'B1', 'B2', 'C1', 'C2']) {
      final prompts =
          await const SpeakingContentRepository().loadPrompts(level: level);
      expect(prompts, isNotEmpty, reason: 'Missing $level prompts');
      for (final prompt in prompts) {
        expect(prompt.sampleAnswer, isNotNull, reason: prompt.id);
        expect(prompt.sampleAnswer!.trim().split(' ').where((word) => word.isNotEmpty).length,
            greaterThanOrEqualTo(25), reason: prompt.id);
        expect(prompt.answerTips, hasLength(greaterThanOrEqualTo(3)),
            reason: prompt.id);
        expect(prompt.questions.length, greaterThanOrEqualTo(3),
            reason: prompt.id);
        expect(prompt.usefulPhrases.length, greaterThanOrEqualTo(3),
            reason: prompt.id);
      }
    }
  });

  test('loads the A1 speaking practice catalogue', () async {
    final prompts = await const SpeakingContentRepository().loadPrompts();
    expect(prompts, hasLength(5));
    expect(prompts.every((prompt) => prompt.level == 'A1'), isTrue);
    expect(prompts.every((prompt) => prompt.questions.length >= 3), isTrue);
  });

  test('loads A2 speaking prompts from the A2 pack', () async {
    final prompts = await const SpeakingContentRepository().loadPrompts(level: 'A2');
    expect(prompts, hasLength(3));
    expect(prompts.every((prompt) => prompt.level == 'A2'), isTrue);
  });

  test('loads B1 speaking prompts from the B1 pack', () async {
    final prompts = await const SpeakingContentRepository().loadPrompts(level: 'B1');
    expect(prompts, hasLength(3));
    expect(prompts.every((prompt) => prompt.level == 'B1'), isTrue);
  });

  test('loads B2 speaking pack', () async {
    final prompts = await const SpeakingContentRepository().loadPrompts(level: 'B2');
    expect(prompts, hasLength(2));
    expect(prompts.every((prompt) => prompt.level == 'B2'), isTrue);
  });

  test('loads C1 speaking pack', () async {
    final prompts = await const SpeakingContentRepository().loadPrompts(level: 'C1');
    expect(prompts, hasLength(2));
    expect(prompts.every((prompt) => prompt.level == 'C1'), isTrue);
  });

  test('loads C2 speaking pack', () async {
    final prompts = await const SpeakingContentRepository().loadPrompts(level: 'C2');
    expect(prompts, hasLength(2));
    expect(prompts.every((prompt) => prompt.level == 'C2'), isTrue);
  });

  test('normalizes CEFR level input and rejects unsupported levels', () async {
    final lowercase = await const SpeakingContentRepository().loadPrompts(level: ' c2 ');
    final unsupported = await const SpeakingContentRepository().loadPrompts(level: 'D1');
    expect(lowercase, hasLength(2));
    expect(lowercase.every((prompt) => prompt.level == 'C2'), isTrue);
    expect(unsupported, isEmpty);
  });

  test('filters speaking prompts by the requested CEFR level', () async {
    final a1 = await const SpeakingContentRepository().loadPrompts(level: 'A1');
    final b1 = await const SpeakingContentRepository().loadPrompts(level: 'B1');
    expect(a1, hasLength(5));
    expect(a1.every((prompt) => prompt.level == 'A1'), isTrue);
    expect(b1, hasLength(3));
    expect(b1.every((prompt) => prompt.level == 'B1'), isTrue);
  });

  test('parses prompt content and keeps lists immutable', () {
    final prompt = SpeakingPrompt.fromJson({
      'id': 'a1-intro',
      'title': 'Introduce Yourself',
      'level': 'A1',
      'instruction': 'Speak in simple sentences.',
      'questions': ['What is your name?'],
      'usefulPhrases': ['My name is ...'],
      'sampleAnswer': 'Hello, my name is Alex.',
      'answerTips': ['Use a greeting.', 'Give one detail.'],
    });
    expect(prompt.questions.single, 'What is your name?');
    expect(prompt.sampleAnswer, 'Hello, my name is Alex.');
    expect(prompt.answerTips, hasLength(2));
    expect(() => prompt.answerTips.add('More'), throwsUnsupportedError);
    expect(() => prompt.questions.add('Another question'),
        throwsUnsupportedError);
  });

  test('rejects blank sample answers and malformed answer tips', () {
    final base = {
      'id': 'sample-test',
      'title': 'Sample',
      'level': 'A1',
      'instruction': 'Speak.',
      'questions': ['What do you like?'],
      'usefulPhrases': [],
    };
    expect(
      () => SpeakingPrompt.fromJson({...base, 'sampleAnswer': '  '}),
      throwsFormatException,
    );
    expect(
      () => SpeakingPrompt.fromJson({...base, 'answerTips': ['  ']}),
      throwsFormatException,
    );
  });

  test('rejects unsupported CEFR levels', () {
    expect(
      () => SpeakingPrompt.fromJson({
        'id': 'bad-level',
        'title': 'Bad level',
        'level': 'D1',
        'instruction': 'Speak.',
        'questions': ['Say something.'],
        'usefulPhrases': [],
      }),
      throwsFormatException,
    );
  });

  test('rejects blank and non-string questions or phrases', () {
    for (final questions in [
      ['   '],
      [42],
    ]) {
      expect(
        () => SpeakingPrompt.fromJson({
          'id': 'bad-question',
          'title': 'Bad question',
          'level': 'A1',
          'instruction': 'Speak.',
          'questions': questions,
          'usefulPhrases': [],
        }),
        throwsFormatException,
      );
    }
    expect(
      () => SpeakingPrompt.fromJson({
        'id': 'bad-phrase',
        'title': 'Bad phrase',
        'level': 'A1',
        'instruction': 'Speak.',
        'questions': ['Say something.'],
        'usefulPhrases': ['  '],
      }),
      throwsFormatException,
    );
  });

  test('rejects incomplete speaking prompts', () {
    expect(
      () => SpeakingPrompt.fromJson({
        'id': 'broken',
        'title': 'Broken',
        'level': 'A1',
        'instruction': '',
        'questions': [],
        'usefulPhrases': [],
      }),
      throwsFormatException,
    );
  });
}
