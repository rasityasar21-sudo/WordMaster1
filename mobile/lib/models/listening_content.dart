import 'dart:convert';

import 'package:flutter/services.dart';
import '../data/asset_text.dart';

/// Curated listening content models and validation.

String _requiredListeningString(
  Map<String, dynamic> json,
  String field,
  String context,
) {
  final value = json[field];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('$context requires a non-empty $field string.');
  }
  return value.trim();
}

const supportedListeningLevels = <String>{
  'A1',
  'A2',
  'B1',
  'B2',
  'C1',
  'C2',
};

class ListeningOption {
  const ListeningOption({required this.id, required this.text});

  final String id;
  final String text;

  factory ListeningOption.fromJson(Map<String, dynamic> json) {
    return ListeningOption(
      id: _requiredListeningString(json, 'id', 'Listening option'),
      text: _requiredListeningString(json, 'text', 'Listening option'),
    );
  }
}

enum ListeningSkill {
  detail, mainIdea, inference, vocabularyInContext, speakerIntentAndTone;
  static ListeningSkill parse(Object? value) {
    if (value != null && value is! String) {
      throw const FormatException('Listening skill must be a string.');
    }
    switch ((value as String? ?? 'detail').trim()) {
      case 'detail': return ListeningSkill.detail;
      case 'mainIdea': return ListeningSkill.mainIdea;
      case 'inference': return ListeningSkill.inference;
      case 'vocabularyInContext': return ListeningSkill.vocabularyInContext;
      case 'speakerIntentAndTone': return ListeningSkill.speakerIntentAndTone;
      default: throw FormatException('Unsupported listening skill: $value');
    }
  }
  String get label => switch (this) {
    ListeningSkill.detail => 'Detayları anlama',
    ListeningSkill.mainIdea => 'Ana fikri anlama',
    ListeningSkill.inference => 'Çıkarım yapma',
    ListeningSkill.vocabularyInContext => 'Bağlamdan kelime anlama',
    ListeningSkill.speakerIntentAndTone => 'Konuşmacının amacı ve tutumu',
  };
}

class ListeningQuestion {
  const ListeningQuestion({
    required this.id,
    required this.prompt,
    required this.options,
    required this.correctOptionId,
    required this.explanation,
    this.skill = ListeningSkill.detail,
  });

  final String id;
  final String prompt;
  final List<ListeningOption> options;
  final String correctOptionId;
  final String explanation;
  final ListeningSkill skill;

  factory ListeningQuestion.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'];
    if (rawOptions is! List) {
      throw const FormatException('Question options must be a list.');
    }
    final options = rawOptions.map((item) {
      if (item is! Map) {
        throw const FormatException('Every listening option must be an object.');
      }
      return ListeningOption.fromJson(Map<String, dynamic>.from(item));
    }).toList(growable: false);
    return ListeningQuestion(
      id: _requiredListeningString(json, 'id', 'Listening question'),
      prompt: _requiredListeningString(json, 'prompt', 'Listening question'),
      options: List.unmodifiable(options),
      correctOptionId: _requiredListeningString(
        json, 'correctOptionId', 'Listening question',
      ),
      explanation: _requiredListeningString(
        json, 'explanation', 'Listening question',
      ),
      skill: ListeningSkill.parse(json['skill']),
    );
  }
}

class ListeningSkillResult {
  const ListeningSkillResult({required this.skill, required this.attempts, required this.correct});
  final ListeningSkill skill;
  final int attempts;
  final int correct;

  static List<ListeningSkillResult> summarize(
    Iterable<ListeningQuestion> questions,
    Map<ListeningSkill, int> correctBySkill,
  ) {
    final totals = <ListeningSkill, int>{};
    for (final question in questions) {
      totals.update(question.skill, (count) => count + 1, ifAbsent: () => 1);
    }
    return List.unmodifiable(totals.entries.map((entry) => ListeningSkillResult(
      skill: entry.key,
      attempts: entry.value,
      correct: (correctBySkill[entry.key] ?? 0).clamp(0, entry.value).toInt(),
    )));
  }
}

class ListeningVoiceProfile {
  const ListeningVoiceProfile({
    required this.id,
    required this.label,
    required this.voiceId,
  });

  final String id;
  final String label;
  final String voiceId;

