// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../learning_engine.dart';
import '../../../learning_session_clock.dart';
import '../../../progress_repository.dart';
import '../../../models/study_content.dart';
import '../../../shared/widgets/result_metric.dart';

class _VocabularySessionItem {
  const _VocabularySessionItem({required this.word, this.sense});

  final StudyWord word;
  final StudyWordSense? sense;

  String get reviewId => sense?.id ?? word.id;
  String get meaning => sense?.meaning ?? word.meaning;
  String get example => sense?.example ?? word.example;
  String get translation => sense?.translation ?? word.translation;
  String get partOfSpeech => sense?.partOfSpeech ?? word.partOfSpeech;
}

class VocabularySessionScreen extends StatefulWidget {
  const VocabularySessionScreen({
    super.key,
    required this.words,
    required this.repository,
    required this.activityId,
    this.activityType = LearningActivityType.vocabularyLesson,
    this.reviewIds,
  });

  final List<StudyWord> words;
  final ProgressRepository repository;
  final String activityId;
  final LearningActivityType activityType;
  /// When supplied, only these individual word/sense IDs enter the session.
  final Set<String>? reviewIds;

  @override
  State<VocabularySessionScreen> createState() =>
      _VocabularySessionScreenState();
}

class _VocabularySessionScreenState extends State<VocabularySessionScreen>
    with WidgetsBindingObserver {
  int _index = 0;
  int _knownCount = 0;
  int _againCount = 0;
  int _earnedXp = 0;
  bool _showMeaning = false;
  bool _finished = false;
  bool _isSaving = false;
  bool _isLoading = true;
  bool _alreadyRewarded = false;
  bool _currentReviewSaved = false;
  int _totalXp = 0;
  int _currentStreak = 0;
  final Map<String, WordReviewState> _reviewStates = {};
  final List<_VocabularySessionItem> _againItems = [];
  final StudySessionClock _studyClock = StudySessionClock();
  late String _studySessionId;
  late final List<_VocabularySessionItem> _sessionItems;
  late final String _checkpointKey;
  Future<void> _checkpointQueue = Future<void>.value();
  int _checkpointRevision = 0;

  List<_VocabularySessionItem> _buildSessionItems() {
    final items = <_VocabularySessionItem>[];
    for (final word in widget.words) {
      if (word.senses.isEmpty) {
        if (widget.reviewIds == null ||
            widget.reviewIds!.contains(word.id)) {
          items.add(_VocabularySessionItem(word: word));
        }
        continue;
      }

      for (final sense in word.senses) {
        if (widget.reviewIds == null ||
            widget.reviewIds!.contains(sense.id)) {
          items.add(_VocabularySessionItem(word: word, sense: sense));
        }
      }
    }
    return List<_VocabularySessionItem>.unmodifiable(items);
  }

  @override
  void initState() {
    super.initState();
    _studySessionId = '${widget.activityId}:${DateTime.now().microsecondsSinceEpoch}';
    _sessionItems = _buildSessionItems();
    final ids = widget.reviewIds == null ? 'all' : (widget.reviewIds!.toList()..sort()).join(',');
    _checkpointKey = 'vocabulary_session_v1:${widget.activityId}:${widget.activityType.name}:$ids';
    WidgetsBinding.instance.addObserver(this);
    _studyClock.start();
    _loadProgress();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _studyClock.resume();
    } else {
      _studyClock.pause();
      _saveCheckpoint();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _studyClock.pause();
    _saveCheckpoint();
    super.dispose();
  }

  Future<void> _loadProgress() async {
    final progress = await widget.repository.load();
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_checkpointKey);
    var restoredElapsed = Duration.zero;
    if (raw != null) {
      try {
        final data = jsonDecode(raw);
        final expectedIds = _sessionItems.map((item) => item.reviewId).toList();
        if (data is! Map<String, dynamic> || data['version'] != 1 ||
            data['activityId'] != widget.activityId ||
            jsonEncode(data['itemIds']) != jsonEncode(expectedIds)) {
          throw const FormatException('Invalid vocabulary checkpoint.');
        }
        final index = data['index'];
        final known = data['knownCount'];
        final again = data['againCount'];
        final elapsed = data['elapsedSeconds'];
        final againIds = data['againIds'];
        if (index is! int || index < 0 || index >= _sessionItems.length ||
            known is! int || known < 0 || known > _sessionItems.length ||
            again is! int || again < 0 || again > _sessionItems.length ||
            elapsed is! int || elapsed < 0 || againIds is! List ||
            !againIds.every((id) => id is String && expectedIds.contains(id))) {
          throw const FormatException('Invalid vocabulary checkpoint values.');
        }
        _index = index;
        _knownCount = known;
        _againCount = again;
        _showMeaning = data['showMeaning'] == true;
        _currentReviewSaved = data['currentReviewSaved'] == true;
        if (data['sessionId'] is String) _studySessionId = data['sessionId'] as String;
        for (final id in againIds.cast<String>()) {
          _againItems.add(_sessionItems.firstWhere((item) => item.reviewId == id));
        }
        restoredElapsed = Duration(seconds: elapsed);
      } catch (_) {
        await preferences.remove(_checkpointKey);
      }
    }
    if (!mounted) return;
    _studyClock.pause();
    _studyClock.restoreElapsed(restoredElapsed);
    _studyClock.resume();
    setState(() {
      _reviewStates.addAll(progress.reviewStates);
      _totalXp = progress.totalXp;
      _currentStreak = progress.currentStreak;
      _isLoading = false;
    });
  }

  Future<void> _saveCheckpoint() async {
    if (_finished || _sessionItems.isEmpty) return;
    final revision = ++_checkpointRevision;
    final snapshot = jsonEncode({
      'version': 1,
      'activityId': widget.activityId,
      'itemIds': _sessionItems.map((item) => item.reviewId).toList(),
      'index': _index,
      'knownCount': _knownCount,
      'againCount': _againCount,
      'againIds': _againItems.map((item) => item.reviewId).toList(),
      'showMeaning': _showMeaning,
      'currentReviewSaved': _currentReviewSaved,
      'sessionId': _studySessionId,
      'elapsedSeconds': _studyClock.elapsed.inSeconds,
    });
    _checkpointQueue = _checkpointQueue.then((_) async {
      if (revision != _checkpointRevision || _finished) return;
      final preferences = await SharedPreferences.getInstance();
      if (revision == _checkpointRevision && !_finished) {
        await preferences.setString(_checkpointKey, snapshot);
      }
    });
    await _checkpointQueue;
  }

  Future<void> _clearCheckpoint() async {
    ++_checkpointRevision;
    await _checkpointQueue;
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_checkpointKey);
  }

  Future<void> _answer(ReviewRating rating) async {
    if (_isSaving || _isLoading) return;
    setState(() => _isSaving = true);

    try {
      final item = _sessionItems[_index];
      final reviewId = item.reviewId;

      // If saving the activity completion previously failed, do not apply
      // the same review rating twice when the learner retries.
      if (!_currentReviewSaved) {
        final previous = _reviewStates[reviewId] ??
            WordReviewState(wordId: reviewId);
        final nextReview = previous.review(rating, DateTime.now());
        await widget.repository.saveWordReview(nextReview);
        _reviewStates[reviewId] = nextReview;
        _currentReviewSaved = true;

        if (rating == ReviewRating.again) {
          _againCount++;
          _againItems.add(item);
        } else {
          _knownCount++;
        }
      }

      await _saveCheckpoint();
      if (_index == _sessionItems.length - 1) {
        await widget.repository.recordLearningResult(
          sessionId: _studySessionId,
          activity: widget.activityType,
          itemsCompleted: _sessionItems.length,
          correctAnswers: _knownCount,
          completedAt: DateTime.now(),
        );
        await widget.repository.recordStudyDuration(
          sessionId: _studySessionId,
          duration: _studyClock.elapsed,
          completedAt: DateTime.now(),
        );
        final completion = await widget.repository.completeActivity(
          activity: widget.activityType,
          activityId: widget.activityId,
          completedAt: DateTime.now(),
        );
        if (!mounted) return;
        setState(() {
          _earnedXp = completion.xpAwarded;
          _alreadyRewarded = completion.alreadyRewarded;
          _totalXp = completion.progress.totalXp;
          _currentStreak = completion.progress.currentStreak;
          _finished = true;
          _isSaving = false;
        });
        await _clearCheckpoint();
      } else {
        if (!mounted) return;
        setState(() {
          _index++;
          _showMeaning = false;
          _currentReviewSaved = false;
          _isSaving = false;
        });
        await _saveCheckpoint();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'İlerleme kaydedilemedi. İnternet gerekmiyor; depolama alanını '
            'kontrol edip tekrar deneyebilirsin.',
          ),
        ),
      );
    }
  }

  Future<void> _startAgainReview() async {
    if (_againItems.isEmpty) return;
    final missedIds = _againItems.map((item) => item.reviewId).toSet();
    final missedWordIds = _againItems.map((item) => item.word.id).toSet();
    final missedWords = widget.words
        .where((word) => missedWordIds.contains(word.id))
        .toList(growable: false);

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VocabularySessionScreen(
          words: missedWords,
          reviewIds: missedIds,
          repository: widget.repository,
          // Reuse the activity ID so a retry cannot award the lesson XP twice.
          activityId: widget.activityId,
          activityType: widget.activityType,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_sessionItems.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Kelime çalışması')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.menu_book_outlined, size: 52),
                const SizedBox(height: 16),
                const Text(
                  'Bu oturumda gösterilecek kelime yok.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Kelime havuzuna içerik eklendiğinde tekrar deneyebilirsin.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Geri dön'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (_finished) {
      return Scaffold(
        appBar: AppBar(title: const Text('Çalışma tamamlandı')),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.emoji_events_rounded, size: 64),
                const SizedBox(height: 18),
                const Text(
                  'Harika, oturumu tamamladın!',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                Text(
                  '${_sessionItems.map((item) => item.word.id).toSet().length} kelime ve ${_sessionItems.length} anlamı gözden geçirdin.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: _knownCount / _sessionItems.length,
                    minHeight: 9,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Doğru yanıt oranı: ${(_knownCount / _sessionItems.length * 100).round()}%',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 18),
                Card(
                  elevation: 0,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        ResultMetric(
                          label: 'Bildim',
                          value: '$_knownCount',
                          icon: Icons.check_circle_outline,
                        ),
                        ResultMetric(
                          label: 'Tekrar',
                          value: '$_againCount',
                          icon: Icons.replay_rounded,
                        ),
                        ResultMetric(
                          label: 'Kazanılan XP',
                          value: '+$_earnedXp',
                          icon: Icons.bolt_rounded,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Toplam XP: $_totalXp  •  Günlük seri: $_currentStreak gün',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Çalışma süresi: ${_studyClock.elapsed.inMinutes} dk '
                  '${_studyClock.elapsed.inSeconds.remainder(60)} sn',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (_alreadyRewarded)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Bu ders için bugünkü XP ödülünü daha önce aldın.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                if (_againItems.isNotEmpty) ...[
                  const SizedBox(height: 26),
                  Row(
                    children: [
                      const Icon(Icons.replay_circle_filled_outlined),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Yeniden çalışılacak anlamlar',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Chip(label: Text('${_againItems.length}')),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Bu anlamları tekrar işaretledin. İstersen yalnızca bunları yeniden çalışabilirsin.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  for (final missed in _againItems)
                    Card(
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        title: Text(
                          missed.word.word,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            '${missed.meaning}\n${missed.translation}',
                          ),
                        ),
                        leading: const Icon(Icons.refresh_rounded),
                      ),
                    ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: _startAgainReview,
                    icon: const Icon(Icons.replay_rounded),
                    label: const Text('Yanlışları yeniden çalış'),
                  ),
                ] else ...[
                  const SizedBox(height: 18),
                  Card(
                    elevation: 0,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_outline),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Harika! Yeniden çalışman gereken bir anlam kalmadı.',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('Ana ekrana dön'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final item = _sessionItems[_index];
    final word = item.word;
    final difficulty = WordDifficultyAssessment.fromState(
      _reviewStates[item.reviewId] ?? WordReviewState(wordId: item.reviewId),
    );
    final difficultyLabel = switch (difficulty.level) {
      WordDifficultyLevel.newWord => 'Henüz ölçülmedi',
      WordDifficultyLevel.easy => 'Kolay',
      WordDifficultyLevel.medium => 'Orta',
      WordDifficultyLevel.hard => 'Zor',
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.activityType == LearningActivityType.vocabularyReview
            ? 'Kelime tekrarı'
            : 'Kelime çalışması'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'İÇERİK ${_index + 1} / ${_sessionItems.length}',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: (_index + 1) / _sessionItems.length,
            ),
            const SizedBox(height: 24),
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 34,
                ),
                child: Column(
                  children: [
                    Text(
                      'KELİME ZORLUĞU: $difficultyLabel',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: Theme.of(context).colorScheme.secondary,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      item.partOfSpeech.toUpperCase(),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      word.word,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (_showMeaning) ...[
                      Text(
                        item.meaning,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        item.example,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 18),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.translation,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ] else
                      const Text(
                        'Anlamını hatırlamaya çalış.',
                        textAlign: TextAlign.center,
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            if (!_showMeaning)
              FilledButton(
                onPressed: () {
                  setState(() => _showMeaning = true);
                  _saveCheckpoint();
                },
                child: const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text('Anlamını göster'),
                ),
              )
            else ...[
              OutlinedButton.icon(
                onPressed: _isSaving ? null : () => _answer(ReviewRating.again),
                icon: const Icon(Icons.replay_rounded),
                label: const Padding(
                  padding: EdgeInsets.all(11),
                  child: Text('Tekrar etmeliyim'),
                ),
              ),
              const SizedBox(height: 7),
              OutlinedButton(
                onPressed: _isSaving ? null : () => _answer(ReviewRating.hard),
                child: const Padding(
                  padding: EdgeInsets.all(11),
                  child: Text('Zor hatırladım'),
                ),
              ),
              const SizedBox(height: 7),
              FilledButton(
                onPressed: _isSaving ? null : () => _answer(ReviewRating.good),
                child: const Padding(
                  padding: EdgeInsets.all(11),
                  child: Text('Hatırladım'),
                ),
              ),
              const SizedBox(height: 7),
              FilledButton.tonal(
                onPressed: _isSaving ? null : () => _answer(ReviewRating.easy),
                child: const Padding(
                  padding: EdgeInsets.all(11),
                  child: Text('Çok kolaydı'),
                ),
              ),
            ],
          ],
          ),
        ),
      ),
    );
  }
}
