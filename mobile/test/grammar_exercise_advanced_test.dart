import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/models/grammar_lesson.dart';

void main() {
  test('accepted answer variants are checked case and punctuation insensitively', () {
    final question = GrammarQuestion.fromJson({
      'type': 'fillBlank',
      'prompt': 'Complete the sentence.',
      'expectedAnswer': 'has',
      'acceptedAnswers': ['has got', 'HAS'],
      'explanation': 'Both forms are accepted.',
    });
    expect(question.isCorrectTextAnswer(' HAS! '), isTrue);
    expect(question.isCorrectTextAnswer('has got'), isTrue);
    expect(question.isCorrectTextAnswer('have'), isFalse);
    expect(question.acceptedAnswers, hasLength(2));
  });

  test('word-order exercises retain a selectable token bank', () {
    final question = GrammarQuestion.fromJson({
      'type': 'wordOrder',
      'prompt': 'Build the sentence.',
      'expectedAnswer': 'She has arrived.',
      'wordTokens': ['arrived', 'She', 'has'],
      'explanation': 'Subject, auxiliary, then participle.',
    });
    expect(question.wordTokens, ['arrived', 'She', 'has']);
    expect(question.isCorrectTextAnswer('She has arrived'), isTrue);
  });
}