  factory ListeningVoiceProfile.fromJson(Map<String, dynamic> json) {
    return ListeningVoiceProfile(
      id: _requiredListeningString(json, 'id', 'Voice profile'),
      label: _requiredListeningString(json, 'label', 'Voice profile'),
      voiceId: _requiredListeningString(json, 'voiceId', 'Voice profile'),
    );
  }
}

class ListeningExercise {
  const ListeningExercise({
    required this.id,
    required this.title,
    required this.level,
    required this.audioAsset,
    required this.durationSeconds,
    required this.transcript,
    required this.questions,
    this.accent = 'en-US',
    this.speechRate = 'normal',
    this.speakers = const [],
  });

  final String id;
  final String title;
  final String level;
  final String audioAsset;
  final int durationSeconds;
  final String transcript;
  final List<ListeningQuestion> questions;
  final String accent;
  final String speechRate;
  final List<ListeningVoiceProfile> speakers;

  factory ListeningExercise.fromJson(Map<String, dynamic> json) {
    final rawQuestions = json['questions'];
    if (rawQuestions is! List) {
      throw const FormatException('Exercise questions must be a list.');
    }
    final rawVoice = json['voice'];
    if (rawVoice != null && rawVoice is! Map) {
      throw const FormatException('Exercise voice metadata must be an object.');
    }
    final voice = rawVoice == null
        ? const <String, dynamic>{}
        : Map<String, dynamic>.from(rawVoice as Map);
    final rawSpeakers = voice['speakers'];
    if (rawSpeakers != null && rawSpeakers is! List) {
      throw const FormatException('Voice speakers must be a list.');
    }
    final rawDuration = json['durationSeconds'];
    if (rawDuration is! num ||
        !rawDuration.isFinite ||
        rawDuration <= 0 ||
        rawDuration != rawDuration.toInt() ||
        rawDuration > 600) {
      throw const FormatException(
        'Exercise durationSeconds must be an integer from 1 to 600.',
      );
    }
    final questions = rawQuestions.map((item) {
      if (item is! Map) {
        throw const FormatException('Every listening question must be an object.');
      }
      return ListeningQuestion.fromJson(Map<String, dynamic>.from(item));
    }).toList(growable: false);
    final speakers = (rawSpeakers as List? ?? const []).map((item) {
      if (item is! Map) {
        throw const FormatException('Every voice speaker must be an object.');
      }
      return ListeningVoiceProfile.fromJson(Map<String, dynamic>.from(item));
    }).toList(growable: false);
    final rawAccent = voice['accent'];
    final rawSpeechRate = voice['speechRate'];
    if (rawAccent != null && rawAccent is! String) {
      throw const FormatException('Voice accent must be a string.');
    }
    if (rawSpeechRate != null && rawSpeechRate is! String) {
      throw const FormatException('Voice speechRate must be a string.');
    }
    final accent = (rawAccent as String?)?.trim() ?? 'en-US';
    if (!const {'en-US', 'en-GB', 'en-INTL'}.contains(accent)) {
      throw FormatException('Unsupported listening voice accent: $accent');
    }
    final speechRate = (rawSpeechRate as String?)?.trim() ?? 'normal';
    if (!const {'slow', 'normal', 'fast'}.contains(speechRate)) {
      throw FormatException('Unsupported listening speech rate: $speechRate');
    }
    final speakerIds = <String>{};
    for (final speaker in speakers) {
      if (!speakerIds.add(speaker.id)) {
        throw FormatException('Duplicate listening speaker id: ${speaker.id}');
      }
    }
    return ListeningExercise(
      id: _requiredListeningString(json, 'id', 'Listening exercise'),
      title: _requiredListeningString(json, 'title', 'Listening exercise'),
      level: _requiredListeningString(json, 'level', 'Listening exercise'),
      audioAsset: _requiredListeningString(json, 'audioAsset', 'Listening exercise'),
      durationSeconds: rawDuration.toInt(),
      transcript: _requiredListeningString(json, 'transcript', 'Listening exercise'),
      questions: List.unmodifiable(questions),
      accent: accent,
      speechRate: speechRate,
      speakers: List.unmodifiable(speakers),
    );
  }
}

class ListeningContentAudit {
  const ListeningContentAudit(this.issues);

