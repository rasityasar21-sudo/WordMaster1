class GrammarLesson {
  const GrammarLesson({
    required this.id,
    required this.title,
    required this.level,
    required this.status,
    required this.reviewRequiredBeforePublication,
    required this.explanation,
    required this.examples,
    required this.questions,
    this.prerequisiteIds = const [],
  });

  final String id;
  final String title;
  final String level;
  final String status;
  final bool reviewRequiredBeforePublication;
  final String explanation;
  final List<String> examples;
  final List<GrammarQuestion> questions;
  final List<String> prerequisiteIds;

  factory GrammarLesson.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String? ?? '').trim();
    final title = (json['title'] as String? ?? '').trim();
    final level = (json['level'] as String? ?? '').trim();
    final explanation = (json['explanation'] as String? ?? '').trim();
    final examples = (json['examples'] as List<dynamic>? ?? const [])
        .map((item) => (item as String).trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
    final prerequisiteIds =
        (json['prerequisiteIds'] as List<dynamic>? ?? const [])
            .map((item) => (item as String).trim())
            .toList(growable: false);
    final questions = (json['questions'] as List<dynamic>? ?? const [])
        .map((item) => GrammarQuestion.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);

    if (id.isEmpty ||
        title.isEmpty ||
        level.isEmpty ||
        explanation.isEmpty ||
        questions.isEmpty ||
        prerequisiteIds.any((item) => item.isEmpty || item == id) ||
        prerequisiteIds.toSet().length != prerequisiteIds.length) {
      throw FormatException('Invalid grammar lesson metadata: $id');
    }
    return GrammarLesson(
      id: id,
      title: title,
      level: level,
      status: json['status'] as String? ?? 'prototype_draft',
      reviewRequiredBeforePublication:
          json['reviewRequiredBeforePublication'] as bool? ?? true,
      explanation: explanation,
      examples: List.unmodifiable(examples),
      questions: List.unmodifiable(questions),
      prerequisiteIds: List.unmodifiable(prerequisiteIds),
    );
  }
}

enum GrammarExerciseType {
  multipleChoice,
  fillBlank,
  wordOrder,
  sentenceCorrection,
  matching;

  static GrammarExerciseType parse(Object? value) {
    switch ((value as String? ?? 'multipleChoice').trim()) {
      case 'multipleChoice':
      case 'multiple_choice': return GrammarExerciseType.multipleChoice;
      case 'fillBlank':
      case 'fill_blank': return GrammarExerciseType.fillBlank;
      case 'wordOrder':
      case 'word_order': return GrammarExerciseType.wordOrder;
      case 'sentenceCorrection':
      case 'sentence_correction': return GrammarExerciseType.sentenceCorrection;
      case 'matching': return GrammarExerciseType.matching;
      default: throw FormatException('Unsupported grammar exercise type: $value');
    }
  }
}

class GrammarMatchPair {
  const GrammarMatchPair({required this.left, required this.right});

  final String left;
  final String right;

  factory GrammarMatchPair.fromJson(Map<String, dynamic> json) {
    final left = (json['left'] as String? ?? '').trim();
    final right = (json['right'] as String? ?? '').trim();
    if (left.isEmpty || right.isEmpty) {
      throw const FormatException('Matching pairs require left and right values.');
    }
    return GrammarMatchPair(left: left, right: right);
  }
}

class GrammarQuestion {
  const GrammarQuestion({
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    this.type = GrammarExerciseType.multipleChoice,
    this.expectedAnswer,
    this.acceptedAnswers = const [],
    this.wordTokens = const [],
    this.matchingPairs = const [],
  });

  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final GrammarExerciseType type;
  final String? expectedAnswer;
  final List<String> acceptedAnswers;
  final List<String> wordTokens;
  final List<GrammarMatchPair> matchingPairs;

