import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter/material.dart';

import '../../../models/study_content.dart';
import '../../../learning_engine.dart';
import '../../../progress_repository.dart';

class VocabularyMatchingPair {
  const VocabularyMatchingPair({
    required this.id,
    required this.prompt,
    required this.answer,
  });
  final String id;
  final String prompt;
  final String answer;
}

class VocabularyMatchingPlanner {
  const VocabularyMatchingPlanner._();

  static List<VocabularyMatchingPair> build(Iterable<StudyWord> words) {
    final pairs = <VocabularyMatchingPair>[];
    final prompts = <String>{};
    final answers = <String>{};
    for (final word in words) {
      if (word.senses.isEmpty) {
        _add(pairs, prompts, answers, VocabularyMatchingPair(
          id: word.id, prompt: word.word.trim(), answer: word.translation.trim(),
        ));
      } else {
        for (final sense in word.senses) {
          _add(pairs, prompts, answers, VocabularyMatchingPair(
            id: sense.id,
            prompt: '${word.word} — ${sense.meaning}',
            answer: sense.translation.trim(),
          ));
        }
      }
    }
    return List.unmodifiable(pairs);
  }

  static void _add(List<VocabularyMatchingPair> pairs, Set<String> prompts,
      Set<String> answers, VocabularyMatchingPair pair) {
    final promptKey = pair.prompt.toLowerCase();
    final answerKey = pair.answer.toLowerCase();
    if (pair.id.trim().isEmpty || pair.prompt.trim().isEmpty ||
        pair.answer.isEmpty || !prompts.add(promptKey) ||
        !answers.add(answerKey)) return;
    pairs.add(pair);
  }
}

class VocabularyMatchingPracticeScreen extends StatefulWidget {
  const VocabularyMatchingPracticeScreen({
    super.key,
    required this.words,
    required this.repository,
    required this.activityId,
  });
  final List<StudyWord> words;
  final ProgressRepository repository;
  final String activityId;

  @override
  State<VocabularyMatchingPracticeScreen> createState() =>
      _VocabularyMatchingPracticeScreenState();
}

