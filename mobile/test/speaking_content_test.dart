import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/models/speaking_content.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads the A1 speaking practice catalogue', () async {
    final prompts = await const SpeakingContentRepository().loadPrompts();
    expect(prompts, hasLength(5));
    expect(prompts.every((prompt) => prompt.level == 'A1'), isTrue);
    expect(prompts.every((prompt) => prompt.questions.length >= 3), isTrue);
  });

  test('parses prompt content and keeps lists immutable', () {
    final prompt = SpeakingPrompt.fromJson({
      'id': 'a1-intro',
      'title': 'Introduce Yourself',
      'level': 'A1',
      'instruction': 'Speak in simple sentences.',
      'questions': ['What is your name?'],
      'usefulPhrases': ['My name is ...'],
    });
    expect(prompt.questions.single, 'What is your name?');
    expect(() => prompt.questions.add('Another question'),
        throwsUnsupportedError);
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