  final List<String> issues;

  bool get isPublishable => issues.isEmpty;
}

class ListeningContentValidator {
  const ListeningContentValidator();

  ListeningContentAudit audit(Map<String, dynamic> pack) {
    final issues = <String>[];
    if (pack['contentId'] is! String ||
        (pack['contentId'] as String).trim().isEmpty) {
      issues.add('contentId is required.');
    }
    if (pack['status'] != 'approved') {
      issues.add('Listening content must be approved.');
    }
    if (pack['reviewRequiredBeforePublication'] != false) {
      issues.add('Expert review must be completed before publication.');
    }
    final level = pack['level'];
    if (level is! String || !supportedListeningLevels.contains(level)) {
      issues.add('A supported CEFR level is required.');
    }
    final rawExercises = pack['exercises'];
    if (rawExercises is! List || rawExercises.isEmpty) {
      issues.add('At least one listening exercise is required.');
      return ListeningContentAudit(List.unmodifiable(issues));
    }

    final exerciseIds = <String>{};
    for (var i = 0; i < rawExercises.length; i++) {
      final raw = rawExercises[i];
      if (raw is! Map) {
        issues.add('Exercise at index $i must be an object.');
        continue;
      }
      final id = raw['id'];
      if (id is! String || id.trim().isEmpty) {
        issues.add('Exercise at index $i has no valid id.');
      } else if (!exerciseIds.add(id.trim())) {
        issues.add('Duplicate exercise id: ${id.trim()}.');
      }
      for (final field in ['title', 'audioAsset', 'transcript']) {
        final value = raw[field];
        if (value is! String || value.trim().isEmpty) {
          issues.add('Exercise ${id ?? i} requires $field.');
        }
      }
      if (raw['level'] != level) {
        issues.add('Exercise ${id ?? i} level must match pack level.');
      }
      final audioAsset = raw['audioAsset'];
      final safeAudioPath = audioAsset is String &&
          level is String &&
          RegExp(
            '^assets/audio/en/' + level.toLowerCase() +
                r'/[a-z0-9][a-z0-9_-]*\.(mp3|m4a|wav)$',
          ).hasMatch(audioAsset);
      if (audioAsset is String && audioAsset.isNotEmpty && !safeAudioPath) {
        issues.add('Exercise ${id ?? i} has an unsafe or unsupported audioAsset path.');
      }
      final duration = raw['durationSeconds'];
      if (duration is! num ||
          !duration.isFinite ||
          duration <= 0 ||
          duration > 600 ||
          duration != duration.toInt()) {
        issues.add('Exercise ${id ?? i} has invalid durationSeconds.');
      }
      final voice = raw['voice'];
      if (voice != null) {
        if (voice is! Map) {
          issues.add('Exercise ${id ?? i} voice metadata must be an object.');
        } else {
          final accent = voice['accent'];
          if (accent != null && !const {'en-US', 'en-GB', 'en-INTL'}.contains(accent)) {
            issues.add('Exercise ${id ?? i} has an unsupported voice accent.');
          }
          final speechRate = voice['speechRate'];
          if (speechRate != null && !const {'slow', 'normal', 'fast'}.contains(speechRate)) {
            issues.add('Exercise ${id ?? i} has an unsupported speech rate.');
          }
          final speakers = voice['speakers'];
          if (speakers != null && speakers is! List) {
            issues.add('Exercise ${id ?? i} voice speakers must be a list.');
          } else if (speakers is List) {
            final speakerIds = <String>{};
            for (final speaker in speakers) {
              if (speaker is! Map ||
                  speaker['id'] is! String ||
                  (speaker['id'] as String).trim().isEmpty ||
                  speaker['label'] is! String ||
                  (speaker['label'] as String).trim().isEmpty ||
                  speaker['voiceId'] is! String ||
                  (speaker['voiceId'] as String).trim().isEmpty) {
                issues.add('Exercise ${id ?? i} has an incomplete voice speaker profile.');
                continue;
              }
              if (!speakerIds.add((speaker['id'] as String).trim())) {
                issues.add('Exercise ${id ?? i} has duplicate speaker ids.');
              }
            }
          }
        }
      }
      final questions = raw['questions'];
      if (questions is! List || questions.isEmpty) {
        issues.add('Exercise ${id ?? i} needs at least one question.');
        continue;
      }
      final questionIds = <String>{};
      for (var q = 0; q < questions.length; q++) {
        final question = questions[q];
        if (question is! Map) {
          issues.add('Question $q in exercise ${id ?? i} must be an object.');
          continue;
        }
        final questionId = question['id'];
        if (questionId is! String || questionId.trim().isEmpty) {
          issues.add('Question $q in exercise ${id ?? i} needs an id.');
        } else if (!questionIds.add(questionId.trim())) {
          issues.add('Duplicate question id: ${questionId.trim()}.');
        }
        final skill = question['skill'];
        if (skill != null &&
            (skill is! String ||
                !const {
                  'detail',
                  'mainIdea',
                  'inference',
                  'vocabularyInContext',
                  'speakerIntentAndTone',
                }.contains(skill))) {
          issues.add('Question ${questionId ?? q} has an unsupported skill.');
        }
        for (final field in ['prompt', 'explanation', 'correctOptionId']) {
          final value = question[field];
          if (value is! String || value.trim().isEmpty) {
            issues.add('Question ${questionId ?? q} requires $field.');
          }
        }
        final options = question['options'];
        if (options is! List || options.length < 2) {
          issues.add('Question ${questionId ?? q} needs at least two options.');
          continue;
        }
        final optionIds = <String>{};
        for (final option in options) {
          if (option is! Map) {
            issues.add('Question ${questionId ?? q} has an invalid option.');
            continue;
          }
          final optionId = option['id'];
          final text = option['text'];
          if (optionId is! String ||
              optionId.trim().isEmpty ||
              text is! String ||
              text.trim().isEmpty) {
            issues.add('Question ${questionId ?? q} has an incomplete option.');
          } else if (!optionIds.add(optionId.trim())) {
            issues.add('Question ${questionId ?? q} has duplicate option ids.');
          }
        }
        if (question['correctOptionId'] is String &&
            !optionIds.contains(question['correctOptionId'])) {
          issues.add('Question ${questionId ?? q} references a missing answer.');
        }
      }
    }
    return ListeningContentAudit(List.unmodifiable(issues));
  }
}