  factory GrammarQuestion.fromJson(Map<String, dynamic> json) {
    final prompt = (json['prompt'] as String? ?? '').trim();
    final explanation = (json['explanation'] as String? ?? '').trim();
    final type = GrammarExerciseType.parse(json['exerciseType'] ?? json['type']);
    final options = (json['options'] as List<dynamic>? ?? const [])
        .map((item) => (item as String).trim()).toList(growable: false);
    final correctIndex = json['correctIndex'] as int? ?? -1;
    final expectedAnswer =
        (json['expectedAnswer'] as String? ?? json['answer'] as String? ?? '').trim();
    final acceptedAnswers = (json['acceptedAnswers'] as List<dynamic>? ?? const [])
        .map((item) => (item as String).trim())
        .where((item) => item.isNotEmpty).toList(growable: false);
    final wordTokens = (json['wordTokens'] as List<dynamic>? ?? const [])
        .map((item) => (item as String).trim()).toList(growable: false);
    final matchingPairs = (json['matchingPairs'] as List<dynamic>? ?? const [])
        .map((item) => GrammarMatchPair.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
    final isMcq = type == GrammarExerciseType.multipleChoice;
    final normalizedOptions = options.map((item) => item.toLowerCase()).toSet();

    if (prompt.isEmpty || explanation.isEmpty ||
        (isMcq && (options.length < 2 || options.any((item) => item.isEmpty) ||
          normalizedOptions.length != options.length ||
          correctIndex < 0 || correctIndex >= options.length)) ||
        (!isMcq && type != GrammarExerciseType.matching && expectedAnswer.isEmpty) ||
        (type == GrammarExerciseType.matching && (matchingPairs.length < 2 ||
          matchingPairs.map((pair) => pair.left.toLowerCase()).toSet().length != matchingPairs.length ||
          matchingPairs.map((pair) => pair.right.toLowerCase()).toSet().length != matchingPairs.length)) ||
        wordTokens.any((item) => item.isEmpty)) {
      throw FormatException('Invalid grammar question: $prompt');
    }

    return GrammarQuestion(
      prompt: prompt,
      options: List.unmodifiable(options),
      correctIndex: correctIndex,
      explanation: explanation,
      type: type,
      expectedAnswer: isMcq || type == GrammarExerciseType.matching
          ? null
          : expectedAnswer,
      acceptedAnswers: List.unmodifiable(acceptedAnswers),
      wordTokens: List.unmodifiable(wordTokens),
      matchingPairs: List.unmodifiable(matchingPairs),
    );
  }

  bool isCorrectTextAnswer(String value) =>
      {_normalise(expectedAnswer ?? ''), ...acceptedAnswers.map(_normalise)}
          .contains(_normalise(value));

  static String _normalise(String value) => value.trim()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'[.!?]+$'), '').toLowerCase();
}

/// Determines which curated grammar lessons are available from completed work.
/// A lesson is unlocked only when every declared prerequisite is completed.
class GrammarCurriculumPlanner {
  const GrammarCurriculumPlanner._();

  /// Validates lesson identity, prerequisite references, and acyclic ordering.
  /// Throws a [FormatException] with the affected lesson IDs on invalid data.
  static void validateGraph(Iterable<GrammarLesson> source) {
    final lessons = source.toList(growable: false);
    final byId = <String, GrammarLesson>{};
    for (final lesson in lessons) {
      if (byId.containsKey(lesson.id)) {
        throw FormatException('Duplicate grammar lesson ID: ${lesson.id}');
      }
      byId[lesson.id] = lesson;
    }
    for (final lesson in lessons) {
      for (final prerequisiteId in lesson.prerequisiteIds) {
        if (!byId.containsKey(prerequisiteId)) {
          throw FormatException(
            'Unknown grammar prerequisite $prerequisiteId for ${lesson.id}',
          );
        }
      }
    }

    // Three-colour depth-first traversal detects cycles, including indirect ones.
    final state = <String, int>{}; // 1 = visiting, 2 = visited
    final path = <String>[];
    void visit(String id) {
      final current = state[id] ?? 0;
      if (current == 2) return;
      if (current == 1) {
        final start = path.indexOf(id);
        final cycle = [...path.skip(start), id].join(' -> ');
        throw FormatException('Cyclic grammar prerequisites: $cycle');
      }
      state[id] = 1;
      path.add(id);
      for (final prerequisiteId in byId[id]!.prerequisiteIds) {
        visit(prerequisiteId);
      }
      path.removeLast();
      state[id] = 2;
    }

    for (final id in byId.keys) {
      visit(id);
    }
  }