class _VocabularyMatchingPracticeScreenState
    extends State<VocabularyMatchingPracticeScreen> with WidgetsBindingObserver {
  late final List<VocabularyMatchingPair> _pairs;
  late final List<List<int>> _rounds;
  late final List<List<int>> _rightOrder;
  int _roundIndex = 0;
  int _selectedLeft = -1;
  final Map<int, int> _matches = <int, int>{};
  int _correctRounds = 0;
  int _correctPairs = 0;
  bool _roundChecked = false;
  bool _sessionFinished = false;
  bool _isSaving = false;
  bool _isLoading = true;
  late final String _checkpointKey;
  Future<void> _checkpointQueue = Future<void>.value();
  int _checkpointRevision = 0;
  int _earnedXp = 0;
  int _totalXp = 0;

  @override
  void initState() {
    super.initState();
    _pairs = VocabularyMatchingPlanner.build(widget.words);
    final rounds = <List<int>>[];
    for (var start = 0; start < _pairs.length; start += 4) {
      final end = min(start + 4, _pairs.length);
      rounds.add(List.unmodifiable(
        List<int>.generate(end - start, (i) => start + i),
      ));
    }
    _rounds = List.unmodifiable(rounds);
    final random = Random();
    _rightOrder = _rounds.map((round) {
      return List<int>.of(round)..shuffle(random);
    }).toList(growable: false);
    _checkpointKey = 'vocabulary_matching_v1:${widget.activityId}';
    WidgetsBinding.instance.addObserver(this);
    _restoreCheckpoint();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _saveCheckpoint();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (!_sessionFinished) _saveCheckpoint();
    super.dispose();
  }

  Future<void> _restoreCheckpoint() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_checkpointKey);
    if (raw != null) {
      try {
        final data = jsonDecode(raw);
        final ids = _pairs.map((pair) => pair.id).toList();
        final roundIndex = data['roundIndex'];
        final rightOrder = data['rightOrder'];
        final matches = data['matches'];
        final selectedLeft = data['selectedLeft'];
        final correctRounds = data['correctRounds'];
        final correctPairs = data['correctPairs'];
        if (data is! Map<String, dynamic> ||
            data['version'] != 1 ||
            data['activityId'] != widget.activityId ||
            jsonEncode(data['pairIds']) != jsonEncode(ids) ||
            roundIndex is! int || roundIndex < 0 || roundIndex >= _rounds.length ||
            rightOrder is! List || rightOrder.length != _rounds.length ||
            matches is! List || selectedLeft is! int ||
            correctRounds is! int || correctPairs is! int ||
            correctRounds < 0 || correctRounds > _rounds.length ||
            correctPairs < 0 || correctPairs > _pairs.length) {
          throw const FormatException('Invalid matching checkpoint.');
        }
        for (var i = 0; i < _rounds.length; i++) {
          final order = rightOrder[i];
          if (order is! List ||
              order.length != _rounds[i].length ||
              order.any((value) => value is! int || !_rounds[i].contains(value)) ||
              order.toSet().length != _rounds[i].length) {
            throw const FormatException('Invalid matching order.');
          }
          _rightOrder[i]
            ..clear()
            ..addAll(order.cast<int>());
        }
        _roundIndex = roundIndex;
        _selectedLeft = selectedLeft == -1 ||
                _currentRound.contains(selectedLeft)
            ? selectedLeft
            : -1;
        _correctRounds = correctRounds;
        _correctPairs = correctPairs;
        _roundChecked = data['roundChecked'] == true;
        _matches.clear();
        for (final entry in matches) {
          if (entry is! List || entry.length != 2 ||
              entry[0] is! int || entry[1] is! int ||
              !_currentRound.contains(entry[0]) ||
              !_currentRound.contains(entry[1]) ||
              _matches.containsKey(entry[0]) ||
              _matches.containsValue(entry[1])) {
            throw const FormatException('Invalid matching pairs.');
          }
          _matches[entry[0] as int] = entry[1] as int;
        }
        if (_roundChecked && !_complete) {
          throw const FormatException('Incomplete checked round.');
        }
      } catch (_) {
        await preferences.remove(_checkpointKey);
        _roundIndex = 0;
        _selectedLeft = -1;
        _matches.clear();
        _correctRounds = 0;
        _correctPairs = 0;
        _roundChecked = false;
        for (var i = 0; i < _rounds.length; i++) {
          _rightOrder[i]
            ..clear()
            ..addAll(_rounds[i]);
          _rightOrder[i].shuffle(Random());
        }
      }
    }
    if (!mounted) return;
    setState(() => _isLoading = false);
  }

  void _saveCheckpoint() {
    if (_isLoading || _sessionFinished || _pairs.length < 2) return;
    final revision = ++_checkpointRevision;
    final snapshot = jsonEncode({
      'version': 1,
      'activityId': widget.activityId,
      'pairIds': _pairs.map((pair) => pair.id).toList(),
      'roundIndex': _roundIndex,
      'rightOrder': _rightOrder,
      'selectedLeft': _selectedLeft,
      'matches': _matches.entries.map((entry) => [entry.key, entry.value]).toList(),
      'roundChecked': _roundChecked,
      'correctRounds': _correctRounds,
      'correctPairs': _correctPairs,
    });
    _checkpointQueue = _checkpointQueue.then((_) async {
      if (revision != _checkpointRevision || _sessionFinished) return;
      final preferences = await SharedPreferences.getInstance();
      if (revision == _checkpointRevision && !_sessionFinished) {
        await preferences.setString(_checkpointKey, snapshot);
      }
    });
  }

  Future<void> _clearCheckpoint() async {
    _checkpointRevision++;
    await _checkpointQueue;
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_checkpointKey);
  }

  List<int> get _currentRound => _rounds[_roundIndex];
  List<int> get _currentRightOrder => _rightOrder[_roundIndex];
  bool get _complete => _matches.length == _currentRound.length;
  bool get _roundCorrect =>
      _currentRound.every((index) => _matches[index] == index);

  void _chooseLeft(int index) {
    if (_roundChecked) return;
    setState(() => _selectedLeft = index);
    _saveCheckpoint();
  }

  void _chooseRight(int pairIndex) {
    if (_roundChecked || _selectedLeft < 0) return;
    if (_matches.entries.any((entry) =>
        entry.value == pairIndex && entry.key != _selectedLeft)) return;
    setState(() {
      _matches[_selectedLeft] = pairIndex;
      _selectedLeft = -1;
    });
    _saveCheckpoint();
  }

  void _checkRound() {
    if (!_complete || _roundChecked) return;
    setState(() {
      _roundChecked = true;
      if (_roundCorrect) _correctRounds++;
      _correctPairs += _currentRound
          .where((index) => _matches[index] == index)
          .length;
    });
    _saveCheckpoint();
  }

  Future<void> _nextRound() async {
    if (!_roundChecked || _isSaving) return;
    if (_roundIndex < _rounds.length - 1) {
      setState(() {
        _roundIndex++;
        _selectedLeft = -1;
        _matches.clear();
        _roundChecked = false;
      });
      _saveCheckpoint();
      return;
    }
    setState(() => _isSaving = true);
    try {
      await widget.repository.recordLearningResult(
        sessionId: '${widget.activityId}_results',
        activity: LearningActivityType.vocabularyMatchingPractice,
        itemsCompleted: _pairs.length,
        correctAnswers: _correctPairs,
        completedAt: DateTime.now(),
      );
      final completion = await widget.repository.completeActivity(
        activity: LearningActivityType.vocabularyMatchingPractice,
        activityId: widget.activityId,
        completedAt: DateTime.now(),
      );
      if (!mounted) return;
      await _clearCheckpoint();
      if (!mounted) return;
      setState(() {
        _earnedXp = completion.xpAwarded;
        _totalXp = completion.progress.totalXp;
        _sessionFinished = true;
        _isSaving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('İlerleme kaydedilemedi. Tekrar deneyebilirsin.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final finished = _sessionFinished;
    final sessionResult = PracticeSessionResult(
      totalItems: _pairs.length,
      correctAnswers: _correctPairs,
    );
    if (_pairs.length < 2) {
      return Scaffold(
        appBar: AppBar(title: const Text('Kelime eşleştirme')),
        body: const Center(child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Eşleştirme için en az iki farklı kelime ve Türkçe karşılık gerekiyor.',
            textAlign: TextAlign.center,
          ),
        )),
      );
    }
    if (finished) {
      return Scaffold(
        appBar: AppBar(title: const Text('Eşleştirme tamamlandı')),
        body: Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.emoji_events_outlined, size: 58),
            const SizedBox(height: 16),
            Text('Çalışma tamamlandı', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text('Tam doğru turlar: $_correctRounds / ${_rounds.length}',
                style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text('Doğruluk: ${sessionResult.accuracyPercent}%'),
            Text('Kazanılan XP: $_earnedXp • Toplam XP: $_totalXp'),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Kelime kütüphanesine dön'),
            ),
          ]),
        )),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Kelime eşleştirme')),
      body: SafeArea(child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LinearProgressIndicator(value: (_roundIndex + 1) / _rounds.length),
          const SizedBox(height: 10),
          Text('Tur ${_roundIndex + 1} / ${_rounds.length}'),
          const SizedBox(height: 20),
          Text('İngilizce kelimeyi Türkçe karşılığıyla eşleştir.',
              style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          Expanded(child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Column(children: [
                const Text('İngilizce',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                for (final index in _currentRound)
                  _buildChoice(context,
                    label: _pairs[index].prompt,
                    selected: _selectedLeft == index,
                    correct: _roundChecked && _matches[index] == index,
                    incorrect: _roundChecked && _matches[index] != index,
                    enabled: !_roundChecked,
                    onPressed: () => _chooseLeft(index)),
              ])),
              const SizedBox(width: 8),
              Expanded(child: Column(children: [
                const Text('Türkçe',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                for (final index in _currentRightOrder)
                  _buildChoice(context,
                    label: _pairs[index].answer,
                    selected: false,
                    correct: _roundChecked && _matches.entries.any(
                      (entry) => entry.key == index && entry.value == index),
                    incorrect: false,
                    enabled: !_roundChecked && !_matches.containsValue(index),
                    onPressed: () => _chooseRight(index)),
              ])),
            ],
          )),
          if (_roundChecked) ...[
            Text(_roundCorrect ? 'Tüm eşleştirmeler doğru!' :
              'Bazı eşleştirmeler yanlış. Doğru eşleştirmeler yeşil gösteriliyor.',
              style: theme.textTheme.titleSmall?.copyWith(
                color: _roundCorrect ? theme.colorScheme.primary :
                  theme.colorScheme.error,
                fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
          ],
          if (!_roundChecked)
            FilledButton(
              onPressed: _complete ? _checkRound : null,
              child: const Text('Eşleştirmeleri kontrol et'))
          else
            FilledButton(
              onPressed: _nextRound,
              child: _isSaving
                  ? const SizedBox(
                      height: 18, width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_roundIndex == _rounds.length - 1
                      ? 'Çalışmayı bitir' : 'Sonraki tur')),
          TextButton(
            onPressed: _roundChecked ? null : () {
              setState(() {
                _matches.clear();
                _selectedLeft = -1;
              });
              _saveCheckpoint();
            },
            child: const Text('Turu sıfırla')),
        ]),
      )),
    );
  }

  Widget _buildChoice(BuildContext context, {
    required String label,
    required bool selected,
    required bool correct,
    required bool incorrect,
    required bool enabled,
    required VoidCallback onPressed,
  }) {
    final theme = Theme.of(context);
    final color = correct ? theme.colorScheme.primaryContainer :
      incorrect ? theme.colorScheme.errorContainer :
      selected ? theme.colorScheme.secondaryContainer : null;
    return Padding(
      padding: const EdgeInsets.only(top: 9),
      child: SizedBox(width: double.infinity, child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          backgroundColor: color,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 13),
          side: BorderSide(
            color: selected ? theme.colorScheme.primary :
              theme.colorScheme.outlineVariant,
            width: selected ? 2 : 1)),
        onPressed: enabled ? onPressed : null,
        child: Text(label, textAlign: TextAlign.center),
      )),
    );
  }
}