/// Loads only expert-approved listening packs with audio assets bundled locally.
class ListeningContentRepository {
  ListeningContentRepository({AssetBundle? bundle})
      : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  static const _validator = ListeningContentValidator();
  static const Map<String, String> _assetPaths = {
    'A1': 'assets/data/listening/en_tr_listening_a1.json',
    'A2': 'assets/data/listening/en_tr_listening_a2.json',
    'B1': 'assets/data/listening/en_tr_listening_b1.json',
    'B2': 'assets/data/listening/en_tr_listening_b2.json',
    'C1': 'assets/data/listening/en_tr_listening_c1.json',
    'C2': 'assets/data/listening/en_tr_listening_c2.json',
  };

  Future<List<ListeningExercise>> loadExercises({String? level}) async {
    final normalizedLevel = (level ?? 'A1').trim().toUpperCase();
    final path = _assetPaths[normalizedLevel];
    if (path == null) return const [];

    final source = await loadAssetText(path, bundle: _bundle);
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Listening pack must be a JSON object.');
    }
    final audit = _validator.audit(decoded);
    if (!audit.isPublishable) {
      throw FormatException(
        'Listening pack is not publishable: ${audit.issues.join(' ')}',
      );
    }
    if (decoded['level'] != normalizedLevel) {
      throw const FormatException('Listening pack level does not match request.');
    }

    final rawExercises = decoded['exercises'] as List;
    final exercises = rawExercises.map((raw) async {
      final exercise = ListeningExercise.fromJson(
        Map<String, dynamic>.from(raw as Map),
      );
      try {
        final audio = await _bundle.load(exercise.audioAsset);
        if (audio.lengthInBytes == 0) {
          throw FormatException('Audio asset is empty: ${exercise.audioAsset}');
        }
      } catch (_) {
        throw FormatException('Audio asset is missing or empty: ${exercise.audioAsset}');
      }
      return exercise;
    }).toList(growable: false);

    final loaded = await Future.wait(exercises);
    return List.unmodifiable(loaded);
  }
}


