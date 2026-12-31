import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/models/grammar_lesson.dart';

void main() {
  test('legacy grammar question JSON remains multiple choice', () {
    final question = GrammarQuestion.fromJson({
      'prompt': 'She ___ to school.',
      'options': ['go', 'goes'],
      'correctIndex': 1,
      'explanation': 'Third-person singular uses -s.',
    });
    expect(question.type, GrammarExerciseType.multipleChoice);
    expect(question.expectedAnswer, isNull);
  });

  test('fill blank parses and checks normalized text answers', () {
    final question = GrammarQuestion.fromJson({
      'type': 'fill_blank',
      'prompt': 'She ___ already finished.',
      'answer': 'has',
      'explanation': 'Use has with she.',
    });
    expect(question.type, GrammarExerciseType.fillBlank);
    expect(question.isCorrectTextAnswer(' HAS '), isTrue);
    expect(question.isCorrectTextAnswer('have'), isFalse);
  });

  test('word order and sentence correction parse expected answers', () {
    final ordered = GrammarQuestion.fromJson({
      'exerciseType': 'wordOrder',
      'prompt': 'Put the words in the correct order.',
      'expectedAnswer': 'She has never been there.',
      'explanation': 'Adverbs of frequency go after the auxiliary.',
    });
    final corrected = GrammarQuestion.fromJson({
      'exerciseType': 'sentence_correction',
      'prompt': 'Correct the sentence.',
      'expectedAnswer': 'He does not like coffee.',
      'explanation': 'Use does not with he.',
    });
    expect(ordered.type, GrammarExerciseType.wordOrder);
    expect(ordered.isCorrectTextAnswer('She has never been there'), isTrue);
    expect(corrected.type, GrammarExerciseType.sentenceCorrection);
  });

  test('text exercises require an expected answer', () {
    expect(
      () => GrammarQuestion.fromJson({
        'type': 'fillBlank',
        'prompt': 'Complete the sentence.',
        'explanation': 'An answer is required.',
      }),
      throwsFormatException,
    );
  });

  test('unknown grammar exercise types are rejected', () {
    expect(
      () => GrammarQuestion.fromJson({
        'type': 'dragAndDrop',
        'prompt': 'Arrange the words.',
        'expectedAnswer': 'Hello world.',
        'explanation': 'Follow the sentence order.',
      }),
      throwsFormatException,
    );
  });
}
