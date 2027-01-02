import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../models/study_content.dart';
import '../../../data/study_content_repository.dart';
import '../../../progress_repository.dart';
import '../../../learning_engine.dart';
import '../../learning/presentation/vocabulary_session_screen.dart';
import 'contextual_vocabulary_practice_screen.dart';
import 'vocabulary_matching_practice_screen.dart';
import 'collocation_practice_screen.dart';
import 'vocabulary_map_screen.dart';
import 'word_family_practice_screen.dart';
import 'typed_recall_practice_screen.dart';

/// Searchable catalogue for the vocabulary content currently bundled in the app.
class VocabularyLibraryScreen extends StatefulWidget {
  const VocabularyLibraryScreen({
    super.key,
    required this.words,
    required this.repository,
  });

  final List<StudyWord> words;
  final ProgressRepository repository;

  @override
  State<VocabularyLibraryScreen> createState() => _VocabularyLibraryScreenState();
}

class _VocabularyLibraryScreenState extends State<VocabularyLibraryScreen> {
  String _query = '';
  String? _category;
  String? _partOfSpeech;
  String? _progressFilter;
  bool _showFavoritesOnly = false;
  Set<String> _favoriteIds = <String>{};
  Map<String, WordReviewState> _reviewStates = <String, WordReviewState>{};
  static const _favoritesKey = 'wordmaster_vocabulary_favorites_v1';

  @override
  void initState() {
    super.initState();
    _loadFavorites();
    _loadReviewHistory();
  }

  Future<void> _loadReviewHistory() async {
    try {
      final progress = await widget.repository.load();
      if (!mounted) return;
      setState(() => _reviewStates = progress.reviewStates);
    } catch (_) {
      // The catalogue remains usable if progress history is unavailable.
    }
  }

  List<WordReviewState> _historyFor(StudyWord word) {
    final ids = <String>{word.id, ...word.senses.map((sense) => sense.id)};
    return ids.map((id) => _reviewStates[id]).whereType<WordReviewState>().toList();
  }

  String _historyLabel(StudyWord word) {
    final states = _historyFor(word);
    if (states.isEmpty) return 'Henüz çalışılmadı';
    final attempts = states.fold<int>(0, (sum, state) => sum + state.correctCount + state.againCount);
    final again = states.fold<int>(0, (sum, state) => sum + state.againCount);
    final due = states.where((state) => state.isDueAt(DateTime.now())).length;
    final nextReview = states.map((state) => state.dueAt).whereType<DateTime>().toList()..sort();
    final dueLabel = due > 0 ? '$due anlam tekrar bekliyor' : nextReview.isNotEmpty ? 'Sonraki tekrar: ${nextReview.first.day.toString().padLeft(2, '0')}.${nextReview.first.month.toString().padLeft(2, '0')}.${nextReview.first.year}' : 'Tekrar tarihi yok';
    return '$attempts değerlendirme • $again tekrar yanıtı • $dueLabel';
  }

