import 'dart:math';

import '../../data/grammar_content_repository.dart';
import '../../data/study_content_repository.dart';
import '../../models/grammar_lesson.dart';

const placementLevels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];

class PlacementQuestion {
  const PlacementQuestion({
    required this.prompt,
    required this.options,
    required this.correctIndex,
  });

  final String prompt;
  final List<String> options;
  final int correctIndex;
}

/// Staircase placement: levels are asked from A1 upwards and the test stops at
/// the first level the learner does not pass. That level is recommended.
class PlacementSession {
  PlacementSession(Map<String, List<PlacementQuestion>> questionsByLevel)
      : _levels = [
          for (final level in placementLevels)
            if (questionsByLevel[level]?.isNotEmpty ?? false) level,
        ],
        _questions = questionsByLevel {
    if (_levels.isEmpty) throw StateError('No placement questions.');
  }

  static const passRatio = 0.8;

  final List<String> _levels;
  final Map<String, List<PlacementQuestion>> _questions;
  int _levelIndex = 0;
  int _questionIndex = 0;
  int _correctInLevel = 0;
  String? _result;
  int answered = 0;

  String get level => _levels[_levelIndex];
  PlacementQuestion get question => _questions[level]![_questionIndex];
  String? get recommendedLevel => _result;
  bool get isFinished => _result != null;

  void answer(int optionIndex) {
    if (isFinished) return;
    answered++;
    if (optionIndex == question.correctIndex) _correctInLevel++;
    final count = _questions[level]!.length;
    if (_questionIndex + 1 < count) {
      _questionIndex++;
      return;
    }
    if (_correctInLevel / count < passRatio ||
        _levelIndex + 1 == _levels.length) {
      _result = level;
      return;
    }
    _levelIndex++;
    _questionIndex = 0;
    _correctInLevel = 0;
  }
}

/// Builds three grammar and two vocabulary questions per level from the
/// bundled course content.
Future<Map<String, List<PlacementQuestion>>> loadPlacementQuestions({
  Random? random,
}) async {
  final rng = random ?? Random();
  const content = StudyContentRepository();
  final lessons = await const GrammarContentRepository().loadLessons();
  final result = <String, List<PlacementQuestion>>{};
  for (final level in placementLevels) {
    final grammar = [
      for (final lesson in lessons.where((item) => item.level == level))
        for (final question in lesson.questions)
          if (question.type == GrammarExerciseType.multipleChoice) question,
    ]..shuffle(rng);
    final questions = [
      for (final question in grammar.take(3))
        PlacementQuestion(
          prompt: question.prompt,
          options: question.options,
          correctIndex: question.correctIndex,
        ),
    ];
    final packs = await content.loadContentPacks(
      learningLanguage: 'en',
      explanationLanguage: 'tr',
      level: level,
    );
    if (packs.isNotEmpty) {
      final words = [...await content.loadWordsForPack(packs.first)]
        ..shuffle(rng);
      for (final word in words.take(2)) {
        final distractors = words
            .map((item) => item.meaning)
            .where((meaning) => meaning != word.meaning)
            .toSet()
            .toList()
          ..shuffle(rng);
        final options = [word.meaning, ...distractors.take(3)]..shuffle(rng);
        questions.add(PlacementQuestion(
          prompt: '“${word.word}” ne anlama gelir?',
          options: options,
          correctIndex: options.indexOf(word.meaning),
        ));
      }
    }
    result[level] = questions;
  }
  return result;
}
