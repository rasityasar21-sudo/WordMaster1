import 'study_content_repository.dart';
import 'grammar_content_repository.dart';
import '../models/reading_content.dart';
import '../models/speaking_content.dart';
import '../models/writing_content.dart';
import '../models/listening_content.dart';

/// Availability of one learning module for a selected language pair and CEFR level.
class LearningModuleAvailability {
  const LearningModuleAvailability({
    required this.moduleId,
    required this.itemCount,
    required this.requiresEditorialReview,
    this.unavailableReason,
  });

  final String moduleId;
  final int itemCount;
  final bool requiresEditorialReview;
  final String? unavailableReason;

  bool get isAvailable => itemCount > 0;
}

/// A single, level-scoped view of the learning modules actually backed by content.
class LearningContentCatalog {
  LearningContentCatalog(Iterable<LearningModuleAvailability> modules)
      : modules = Map.unmodifiable({
          for (final module in modules) module.moduleId: module,
        });

  final Map<String, LearningModuleAvailability> modules;

  Set<String> get availableModuleIds => Set.unmodifiable(
        modules.values.where((module) => module.isAvailable).map((module) => module.moduleId),
      );

  LearningModuleAvailability? operator [](String moduleId) => modules[moduleId];

  bool isAvailable(String moduleId) => modules[moduleId]?.isAvailable ?? false;
}

class LearningContentCatalogRepository {
  LearningContentCatalogRepository({
    StudyContentRepository vocabulary = const StudyContentRepository(),
    GrammarContentRepository grammar = const GrammarContentRepository(),
    ReadingContentRepository reading = const ReadingContentRepository(),
    SpeakingContentRepository speaking = const SpeakingContentRepository(),
    WritingContentRepository writing = const WritingContentRepository(),
    ListeningContentRepository? listening,
  })  : _vocabulary = vocabulary,
        _grammar = grammar,
        _reading = reading,
        _speaking = speaking,
        _writing = writing,
        _listening = listening ?? ListeningContentRepository();

  final StudyContentRepository _vocabulary;
  final GrammarContentRepository _grammar;
  final ReadingContentRepository _reading;
  final SpeakingContentRepository _speaking;
  final WritingContentRepository _writing;
  final ListeningContentRepository _listening;

  Future<LearningContentCatalog> load({
    required String learningLanguage,
    required String explanationLanguage,
    required String level,
  }) async {
    var listeningExercises = const <ListeningExercise>[];
    if (learningLanguage == 'en' && explanationLanguage == 'tr') {
      try {
        listeningExercises = await _listening.loadExercises(level: level);
      } catch (_) {
        // Unavailable or invalid audio packs must never appear as published content.
      }
    }
    final packs = await _vocabulary.loadContentPacks(
      learningLanguage: learningLanguage,
      explanationLanguage: explanationLanguage,
      level: level,
    );
    if (packs.isEmpty) {
      return LearningContentCatalog([
        for (final moduleId in const ['vocabulary', 'grammar', 'reading', 'speaking', 'writing'])
          LearningModuleAvailability(
            moduleId: moduleId,
            itemCount: 0,
            requiresEditorialReview: true,
            unavailableReason: 'No content is registered for this language pair and level.',
          ),
        const LearningModuleAvailability(
          moduleId: 'listening',
          itemCount: listeningExercises.length,
          requiresEditorialReview: true,
          unavailableReason: listeningExercises.isEmpty ? 'Verified audio assets are not available yet.' : null,
        ),
      ]);
    }

    var vocabularyCount = 0;
    for (final pack in packs) {
      vocabularyCount += (await _vocabulary.loadWordsForPack(pack)).length;
    }

    final grammarLessons = await _grammar.loadLessons(level: level);
    final readingLessons = await _reading.loadLessons(level: level);
    final speakingPrompts = await _speaking.loadPrompts(level: level);
    final writingTasks = await _writing.loadTasks(level: level);

    return LearningContentCatalog([
      LearningModuleAvailability(
        moduleId: 'vocabulary',
        itemCount: vocabularyCount,
        requiresEditorialReview: packs.any((pack) => pack.status != 'approved'),
        unavailableReason: vocabularyCount == 0 ? 'No vocabulary pack for this selection.' : null,
      ),
      LearningModuleAvailability(
        moduleId: 'grammar',
        itemCount: grammarLessons.length,
        requiresEditorialReview: grammarLessons.isNotEmpty,
        unavailableReason: grammarLessons.isEmpty ? 'No grammar lessons for this level.' : null,
      ),
      LearningModuleAvailability(
        moduleId: 'reading',
        itemCount: readingLessons.length,
        requiresEditorialReview: readingLessons.isNotEmpty,
        unavailableReason: readingLessons.isEmpty ? 'No reading lessons for this level.' : null,
      ),
      LearningModuleAvailability(
        moduleId: 'speaking',
        itemCount: speakingPrompts.length,
        requiresEditorialReview: speakingPrompts.isNotEmpty,
        unavailableReason: speakingPrompts.isEmpty ? 'No speaking prompts for this level.' : null,
      ),
      LearningModuleAvailability(
        moduleId: 'writing',
        itemCount: writingTasks.length,
        requiresEditorialReview: writingTasks.isNotEmpty,
        unavailableReason: writingTasks.isEmpty ? 'No writing tasks for this level.' : null,
      ),
      LearningModuleAvailability(
        moduleId: 'listening',
        itemCount: listeningExercises.length,
        requiresEditorialReview: true,
        unavailableReason: listeningExercises.isEmpty ? 'Verified audio assets are not available yet.' : null,
      ),
    ]);
  }
}