  Future<void> _loadFavorites() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _favoriteIds = preferences.getStringList(_favoritesKey)?.toSet() ?? <String>{});
  }

  Future<void> _startContextPractice(List<StudyWord> words) async {
    if (words.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ContextualVocabularyPracticeScreen(words: words),
      ),
    );
  }


  Future<void> _startMatchingPractice(List<StudyWord> words) async {
    if (VocabularyMatchingPlanner.build(words).length < 2) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VocabularyMatchingPracticeScreen(
          words: words,
          repository: widget.repository,
          activityId: 'vocabulary_matching_${DateTime.now().microsecondsSinceEpoch}',
        ),
      ),
    );
  }

  Future<void> _startTypedRecall(List<StudyWord> words) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TypedRecallPracticeScreen(
          words: words,
          repository: widget.repository,
        ),
      ),
    );
    await _loadReviewHistory();
  }

  Future<void> _startCollocationPractice(List<StudyWord> words) async {
    final eligible = words
        .where((word) => word.collocations.isNotEmpty)
        .toList(growable: false);
    if (eligible.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CollocationPracticeScreen(
          words: eligible,
          repository: widget.repository,
          activityId: 'collocation_${DateTime.now().microsecondsSinceEpoch}',
        ),
      ),
    );
  }



  Future<void> _startWordFamilyPractice(List<StudyWord> words) async {
    final eligible = words
        .where((word) => word.wordFamily.isNotEmpty)
        .toList(growable: false);
    if (eligible.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WordFamilyPracticeScreen(
          words: eligible,
          repository: widget.repository,
          activityId: 'word_family_${DateTime.now().microsecondsSinceEpoch}',
        ),
      ),
    );
  }

  Future<void> _openVocabularyMap(List<StudyWord> words) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VocabularyMapScreen(words: words),
      ),
    );
  }

  Future<void> _startFavoriteSession() async {
    final favorites = widget.words
        .where((word) => _favoriteIds.contains(word.id))
        .toList(growable: false);
    if (favorites.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VocabularySessionScreen(
          words: favorites,
          repository: widget.repository,
          activityId: 'favorite_words_${DateTime.now().microsecondsSinceEpoch}',
          activityType: LearningActivityType.vocabularyReview,
        ),
      ),
    );
    await _loadReviewHistory();
  }


  Future<void> _startAdaptiveSession() async {
    final selected = AdaptiveVocabularyQuizPlanner.selectWords(
      words: widget.words,
      states: _catalogueReviewStates,
      now: DateTime.now(),
      limit: 10,
    );
    if (selected.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VocabularySessionScreen(
          words: selected,
          repository: widget.repository,
          activityId: 'adaptive_vocabulary_${DateTime.now().microsecondsSinceEpoch}',
          activityType: LearningActivityType.vocabularyReview,
        ),
      ),
    );
    await _loadReviewHistory();
  }

  Future<void> _startDueSession() async {
    final dueStates = ReviewQueuePlanner.selectDue(
      states: _catalogueReviewStates,
      now: DateTime.now(),
      limit: 20,
    );
    final dueIds = dueStates.map((state) => state.wordId).toSet();
    final dueWords = widget.words.where((word) {
      return dueIds.contains(word.id) ||
          word.senses.any((sense) => dueIds.contains(sense.id));
    }).toList(growable: false);
    if (dueWords.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VocabularySessionScreen(
          words: dueWords,
          repository: widget.repository,
          activityId: 'scheduled_review_${DateTime.now().microsecondsSinceEpoch}',
          activityType: LearningActivityType.vocabularyReview,
        ),
      ),
    );
    await _loadReviewHistory();
  }

  Set<String> get _catalogueWordIds => widget.words
      .expand((word) => <String>[word.id, ...word.senses.map((sense) => sense.id)])
      .toSet();

  List<WordReviewState> get _catalogueReviewStates => _reviewStates.values
      .where((state) => _catalogueWordIds.contains(state.wordId))
      .toList(growable: false);

  WordRecallAnalytics get _catalogueAnalytics =>
      WordRecallAnalytics.fromStates(_catalogueReviewStates);

  int get _catalogueReviewedWordCount =>
      widget.words.where((word) => _historyFor(word).isNotEmpty).length;

  Widget _buildLearningSummary() {
    final analytics = _catalogueAnalytics;
    final recall = analytics.recallRate;
    final remainingWords = (widget.words.length - _catalogueReviewedWordCount)
        .clamp(0, widget.words.length);
    final dailyRoute = AdaptiveStudyRoutePlanner.build(
      remainingMinutes: 10,
      dueReviewCount: _dueReviewCount,
      unseenWordCount: remainingWords,
    );
    final masteryCounts = <WordMasteryLevel, int>{
      for (final level in WordMasteryLevel.values) level: 0,
    };
    for (final state in _catalogueReviewStates) {
      final level = WordMasteryAssessment.fromState(state).level;
      masteryCounts[level] = masteryCounts[level]! + 1;
    }
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Öğrenme özeti',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    )),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _SummaryMetric(
                    label: 'Çalışılan kelime',
                    value: '$_catalogueReviewedWordCount/${widget.words.length}',
                  ),
                ),
                Expanded(
                  child: _SummaryMetric(
                    label: 'Geri çağırma',
                    value: recall == null ? '—' : '${(recall * 100).round()}%',
                  ),
                ),
                Expanded(
                  child: _SummaryMetric(
                    label: 'Zorlanan anlam',
                    value: '${analytics.wordsNeedingPractice}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Ustalık dağılımı',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _SummaryMetric(
                  label: 'Öğrenildi',
                  value: '${masteryCounts[WordMasteryLevel.mastered]}',
                ),
                _SummaryMetric(
                  label: 'Tanıdık',
                  value: '${masteryCounts[WordMasteryLevel.familiar]}',
                ),
                _SummaryMetric(
                  label: 'Gelişiyor',
                  value: '${masteryCounts[WordMasteryLevel.developing]}',
                ),
                _SummaryMetric(
                  label: 'Pratik gerekli',
                  value: '${masteryCounts[WordMasteryLevel.needsPractice]}',
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Bugünkü önerilen rota',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              dailyRoute.steps.isEmpty
                  ? dailyRoute.focus
                  : dailyRoute.steps.map((step) =>
                      '${step.title}: ${step.targetCount > 0 ? step.targetCount : 'serbest'} • ${step.minutes} dk').join('  →  '),
              style: const TextStyle(fontSize: 12),
            ),
            if (dailyRoute.steps.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _startAdaptiveSession,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Önerilen kelime çalışmasını başlat'),
                ),
              ),
            if (recall == null)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('İlk tekrarlarından sonra burada özetini göreceksin.',
                    style: TextStyle(fontSize: 12)),
              )
            else
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '${analytics.totalRatings} öz değerlendirmeye dayanır; ölçüm, uygulamadaki tekrar yanıtlarından hesaplanır.',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }

  int get _dueReviewCount => ReviewQueuePlanner.selectDue(
        states: _catalogueReviewStates,
        now: DateTime.now(),
        limit: 20,
      ).length;

  Future<void> _toggleFavorite(StudyWord word) async {
    final next = Set<String>.from(_favoriteIds);
    if (!next.add(word.id)) next.remove(word.id);
    setState(() => _favoriteIds = next);
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setStringList(_favoritesKey, next.toList()..sort());
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Favori tercihi kaydedilemedi.')),
      );
    }
  }

  static const _categoryLabels = <String, String>{
    'people_family': 'İnsanlar ve aile',
    'home': 'Ev',
    'food_drink': 'Yiyecek ve içecek',
    'daily_actions': 'Günlük eylemler',
    'education': 'Eğitim',
    'communication': 'İletişim',
    'time': 'Zaman',
    'colors': 'Renkler',
    'feelings': 'Duygular',
    'descriptions': 'Tanımlamalar',
    'transport': 'Ulaşım',
    'places': 'Yerler',
    'weather': 'Hava durumu',
    'body_health': 'Vücut ve sağlık',
    'clothing': 'Giyim',
    'shopping': 'Alışveriş',
    'work': 'İş hayatı',
    'technology': 'Teknoloji',
    'nature': 'Doğa',
  };

  List<StudyWord> get _filteredWords {
    final query = StudyContentRepository.normalizeSearchText(_query);
    return widget.words.where((word) {
      if (_category != null && word.category != _category) return false;
      if (_showFavoritesOnly && !_favoriteIds.contains(word.id)) return false;
      if (_partOfSpeech != null &&
          word.partOfSpeech != _partOfSpeech &&
          !word.senses.any((sense) => sense.partOfSpeech == _partOfSpeech)) {
        return false;
      }
      final history = _historyFor(word);
      if (_progressFilter == 'new' && history.isNotEmpty) return false;
      if (_progressFilter == 'studied' && history.isEmpty) return false;
      if (_progressFilter == 'due' &&
          !history.any((state) => state.isDueAt(DateTime.now()))) {
        return false;
      }
      if (_progressFilter == 'mastered' &&
          !history.any((state) =>
              WordMasteryAssessment.fromState(state).level ==
              WordMasteryLevel.mastered)) {
        return false;
      }
      if (_progressFilter == 'familiar' &&
          !history.any((state) =>
              WordMasteryAssessment.fromState(state).level ==
              WordMasteryLevel.familiar)) {
        return false;
      }
      if (_progressFilter == 'developing' &&
          !history.any((state) =>
              WordMasteryAssessment.fromState(state).level ==
              WordMasteryLevel.developing)) {
        return false;
      }
      if (_progressFilter == 'needsPractice' &&
          !history.any((state) =>
              WordMasteryAssessment.fromState(state).level ==
              WordMasteryLevel.needsPractice)) {
        return false;
      }
      if (query.isEmpty) return true;
      final text = <String>[
        word.word, word.meaning, word.example, word.translation,
        word.partOfSpeech,
        word.cefrLevel ?? '',
        word.ipa ?? '',
        word.usageNote ?? '',
        word.countability ?? '',
        word.pluralForm ?? '',
        ...word.synonyms,
        ...word.antonyms,
        ...word.collocations,
        ...word.wordFamily,
        ...word.verbForms.entries.expand((entry) => [entry.key, entry.value]),
        ...word.senses.expand((sense) => [
          sense.meaning, sense.partOfSpeech, sense.example, sense.translation,
        ]),
      ];
      return StudyContentRepository.normalizeSearchText(text.join(' ')).contains(query);
    }).toList(growable: false);
  }

  String _meaningForReviewState(StudyWord word, WordReviewState state) {
    for (final sense in word.senses) {
      if (sense.id == state.wordId) return sense.meaning;
    }
    return word.meaning;
  }

  String _formatReviewDate(DateTime? date) {
    if (date == null) return 'Kayıt yok';
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  Widget _buildWordProgressDetails(StudyWord word, BuildContext sheetContext) {
    final states = _historyFor(word)
      ..sort((a, b) {
        final aDate = a.lastReviewedAt;
        final bDate = b.lastReviewedAt;
        if (aDate == null) return bDate == null ? 0 : 1;
        if (bDate == null) return -1;
        return bDate.compareTo(aDate);
      });
    if (states.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 20),
        child: Text('Bu kelime için henüz tekrar kaydı bulunmuyor. İlk çalışmandan sonra ilerleme bilgileri burada görünecek.'),
      );
    }
    final correctAnswers =
        states.fold<int>(0, (sum, state) => sum + state.correctCount);
    final attempts = states.fold<int>(
      0,
      (sum, state) => sum + state.correctCount + state.againCount,
    );
    final again = states.fold<int>(0, (sum, state) => sum + state.againCount);
    final lastReviewed = states.first.lastReviewedAt;
    final dueStates = states.where((state) => state.isDueAt(DateTime.now())).length;
    final levelNames = {
      WordDifficultyLevel.newWord: 'Yeni',
      WordDifficultyLevel.easy: 'Rahat',
      WordDifficultyLevel.medium: 'Orta',
      WordDifficultyLevel.hard: 'Ek pratik önerilir',
    };
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          Text('Öğrenme performansı',
              style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  )),
          const SizedBox(height: 10),
          Wrap(
            spacing: 18,
            runSpacing: 10,
            children: [
              _SummaryMetric(label: 'Değerlendirme', value: '$attempts'),
              _SummaryMetric(label: 'Doğru yanıt', value: '$correctAnswers'),
              _SummaryMetric(label: 'Tekrar yanıtı', value: '$again'),
              _SummaryMetric(label: 'Bekleyen anlam', value: '$dueStates'),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            lastReviewed == null
                ? 'Son çalışma tarihi kaydedilmemiş.'
                : 'Son çalışma: ${_formatReviewDate(lastReviewed)}',
          ),
          const SizedBox(height: 12),
          ...states.map((state) {
            final difficulty = WordDifficultyAssessment.fromState(state);
            final difficultyLabel =
                levelNames[difficulty.level] ?? 'Bilinmiyor';
            final mastery = WordMasteryAssessment.fromState(state);
            final masteryLabel = switch (mastery.level) {
              WordMasteryLevel.newWord => 'Yeni',
              WordMasteryLevel.developing => 'Gelişiyor',
              WordMasteryLevel.familiar => 'Tanıdık',
              WordMasteryLevel.mastered => 'Öğrenildi',
              WordMasteryLevel.needsPractice => 'Ek pratik gerekli',
            };
            final confidenceLabel =
                mastery.isReliable ? 'güvenilir örneklem' : 'az veri';
            return ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(_meaningForReviewState(word, state)),
              subtitle: Text(
                '$masteryLabel • ${mastery.score}/100 • $confidenceLabel\n'
                '$difficultyLabel • ${difficulty.score}/100 pratik önceliği\n'
                'Son çalışma: ${_formatReviewDate(state.lastReviewedAt)} • '
                'Sonraki tekrar: ${_formatReviewDate(state.dueAt)}',
              ),
              isThreeLine: true,
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    state.isDueAt(DateTime.now())
                        ? Icons.event_available_rounded
                        : Icons.check_circle_outline_rounded,
                    color: state.isDueAt(DateTime.now())
                        ? Theme.of(sheetContext).colorScheme.primary
                        : Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                  ),
                  Text(
                    state.isDueAt(DateTime.now()) ? 'Tekrar zamanı' : 'Planlandı',
                    style: Theme.of(sheetContext).textTheme.labelSmall,
                  ),
                ],
              ),
            );
          }),
          const Text(
            'Ustalık göstergesi tekrar yanıtlarından hesaplanır; az veri varsa güvenilir kabul edilmez. Pratik önceliği ayrı bir çalışma önerisidir. Bu göstergeler resmî dil seviyesi veya yeterlilik puanı değildir.',
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildWordFormDetails(StudyWord word, BuildContext sheetContext) {
    final theme = Theme.of(sheetContext);
    final details = <Widget>[];
    if (word.partOfSpeech == 'noun') {
      final countabilityLabels = {
        'countable': 'Sayılabilen isim',
        'uncountable': 'Sayılamayan isim',
        'context_dependent': 'Kullanıma göre sayılabilen / sayılamayan',
        'plural_only': 'Yalnızca çoğul kullanılan isim',
      };
      final label = countabilityLabels[word.countability];
      if (label != null) {
        details.add(Text(label, style: theme.textTheme.bodyMedium));
      }
      if (word.pluralForm != null && word.pluralForm!.isNotEmpty) {
        details.add(Text('Çoğul: ${word.pluralForm}'));
      }
    }
    if (word.partOfSpeech == 'verb' && word.verbForms.isNotEmpty) {
      const labels = {
        'thirdPersonSingular': 'He / She / It',
        'pastSimple': 'Past Simple',
        'pastParticiple': 'Past Participle',
      };
      details.addAll(labels.entries.where((entry) =>
        word.verbForms[entry.key] != null
      ).map((entry) => Text('${entry.value}: ${word.verbForms[entry.key]}')));
    }
    if (details.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          Text('Kelime bilgisi',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              )),
          const SizedBox(height: 8),
          ...details,
        ],
      ),
    );
  }


  Widget _buildExtendedWordDetails(StudyWord word, BuildContext sheetContext) {
    final theme = Theme.of(sheetContext);
    final hasDetails = word.cefrLevel != null ||
        word.ipa != null ||
        word.synonyms.isNotEmpty ||
        word.antonyms.isNotEmpty ||
        word.collocations.isNotEmpty ||
        word.wordFamily.isNotEmpty ||
        word.usageNote != null;
    if (!hasDetails) return const SizedBox.shrink();

    final relationships = WordRelationshipEngine.build(
      synonyms: word.synonyms,
      antonyms: word.antonyms,
      wordFamily: word.wordFamily,
      collocations: word.collocations,
    );
    const relationLabels = {
      LexicalRelationType.synonym: 'Eş anlamlı',
      LexicalRelationType.antonym: 'Zıt anlamlı',
      LexicalRelationType.wordFamily: 'Kelime ailesi',
      LexicalRelationType.collocation: 'Kelime birlikteliği',
    };

    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          Text('Kelime derinlemesine bilgi',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              )),
          if (word.cefrLevel != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Seviye: ${word.cefrLevel}'),
            ),
          if (word.ipa != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Telaffuz (IPA): /${word.ipa}/'),
            ),
          if (relationships.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text('Kelime bağlantıları',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  )),
            ),
            for (final relation in relationships)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 112,
                      child: Text(
                        relationLabels[relation.type]!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.secondary,
                        ),
                      ),
                    ),
                    Expanded(child: Text(relation.term)),
                  ],
                ),
              ),
          ],
          if (word.usageNote != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text('Kullanım notu: ${word.usageNote}'),
            ),
        ],
      ),
    );
  }

  void _showDetails(StudyWord word) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(word.word,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    )),
                const SizedBox(height: 6),
                Text(_categoryLabels[word.category] ?? word.category),
                const Divider(height: 24),
                if (word.senses.isEmpty)
                  _SenseDetails(
                    meaning: word.meaning,
                    partOfSpeech: word.partOfSpeech,
                    example: word.example,
                    translation: word.translation,
                  )
                else
                  ...word.senses.indexed.map((entry) => Padding(
                    padding: EdgeInsets.only(bottom: entry.$1 == word.senses.length - 1 ? 0 : 18),
                    child: _SenseDetails(
                      meaning: entry.$2.meaning,
                      partOfSpeech: entry.$2.partOfSpeech,
                      example: entry.$2.example,
                      translation: entry.$2.translation,
                      number: entry.$1 + 1,
                    ),
                  )),
                _buildWordFormDetails(word, context),
                _buildExtendedWordDetails(word, context),
                _buildWordProgressDetails(word, context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final results = _filteredWords;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelime kütüphanesi'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Kelime araçları',
            onSelected: (value) {
              switch (value) {
                case 'adaptive':
                  _startAdaptiveSession();
                case 'context':
                  _startContextPractice(results);
                case 'matching':
                  _startMatchingPractice(results);
                case 'map':
                  _openVocabularyMap(results);
                case 'family':
                  _startWordFamilyPractice(results);
                case 'collocations':
                  _startCollocationPractice(results);
                case 'typed':
                  _startTypedRecall(results);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'adaptive',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.auto_awesome_outlined),
                  title: Text('Akıllı tekrar oturumu'),
                  subtitle: Text('Geçmişine göre 10 kelime seçer'),
                ),
              ),
              const PopupMenuItem(
                value: 'context',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.quiz_outlined),
                  title: Text('Bağlam alıştırması'),
                ),
              ),
              PopupMenuItem(
                value: 'matching',
                enabled: VocabularyMatchingPlanner.build(results).length >= 2,
                child: const ListTile(
                  dense: true,
                  leading: Icon(Icons.compare_arrows_outlined),
                  title: Text('Kelime eşleştirme'),
                  subtitle: Text('İngilizce–Türkçe anlam eşleştir'),
                ),
              ),
              const PopupMenuItem(
                value: 'map',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.hub_outlined),
                  title: Text('Kelime haritası'),
                ),
              ),
              PopupMenuItem(
                value: 'family',
                enabled: results.any((word) => word.wordFamily.isNotEmpty),
                child: const ListTile(
                  dense: true,
                  leading: Icon(Icons.account_tree_outlined),
                  title: Text('Kelime ailesi alıştırması'),
                ),
              ),
              PopupMenuItem(
                value: 'collocations',
                enabled: results.any((word) => word.collocations.isNotEmpty),
                child: const ListTile(
                  dense: true,
                  leading: Icon(Icons.link_rounded),
                  title: Text('Kelime birlikteliği alıştırması'),
                ),
              ),
              PopupMenuItem(
                value: 'typed',
                enabled: results.isNotEmpty,
                child: const ListTile(
                  dense: true,
                  leading: Icon(Icons.keyboard_outlined),
                  title: Text('Yazarak hatırlama'),
                ),
              ),
            ],
            icon: const Icon(Icons.auto_awesome_mosaic_outlined),
          ),
          IconButton(
            tooltip: _showFavoritesOnly ? 'Tüm kelimeleri göster' : 'Favorileri göster',
            onPressed: () => setState(() => _showFavoritesOnly = !_showFavoritesOnly),
            icon: Icon(_showFavoritesOnly ? Icons.favorite : Icons.favorite_border),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: TextField(
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Kelime, anlam veya örnek ara',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty ? null : IconButton(
                  tooltip: 'Aramayı temizle',
                  onPressed: () => setState(() => _query = ''),
                  icon: const Icon(Icons.close),
                ),
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('Tümü'),
                    selected: _category == null,
                    onSelected: (_) => setState(() => _category = null),
                  ),
                ),
                ..._categoryLabels.entries.map((entry) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(entry.value),
                    selected: _category == entry.key,
                    onSelected: (_) => setState(() => _category = entry.key),
                  ),
                )),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              children: [
                for (final option in const [
                  (label: 'Tüm türler', value: null),
                  (label: 'İsim', value: 'noun'),
                  (label: 'Fiil', value: 'verb'),
                  (label: 'Sıfat', value: 'adjective'),
                  (label: 'Zarf', value: 'adverb'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(option.label),
                      selected: _partOfSpeech == option.value,
                      onSelected: (_) => setState(() => _partOfSpeech = option.value),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              children: [
                for (final option in const [
                  (label: 'Tüm durumlar', value: null),
                  (label: 'Yeni', value: 'new'),
                  (label: 'Çalışıldı', value: 'studied'),
                  (label: 'Tekrar bekliyor', value: 'due'),
                  (label: 'Öğrenildi', value: 'mastered'),
                  (label: 'Tanıdık', value: 'familiar'),
                  (label: 'Gelişiyor', value: 'developing'),
                  (label: 'Ek pratik gerekli', value: 'needsPractice'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(option.label),
                      selected: _progressFilter == option.value,
                      onSelected: (_) => setState(() => _progressFilter = option.value),
                    ),
                  ),
              ],
            ),
          ),
          if (_favoriteIds.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _startFavoriteSession,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text('Favorilerimle çalış (${_favoriteIds.length})'),
                ),
              ),
            ),
          if (_dueReviewCount > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: _startDueSession,
                  icon: const Icon(Icons.event_repeat_rounded),
                  label: Text('Tekrar zamanı gelenleri çalış ($_dueReviewCount)'),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
            child: Row(
              children: [
                Text('${results.length} kelime',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    )),
                const Spacer(),
                if (_category != null || _query.isNotEmpty || _showFavoritesOnly || _partOfSpeech != null || _progressFilter != null)
                  TextButton(
                    onPressed: () => setState(() {
                      _category = null;
                      _query = '';
                      _showFavoritesOnly = false;
                      _partOfSpeech = null;
                      _progressFilter = null;
                    }),
                    child: const Text('Filtreleri temizle'),
                  ),
              ],
            ),
          ),
          Expanded(
            child: results.isEmpty
                ? const Center(child: Text('Eşleşen kelime bulunamadı.'))
                : CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final word = results[index];
                              final isFavorite = _favoriteIds.contains(word.id);
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Card(
                                  elevation: 0,
                                  child: ListTile(
                                    onTap: () => _showDetails(word),
                                    title: Text(word.word,
                                        style: const TextStyle(fontWeight: FontWeight.w700)),
                                    subtitle: Text(
                                      '${word.senses.isEmpty ? word.meaning : '${word.senses.length} ayrı anlam • ${word.senses.map((sense) => sense.meaning).join(' / ')}'}\n${_historyLabel(word)}',
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          tooltip: isFavorite ? 'Favorilerden çıkar' : 'Favorilere ekle',
                                          onPressed: () => _toggleFavorite(word),
                                          icon: Icon(isFavorite ? Icons.favorite : Icons.favorite_border),
                                        ),
                                        const Icon(Icons.chevron_right),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                            childCount: results.length,
                          ),
                        ),
                      ),
                      // SliverToBoxAdapter builds the summary eagerly, so its
                      // metrics are available to accessibility and widget tests
                      // even before the learner scrolls to the end of the list.
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 20),
                          child: _buildLearningSummary(),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}


class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                )),
        const SizedBox(height: 2),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _SenseDetails extends StatelessWidget {
  const _SenseDetails({
    required this.meaning,
    required this.partOfSpeech,
    required this.example,
    required this.translation,
    this.number,
  });

  final String meaning;
  final String partOfSpeech;
  final String example;
  final String translation;
  final int? number;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(number == null ? meaning : '$number. $meaning',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            )),
        const SizedBox(height: 4),
        Text(partOfSpeech),
        const SizedBox(height: 12),
        Text(example, style: const TextStyle(fontStyle: FontStyle.italic)),
        const SizedBox(height: 4),
        Text(translation,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ],
    );
  }
}