/// Deterministic quiz state for a listening exercise, including one retry round.
class ListeningQuizSession {
  ListeningQuizSession(this.exercise)
      : _originalQuestions = List.unmodifiable(exercise.questions),
        _questions = List.of(exercise.questions) {
    if (exercise.questions.isEmpty) {
      throw ArgumentError.value(exercise.questions, 'exercise.questions',
          'A listening session needs at least one question.');
    }
  }

  static const int snapshotVersion = 1;

  final ListeningExercise exercise;
  final List<ListeningQuestion> _originalQuestions;
  List<ListeningQuestion> _questions;
  final List<ListeningQuestion> _incorrectQuestions = [];
  final Set<String> _incorrectQuestionIds = {};
  int _index = 0;
  String? _selectedOptionId;
  bool _answered = false;
  bool _retryRound = false;
  bool _complete = false;
  int _firstPassCorrect = 0;
  final Map<ListeningSkill, int> _correctBySkill = {};

  List<ListeningSkillResult> get skillResults =>
      ListeningSkillResult.summarize(_originalQuestions, _correctBySkill);

  ListeningQuestion get currentQuestion => _questions[_index];
  int get currentIndex => _index;
  int get questionCount => _questions.length;
  int get originalQuestionCount => _originalQuestions.length;
  String? get selectedOptionId => _selectedOptionId;
  bool get hasAnswered => _answered;
  bool get isRetryRound => _retryRound;
  bool get isComplete => _complete;
  int get correctAnswers => _firstPassCorrect;
  int get accuracyPercent => originalQuestionCount == 0
      ? 0
      : (_firstPassCorrect * 100 / originalQuestionCount).round();
  bool get isCurrentAnswerCorrect =>
      _answered && _selectedOptionId == currentQuestion.correctOptionId;
  String get currentExplanation => _answered ? currentQuestion.explanation : '';

  /// A versioned, content-ID-based checkpoint. It deliberately stores no
  /// lesson text, so a checkpoint cannot overwrite updated lesson content.
  Map<String, Object?> toSnapshot() => {
        'version': snapshotVersion,
        'exerciseId': exercise.id,
        'questionIds': _questions.map((question) => question.id).toList(),
        'incorrectQuestionIds': _incorrectQuestionIds.toList()..sort(),
        'index': _index,
        'selectedOptionId': _selectedOptionId,
        'answered': _answered,
        'retryRound': _retryRound,
        'complete': _complete,
        'firstPassCorrect': _firstPassCorrect,
        'correctBySkill': {
          for (final entry in _correctBySkill.entries)
            entry.key.name: entry.value,
        },
      };

