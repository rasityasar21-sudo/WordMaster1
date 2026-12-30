import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/models/listening_content.dart';

Map<String, dynamic> validPack() => {
      'contentId': 'en-tr-a1-listening-01',
      'status': 'approved',
      'reviewRequiredBeforePublication': false,
      'level': 'A1',
      'exercises': [
        {
          'id': 'greetings-01',
          'title': 'Meeting someone',
          'level': 'A1',
          'audioAsset': 'assets/audio/en/a1/greetings_01.mp3',
          'durationSeconds': 42,
          'transcript': 'Hello. My name is Alex.',
          'questions': [
            {
              'id': 'q1',
              'prompt': 'What is the speaker doing?',
              'correctOptionId': 'b',
              'explanation': 'The speaker introduces themself.',
              'options': [
                {'id': 'a', 'text': 'Saying goodbye'},
                {'id': 'b', 'text': 'Introducing themself'},
              ],
            },
          ],
        },
      ],
    };

void main() {
  const validator = ListeningContentValidator();

  test('accepts an approved, complete listening pack', () {
    final result = validator.audit(validPack());
    expect(result.isPublishable, isTrue);
    expect(result.issues, isEmpty);
  });

  test('rejects content that has not passed editorial review', () {
    final pack = validPack()
      ..['status'] = 'draft'
      ..['reviewRequiredBeforePublication'] = true;
    final result = validator.audit(pack);
    expect(result.isPublishable, isFalse);
    expect(result.issues, contains('Listening content must be approved.'));
    expect(
      result.issues,
      contains('Expert review must be completed before publication.'),
    );
  });

  test('rejects unsupported CEFR level and mismatched exercise level', () {
    final pack = validPack()..['level'] = 'C3';
    final result = validator.audit(pack);
    expect(result.issues, contains('A supported CEFR level is required.'));
    expect(
      result.issues,
      contains('Exercise greetings-01 level must match pack level.'),
    );
  });

  test('rejects duplicate ids and missing correct answer option', () {
    final pack = validPack();
    final exercise = pack['exercises'][0] as Map<String, dynamic>;
    exercise['questions'] = [
      {
        'id': 'q1',
        'prompt': 'Question one',
        'correctOptionId': 'missing',
        'explanation': 'Explanation',
        'options': [
          {'id': 'a', 'text': 'First'},
          {'id': 'a', 'text': 'Second'},
        ],
      },
      {
        'id': 'q1',
        'prompt': 'Question two',
        'correctOptionId': 'b',
        'explanation': 'Explanation',
        'options': [
          {'id': 'a', 'text': 'First'},
          {'id': 'b', 'text': 'Second'},
        ],
      },
    ];
    final result = validator.audit(pack);
    expect(result.issues, contains('Duplicate question id: q1.'));
    expect(result.issues, contains('Question q1 has duplicate option ids.'));
    expect(result.issues, contains('Question q1 references a missing answer.'));
  });

  test('rejects empty audio, transcript, duration and questions', () {
    final pack = validPack();
    final exercise = pack['exercises'][0] as Map<String, dynamic>;
    exercise['audioAsset'] = '';
    exercise['transcript'] = '';
    exercise['durationSeconds'] = 0;
    exercise['questions'] = [];
    final result = validator.audit(pack);
    expect(result.isPublishable, isFalse);
    expect(result.issues, contains('Exercise greetings-01 requires audioAsset.'));
    expect(result.issues, contains('Exercise greetings-01 requires transcript.'));
    expect(result.issues, contains('Exercise greetings-01 has invalid durationSeconds.'));
    expect(result.issues, contains('Exercise greetings-01 needs at least one question.'));
  });
}