  static bool isUnlocked({
    required GrammarLesson lesson,
    required Set<String> completedLessonIds,
  }) => lesson.prerequisiteIds.every(completedLessonIds.contains);

  /// Extracts lesson IDs from the persisted activity keys.
  /// Keys are stored as grammarLesson:<lessonId>:<yyyy-mm-dd>.
  static Set<String> completedLessonIdsFromActivityKeys(
    Iterable<String> activityKeys,
  ) {
    final completed = <String>{};
    for (final key in activityKeys) {
      final parts = key.split(':');
      if (parts.length < 3 || parts.first != 'grammarLesson') continue;
      final lessonId = parts[1].trim();
      if (lessonId.isNotEmpty) completed.add(lessonId);
    }
    return Set.unmodifiable(completed);
  }

  static List<GrammarLesson> availableLessons({
    required Iterable<GrammarLesson> lessons,
    required Set<String> completedLessonIds,
  }) => List.unmodifiable(lessons.where((lesson) => isUnlocked(
        lesson: lesson,
        completedLessonIds: completedLessonIds,
      )));
}


/// A question together with the curriculum context needed by mixed practice.
class GrammarPracticeItem {
  const GrammarPracticeItem({
    required this.lessonId,
    required this.lessonTitle,
    required this.level,
    required this.question,
  });

  final String lessonId;
  final String lessonTitle;
  final String level;
  final GrammarQuestion question;
}

/// Builds a topic-balanced mixed quiz from lessons the learner can access.
class GrammarMixedPracticePlanner {
  const GrammarMixedPracticePlanner._();

  static List<GrammarPracticeItem> build({
    required Iterable<GrammarLesson> lessons,
    required Set<String> completedLessonIds,
    String? level,
    int limit = 20,
  }) {
    if (limit <= 0) return const [];

    final eligible = lessons
        .where((lesson) =>
            (level == null || lesson.level.toLowerCase() == level.toLowerCase()) &&
            GrammarCurriculumPlanner.isUnlocked(
              lesson: lesson,
              completedLessonIds: completedLessonIds,
            ))
        .toList(growable: false);
    final result = <GrammarPracticeItem>[];
    final seenPrompts = <String>{};
    final maxQuestions = eligible.fold<int>(
      0,
      (maximum, lesson) =>
          lesson.questions.length > maximum ? lesson.questions.length : maximum,
    );

    // Take one question per lesson per round to avoid over-representing
    // lessons that happen to contain more questions.
    for (var questionIndex = 0;
        questionIndex < maxQuestions && result.length < limit;
        questionIndex++) {
      for (final lesson in eligible) {
        if (questionIndex >= lesson.questions.length) continue;
        final question = lesson.questions[questionIndex];
        final promptKey = question.prompt.trim().toLowerCase();
        if (promptKey.isEmpty || !seenPrompts.add(promptKey)) continue;
        result.add(GrammarPracticeItem(
          lessonId: lesson.id,
          lessonTitle: lesson.title,
          level: lesson.level,
          question: question,
        ));
        if (result.length == limit) break;
      }
    }
    return List.unmodifiable(result);
  }

  /// Creates a focused practice set containing questions from one weak topic.
  static List<GrammarPracticeItem> buildForTopic({
    required Iterable<GrammarLesson> lessons,
    required String topicId,
    String? level,
    int limit = 10,
  }) {
    if (limit <= 0 || topicId.trim().isEmpty) return const [];
    final matches = lessons.where((lesson) =>
        lesson.id == topicId &&
        (level == null || lesson.level.toLowerCase() == level.toLowerCase()));
    if (matches.isEmpty) return const [];
    final lesson = matches.first;
    return List.unmodifiable(lesson.questions.take(limit).map((question) =>
        GrammarPracticeItem(
          lessonId: lesson.id,
          lessonTitle: lesson.title,
          level: lesson.level,
          question: question,
        )));
  }

}