  factory ListeningQuizSession.fromSnapshot(
    ListeningExercise exercise,
    Object? rawSnapshot,
  ) {
    if (rawSnapshot is! Map) {
      throw const FormatException('Listening checkpoint must be an object.');
    }
    final snapshot = Map<String, dynamic>.from(rawSnapshot);
    if (snapshot['version'] != snapshotVersion ||
        snapshot['exerciseId'] != exercise.id) {
      throw const FormatException('Listening checkpoint does not match this lesson.');
    }

    List<String> readIds(String key) {
      final raw = snapshot[key];
      if (raw is! List || raw.any((item) => item is! String || item.isEmpty)) {
        throw FormatException('Invalid listening checkpoint field: $key.');
      }
      final ids = raw.cast<String>();
      if (ids.toSet().length != ids.length) {
        throw FormatException('Duplicate IDs in listening checkpoint: $key.');
      }
      return List<String>.unmodifiable(ids);
    }

    final originalById = {
      for (final question in exercise.questions) question.id: question,
    };
    final questionIds = readIds('questionIds');
    final incorrectIds = readIds('incorrectQuestionIds');
    if (questionIds.isEmpty ||
        questionIds.any((id) => !originalById.containsKey(id)) ||
        incorrectIds.any((id) => !originalById.containsKey(id))) {
      throw const FormatException('Listening checkpoint contains unknown questions.');
    }
    final index = snapshot['index'];
    final firstPassCorrect = snapshot['firstPassCorrect'];
    final answered = snapshot['answered'];
    final retryRound = snapshot['retryRound'];
    final complete = snapshot['complete'];
    if (index is! int || index < 0 || index >= questionIds.length ||
        firstPassCorrect is! int ||
        firstPassCorrect < 0 ||
        firstPassCorrect > exercise.questions.length ||
        answered is! bool || retryRound is! bool || complete is! bool) {
      throw const FormatException('Invalid listening checkpoint progress.');
    }
    final originalIds = exercise.questions.map((question) => question.id).toList();
    if ((!retryRound &&
            (questionIds.length != originalIds.length ||
                List.generate(originalIds.length, (i) => questionIds[i])
                    .asMap()
                    .entries
                    .any((entry) => entry.value != originalIds[entry.key]))) ||
        (retryRound &&
            (questionIds.length != incorrectIds.length ||
                questionIds.toSet().difference(incorrectIds.toSet()).isNotEmpty ||
                incorrectIds.toSet().difference(questionIds.toSet()).isNotEmpty))) {
      throw const FormatException('Listening checkpoint question order is inconsistent.');
    }
    final selected = snapshot['selectedOptionId'];
    if (selected != null && selected is! String) {
      throw const FormatException('Invalid selected listening option.');
    }
    final current = originalById[questionIds[index]]!;
    if ((answered && (selected == null ||
            !current.options.any((option) => option.id == selected))) ||
        (!answered && selected != null) ||
        (retryRound && questionIds.any((id) => !incorrectIds.contains(id)))) {
      throw const FormatException('Inconsistent listening checkpoint answer state.');
    }

    final rawSkillCounts = snapshot['correctBySkill'];
    if (rawSkillCounts is! Map) {
      throw const FormatException('Invalid listening skill checkpoint.');
    }
    final session = ListeningQuizSession(exercise)
      .._questions = List.unmodifiable(
        questionIds.map((id) => originalById[id]!),
      )
      .._index = index
      .._selectedOptionId = selected as String?
      .._answered = answered
      .._retryRound = retryRound
      .._complete = complete
      .._firstPassCorrect = firstPassCorrect
      .._incorrectQuestionIds.addAll(incorrectIds);
    if (!retryRound) {
      session._incorrectQuestions.addAll(
        incorrectIds.map((id) => originalById[id]!),
      );
    }
    var restoredSkillCorrect = 0;
    for (final entry in rawSkillCounts.entries) {
      if (entry.key is! String || entry.value is! int || (entry.value as int) < 0) {
        throw const FormatException('Invalid listening skill result.');
      }
      final skill = ListeningSkill.parse(entry.key);
      final maxForSkill = exercise.questions
          .where((question) => question.skill == skill)
          .length;
      if ((entry.value as int) > maxForSkill) {
        throw const FormatException('Listening skill result exceeds question count.');
      }
      restoredSkillCorrect += entry.value as int;
      session._correctBySkill[skill] = entry.value as int;
    }
    if (restoredSkillCorrect != firstPassCorrect) {
      throw const FormatException('Listening skill totals do not match the first-pass score.');
    }
    return session;
  }

  bool selectOption(String optionId) {
    if (_complete ||
        _answered ||
        !currentQuestion.options.any((option) => option.id == optionId)) {
      return false;
    }
    _selectedOptionId = optionId;
    return true;
  }

  bool submitAnswer() {
    if (_complete || _answered || _selectedOptionId == null) return false;
    _answered = true;
    final correct = _selectedOptionId == currentQuestion.correctOptionId;
    if (!_retryRound) {
      if (correct) {
        _firstPassCorrect++;
        _correctBySkill.update(currentQuestion.skill, (count) => count + 1, ifAbsent: () => 1);
      } else if (_incorrectQuestionIds.add(currentQuestion.id)) {
        _incorrectQuestions.add(currentQuestion);
      }
    }
    return correct;
  }

  /// Advances to the next question, starts one retry round, or completes.
  bool advance() {
    if (_complete || !_answered) return false;
    if (_index + 1 < _questions.length) {
      _index++;
      _selectedOptionId = null;
      _answered = false;
      return true;
    }
    if (!_retryRound && _incorrectQuestions.isNotEmpty) {
      _questions = List.of(_incorrectQuestions);
      _incorrectQuestions.clear();
      _index = 0;
      _selectedOptionId = null;
      _answered = false;
      _retryRound = true;
      return true;
    }
    _complete = true;
    return false;
  }
}
