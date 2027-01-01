import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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


class _MemoryAssetBundle extends CachingAssetBundle {
  _MemoryAssetBundle(this.assets);

  final Map<String, Uint8List> assets;

  @override
  Future<ByteData> load(String key) async {
    final bytes = assets[key];
    if (bytes == null) throw FlutterError('Asset not found: $key');
    return ByteData.sublistView(bytes);
  }
}

void main() {
  const validator = ListeningContentValidator();

  test('parses listening comprehension skill metadata', () {
    final raw = Map<String, dynamic>.from(
      ((validPack()['exercises'][0] as Map)['questions'] as List).first as Map,
    )..['skill'] = 'mainIdea';
    final parsed = ListeningQuestion.fromJson(raw);
    expect(parsed.skill, ListeningSkill.mainIdea);
    expect(parsed.skill.label, 'Ana fikri anlama');
    raw['skill'] = 'unknown';
    expect(() => ListeningQuestion.fromJson(raw), throwsFormatException);
  });

  test('accepts an approved, complete listening pack', () {
    final result = validator.audit(validPack());
    expect(result.isPublishable, isTrue);
    expect(result.issues, isEmpty);
  });

  test('accepts and parses explicit AI voice direction metadata', () {
    final pack = validPack();
    final exercise = pack['exercises'][0] as Map<String, dynamic>;
    exercise['voice'] = {
      'accent': 'en-GB',
      'speechRate': 'slow',
      'speakers': [
        {'id': 'barista', 'label': 'Barista', 'voiceId': 'en_gb_warm_01'},
        {'id': 'customer', 'label': 'Customer', 'voiceId': 'en_gb_clear_02'},
      ],
    };

    expect(validator.audit(pack).isPublishable, isTrue);
    final parsed = ListeningExercise.fromJson(exercise);
    expect(parsed.accent, 'en-GB');
    expect(parsed.speechRate, 'slow');
    expect(parsed.speakers.map((speaker) => speaker.id),
        ['barista', 'customer']);
    expect(parsed.speakers.first.voiceId, 'en_gb_warm_01');
  });

  test('keeps legacy exercises compatible with default voice settings', () {
    final exercise = ListeningExercise.fromJson(
      validPack()['exercises'][0] as Map<String, dynamic>,
    );

    expect(exercise.accent, 'en-US');
    expect(exercise.speechRate, 'normal');
    expect(exercise.speakers, isEmpty);
  });

  test('rejects unsupported voice settings and duplicate speaker ids', () {
    final pack = validPack();
    final exercise = pack['exercises'][0] as Map<String, dynamic>;
    exercise['voice'] = {
      'accent': 'en-XX',
      'speechRate': 'ultra',
      'speakers': [
        {'id': 'narrator', 'label': 'Narrator', 'voiceId': 'voice_a'},
        {'id': 'narrator', 'label': 'Second narrator', 'voiceId': 'voice_b'},
      ],
    };

    final result = validator.audit(pack);
    expect(result.issues,
        contains('Exercise greetings-01 has an unsupported voice accent.'));
    expect(result.issues,
        contains('Exercise greetings-01 has an unsupported speech rate.'));
    expect(result.issues,
        contains('Exercise greetings-01 has duplicate speaker ids.'));
    expect(
      () => ListeningExercise.fromJson(exercise),
      throwsFormatException,
      reason: 'The model parser must reject unsupported voice metadata too.',
    );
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
  test('rejects unsafe audio paths and unsupported durations', () {
    final pack = validPack();
    final exercise = pack['exercises'][0] as Map<String, dynamic>;
    exercise['audioAsset'] = 'assets/audio/en/a1/../../private.mp3';
    exercise['durationSeconds'] = 900;
    final result = validator.audit(pack);
    expect(
      result.issues,
      contains('Exercise greetings-01 has an unsafe or unsupported audioAsset path.'),
    );
    expect(
      result.issues,
      contains('Exercise greetings-01 has invalid durationSeconds.'),
    );
  });

  test('rejects nested, empty-name and uppercase audio asset paths', () {
    for (final unsafePath in [
      'assets/audio/en/a1/subfolder/voice.mp3',
      'assets/audio/en/a1/.mp3',
      'assets/audio/en/a1/VOICE.MP3',
    ]) {
      final pack = validPack();
      (pack['exercises'][0] as Map<String, dynamic>)['audioAsset'] = unsafePath;
      expect(
        validator.audit(pack).issues,
        contains('Exercise greetings-01 has an unsafe or unsupported audioAsset path.'),
        reason: unsafePath,
      );
    }
  });

  test('loads approved listening content only when bundled audio exists', () async {
    final pack = validPack();
    final packPath = 'assets/data/listening/en_tr_listening_a1.json';
    final audioPath = 'assets/audio/en/a1/greetings_01.mp3';
    final bundle = _MemoryAssetBundle({
      packPath: Uint8List.fromList(utf8.encode(jsonEncode(pack))),
      audioPath: Uint8List.fromList([1, 2, 3, 4]),
    });
    final exercises = await ListeningContentRepository(bundle: bundle)
        .loadExercises(level: ' a1 ');
    expect(exercises, hasLength(1));
    expect(exercises.single.id, 'greetings-01');
    expect(exercises.single.questions, hasLength(1));
    expect(() => exercises.add(exercises.single), throwsUnsupportedError);
  });

  test('does not expose a listening exercise when its audio file is absent', () async {
    final packPath = 'assets/data/listening/en_tr_listening_a1.json';
    final bundle = _MemoryAssetBundle({
      packPath: Uint8List.fromList(utf8.encode(jsonEncode(validPack()))),
    });
    await expectLater(
      ListeningContentRepository(bundle: bundle).loadExercises(level: 'A1'),
      throwsFormatException,
    );
  });

  test('does not load draft content even when its audio file exists', () async {
    final pack = validPack()
      ..['status'] = 'draft'
      ..['reviewRequiredBeforePublication'] = true;
    final packPath = 'assets/data/listening/en_tr_listening_a1.json';
    final audioPath = 'assets/audio/en/a1/greetings_01.mp3';
    final bundle = _MemoryAssetBundle({
      packPath: Uint8List.fromList(utf8.encode(jsonEncode(pack))),
      audioPath: Uint8List.fromList([1]),
    });
    await expectLater(
      ListeningContentRepository(bundle: bundle).loadExercises(level: 'A1'),
      throwsFormatException,
    );
  });

  test('quiz session scores the first pass and retries missed questions once', () {
    final pack = validPack();
    final exercise = ListeningExercise.fromJson(
      pack['exercises'][0] as Map<String, dynamic>,
    );
    final secondQuestion = ListeningQuestion(
      id: 'q2',
      prompt: 'What is the speaker name?',
      options: const [
        ListeningOption(id: 'a', text: 'Alex'),
        ListeningOption(id: 'b', text: 'Sam'),
      ],
      correctOptionId: 'a',
      explanation: 'The speaker says their name is Alex.',
      skill: ListeningSkill.mainIdea,
    );
    final session = ListeningQuizSession(ListeningExercise(
      id: exercise.id,
      title: exercise.title,
      level: exercise.level,
      audioAsset: exercise.audioAsset,
      durationSeconds: exercise.durationSeconds,
      transcript: exercise.transcript,
      questions: [exercise.questions.single, secondQuestion],
    ));

    expect(session.selectOption('unknown'), isFalse);
    expect(session.selectOption('a'), isTrue);
    expect(session.submitAnswer(), isFalse);
    expect(session.correctAnswers, 0);
    expect(session.currentExplanation, isNotEmpty);
    expect(session.selectOption('b'), isFalse);
    expect(session.advance(), isTrue);

    expect(session.currentQuestion.id, 'q2');
    expect(session.selectOption('a'), isTrue);
    expect(session.submitAnswer(), isTrue);
    expect(session.correctAnswers, 1);
    expect(session.advance(), isTrue);

    expect(session.isRetryRound, isTrue);
    expect(session.currentQuestion.id, exercise.questions.single.id);
    expect(session.selectOption('b'), isTrue);
    expect(session.submitAnswer(), isTrue);
    expect(session.correctAnswers, 1,
        reason: 'Retry answers must not inflate first-pass score.');
    final firstPassSkill = session.skillResults.singleWhere(
      (result) => result.skill == ListeningSkill.detail,
    );
    final secondFirstPassSkill = session.skillResults.singleWhere(
      (result) => result.skill == ListeningSkill.mainIdea,
    );
    expect(firstPassSkill.correct, 0,
        reason: 'A retry must not change first-pass skill accuracy.');
    expect(secondFirstPassSkill.correct, 1,
        reason: 'The other question was answered correctly on the first pass.');
    expect(session.advance(), isFalse);
    expect(session.isComplete, isTrue);
    expect(session.accuracyPercent, 50);
    expect(session.advance(), isFalse);
  });


  test('listening quiz snapshot restores answered question and retry state', () {
    final base = ListeningExercise.fromJson(
      validPack()['exercises'][0] as Map<String, dynamic>,
    );
    final secondQuestion = ListeningQuestion(
      id: 'q2',
      prompt: 'What is the speaker name?',
      options: const [
        ListeningOption(id: 'a', text: 'Alex'),
        ListeningOption(id: 'b', text: 'Sam'),
      ],
      correctOptionId: 'a',
      explanation: 'The speaker says their name is Alex.',
      skill: ListeningSkill.mainIdea,
    );
    final exercise = ListeningExercise(
      id: base.id,
      title: base.title,
      level: base.level,
      audioAsset: base.audioAsset,
      durationSeconds: base.durationSeconds,
      transcript: base.transcript,
      questions: [base.questions.single, secondQuestion],
    );
    final original = ListeningQuizSession(exercise);
    original.selectOption('a');
    original.submitAnswer();
    original.advance();
    original.selectOption('a');
    original.submitAnswer();

    final restored = ListeningQuizSession.fromSnapshot(
      exercise,
      original.toSnapshot(),
    );
    expect(restored.currentQuestion.id, 'q2');
    expect(restored.currentIndex, 1);
    expect(restored.selectedOptionId, 'a');
    expect(restored.hasAnswered, isTrue);
    expect(restored.isCurrentAnswerCorrect, isTrue);
    expect(restored.correctAnswers, 1);

    expect(restored.advance(), isTrue);
    expect(restored.isRetryRound, isTrue);
    expect(restored.currentQuestion.id, 'q1');
    restored.selectOption('b');
    restored.submitAnswer();
    expect(restored.correctAnswers, 1,
        reason: 'Restored retry answers must not inflate first-pass score.');
    expect(restored.advance(), isFalse);
    expect(restored.isComplete, isTrue);
  });

  test('rejects a checkpoint for a different lesson or unknown question', () {
    final exercise = ListeningExercise.fromJson(
      validPack()['exercises'][0] as Map<String, dynamic>,
    );
    final snapshot = ListeningQuizSession(exercise).toSnapshot();
    expect(
      () => ListeningQuizSession.fromSnapshot(
        ListeningExercise(
          id: 'different-lesson',
          title: exercise.title,
          level: exercise.level,
          audioAsset: exercise.audioAsset,
          durationSeconds: exercise.durationSeconds,
          transcript: exercise.transcript,
          questions: exercise.questions,
        ),
        snapshot,
      ),
      throwsFormatException,
    );
    final invalid = Map<String, Object?>.from(snapshot)
      ..['questionIds'] = ['missing-question'];
    expect(
      () => ListeningQuizSession.fromSnapshot(exercise, invalid),
      throwsFormatException,
    );
  });

  test('all-correct first pass completes without starting a retry round', () {
    final exercise = ListeningExercise.fromJson(
      validPack()['exercises'][0] as Map<String, dynamic>,
    );
    final session = ListeningQuizSession(exercise);

    expect(session.selectOption('b'), isTrue);
    expect(session.submitAnswer(), isTrue);
    expect(session.correctAnswers, 1);
    expect(session.advance(), isFalse);
    expect(session.isComplete, isTrue);
    expect(session.isRetryRound, isFalse);
    expect(session.accuracyPercent, 100);
  });

  test('a missed question is retried only once and does not inflate score', () {
    final exercise = ListeningExercise.fromJson(
      validPack()['exercises'][0] as Map<String, dynamic>,
    );
    final session = ListeningQuizSession(exercise);

    expect(session.selectOption('a'), isTrue);
    expect(session.submitAnswer(), isFalse);
    expect(session.advance(), isTrue);
    expect(session.isRetryRound, isTrue);
    expect(session.questionCount, 1);

    expect(session.selectOption('a'), isTrue);
    expect(session.submitAnswer(), isFalse);
    expect(session.advance(), isFalse);
    expect(session.isComplete, isTrue);
    expect(session.isRetryRound, isTrue);
    expect(session.correctAnswers, 0);
    expect(session.accuracyPercent, 0);
  });

  test('quiz options and question collections cannot be mutated', () {
    final exercise = ListeningExercise.fromJson(
      validPack()['exercises'][0] as Map<String, dynamic>,
    );
    expect(
      () => exercise.questions.add(exercise.questions.single),
      throwsUnsupportedError,
    );
    expect(
      () => exercise.questions.single.options.add(
        const ListeningOption(id: 'c', text: 'Another option'),
      ),
      throwsUnsupportedError,
    );
  });

  test('quiz cannot submit or advance without a selected answer', () {
    final exercise = ListeningExercise.fromJson(
      validPack()['exercises'][0] as Map<String, dynamic>,
    );
    final session = ListeningQuizSession(exercise);
    expect(session.submitAnswer(), isFalse);
    expect(session.advance(), isFalse);
    expect(session.isComplete, isFalse);
  });

  test('rejects wrongly typed listening model fields with FormatException', () {
    final option = {'id': 'a', 'text': 'Answer'};
    expect(
      () => ListeningOption.fromJson({'id': 7, 'text': 'Answer'}),
      throwsFormatException,
    );
    expect(
      () => ListeningQuestion.fromJson({
        'id': 'q1',
        'prompt': 'Question?',
        'options': [option, 42],
        'correctOptionId': 'a',
        'explanation': 'Because.',
      }),
      throwsFormatException,
    );
    final exercise = Map<String, dynamic>.from(
      validPack()['exercises'][0] as Map,
    );
    exercise['voice'] = 'not-an-object';
    expect(() => ListeningExercise.fromJson(exercise), throwsFormatException);

    exercise['voice'] = null;
    exercise['durationSeconds'] = 42.5;
    expect(() => ListeningExercise.fromJson(exercise), throwsFormatException);
    exercise['durationSeconds'] = 42;
    exercise['transcript'] = 123;
    expect(() => ListeningExercise.fromJson(exercise), throwsFormatException);
  });

  test('rejects invalid voice speaker entries and non-string voice settings', () {
    final exercise = Map<String, dynamic>.from(
      validPack()['exercises'][0] as Map,
    );
    exercise['voice'] = {
      'accent': 123,
      'speakers': [null],
    };
    expect(() => ListeningExercise.fromJson(exercise), throwsFormatException);
    exercise['voice'] = {
      'speakers': [
        {'id': 'narrator', 'label': 'Narrator', 'voiceId': 'voice-1'},
      ],
    };
    final parsed = ListeningExercise.fromJson(exercise);
    expect(parsed.speakers.single.id, 'narrator');
  });

  test('rejects non-string and unsupported listening skill metadata', () {
    final raw = Map<String, dynamic>.from(
      ((validPack()['exercises'][0] as Map)['questions'] as List).first as Map,
    );
    raw['skill'] = 42;
    expect(() => ListeningQuestion.fromJson(raw), throwsFormatException);

    final pack = validPack();
    final exercise = pack['exercises'][0] as Map<String, dynamic>;
    (exercise['questions'] as List).first['skill'] = 'unknown-skill';
    final audit = validator.audit(pack);
    expect(
      audit.issues,
      contains('Question q1 has an unsupported skill.'),
    );
  });

}
