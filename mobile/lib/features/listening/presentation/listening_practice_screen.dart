import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../learning_engine.dart';
import '../../../learning_session_clock.dart';
import '../../../models/listening_content.dart';
import '../../../progress_repository.dart';
import 'listening_audio_controls.dart';

typedef ListeningAudioBuilder = Widget Function(ListeningExercise exercise);

class ListeningPracticeScreen extends StatefulWidget {
  const ListeningPracticeScreen({
    super.key,
    required this.exercise,
    required this.repository,
    this.audioControlsBuilder,
  });

  final ListeningExercise exercise;
  final ProgressRepository repository;
  final ListeningAudioBuilder? audioControlsBuilder;

  @override
  State<ListeningPracticeScreen> createState() => _ListeningPracticeScreenState();
}

class _ListeningPracticeScreenState extends State<ListeningPracticeScreen>
    with WidgetsBindingObserver {
  late ListeningQuizSession _session;
  late String _sessionId;
  static const String _checkpointPrefix = 'wordmaster.listening_checkpoint.v1.';
  final StudySessionClock _clock = StudySessionClock();
  bool _saving = false;
  bool _loadingCheckpoint = true;
  Future<void> _checkpointWriteQueue = Future<void>.value();
  int _checkpointRevision = 0;
  bool _finished = false;
  int _xp = 0;
  int _totalXp = 0;

  @override
  void initState() {
    super.initState();
    _session = ListeningQuizSession(widget.exercise);
    _sessionId = _newSessionId();
    WidgetsBinding.instance.addObserver(this);
    _clock.start();
    _restoreCheckpoint();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _clock.resume();
    } else {
      _clock.pause();
      _saveCheckpoint();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock.pause();
    _saveCheckpoint();
    super.dispose();
  }

  String _newSessionId() =>
      'listening:${widget.exercise.id}:${DateTime.now().microsecondsSinceEpoch}';

  String get _checkpointKey => '$_checkpointPrefix${widget.exercise.id}';

  Future<void> _restoreCheckpoint() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(_checkpointKey);
      if (!mounted) return;
      if (raw != null) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is! Map) {
            throw const FormatException('Invalid checkpoint envelope.');
          }
          final envelope = Map<String, dynamic>.from(decoded);
          final sessionId = envelope['sessionId'];
          final elapsedSeconds = envelope['elapsedSeconds'];
          if (sessionId is! String || sessionId.isEmpty ||
              elapsedSeconds is! int || elapsedSeconds < 0 || elapsedSeconds > 86400) {
            throw const FormatException('Invalid checkpoint metadata.');
          }
          final restored = ListeningQuizSession.fromSnapshot(
            widget.exercise,
            envelope['session'],
          );
          if (restored.isComplete) {
            await preferences.remove(_checkpointKey);
          } else {
            _session = restored;
            _sessionId = sessionId;
            _clock.pause();
            _clock.restoreElapsed(Duration(seconds: elapsedSeconds));
            _clock.resume();
          }
        } catch (_) {
          await preferences.remove(_checkpointKey);
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Önceki dinleme ilerlemesi yüklenemedi. Yeni oturum başlatıldı.')),
        );
      }
    }
    if (!mounted) return;
    setState(() => _loadingCheckpoint = false);
  }

  Future<void> _saveCheckpoint() {
    if (_finished || _saving || _loadingCheckpoint || _session.isComplete) {
      return Future<void>.value();
    }

    // Capture the complete state before waiting for disk access. Serializing
    // writes prevents a slower, older save from replacing a newer checkpoint.
    final revision = ++_checkpointRevision;
    final encoded = jsonEncode({
      'sessionId': _sessionId,
      'elapsedSeconds': _clock.elapsed.inSeconds.clamp(0, 86400),
      'session': _session.toSnapshot(),
    });

    final write = _checkpointWriteQueue.then((_) async {
      if (revision != _checkpointRevision) return;
      final preferences = await SharedPreferences.getInstance();
      if (revision != _checkpointRevision) return;
      final saved = await preferences.setString(_checkpointKey, encoded);
      if (!saved && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dinleme ilerlemesi cihaza kaydedilemedi.')),
        );
      }
    });

    _checkpointWriteQueue = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return write.catchError((Object _) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dinleme ilerlemesi kaydedilemedi.')),
        );
      }
    });
  }

  Future<void> _advance() async {
    if (!_session.hasAnswered || _saving || _finished) return;
    final advanced = _session.advance();
    if (advanced) {
      setState(() {});
      await _saveCheckpoint();
      return;
    }
    await _finish();
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
    final now = DateTime.now();
    try {
      await widget.repository.recordLearningResult(
        sessionId: _sessionId,
        activity: LearningActivityType.listeningLesson,
        itemsCompleted: _session.originalQuestionCount,
        correctAnswers: _session.correctAnswers,
        completedAt: now,
        listeningSkillResults: {
          for (final item in _session.skillResults)
            item.skill.name: GrammarTopicPerformance(topicId: item.skill.name, attempts: item.attempts, correct: item.correct),
        },
      );
      await widget.repository.recordStudyDuration(
        sessionId: _sessionId,
        duration: _clock.elapsed,
        completedAt: now,
      );
      final completion = await widget.repository.completeActivity(
        activity: LearningActivityType.listeningLesson,
        activityId: widget.exercise.id,
        completedAt: now,
      );
      await _checkpointWriteQueue;
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove(_checkpointKey);
      if (!mounted) return;
      setState(() {
        _xp = completion.xpAwarded;
        _totalXp = completion.progress.totalXp;
        _saving = false;
        _finished = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dinleme ilerlemesi kaydedilemedi. Tekrar dene.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingCheckpoint) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_finished) {
      return Scaffold(
        appBar: AppBar(title: const Text('Dinleme tamamlandı')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.emoji_events_outlined, size: 60),
                const SizedBox(height: 14),
                const Text(
                  'Dinleme çalışması tamamlandı',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text('${_session.correctAnswers} / ${_session.originalQuestionCount} doğru cevap'),
                Text('Başarı oranı: %${_session.accuracyPercent}'),
                Text('+$_xp XP • Toplam $_totalXp XP'),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Ana ekrana dön'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final question = _session.currentQuestion;
    final selectedId = _session.selectedOptionId;
    final isRetry = _session.isRetryRound;
    return Scaffold(
      appBar: AppBar(title: Text(widget.exercise.title)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            '${widget.exercise.level} • LISTENING',
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Chip(
                avatar: const Icon(Icons.record_voice_over, size: 17),
                label: Text(switch (widget.exercise.accent) {
                  'en-GB' => 'British English',
                  'en-INTL' => 'International English',
                  _ => 'American English',
                }),
                visualDensity: VisualDensity.compact,
              ),
              Chip(
                avatar: const Icon(Icons.speed, size: 17),
                label: Text(switch (widget.exercise.speechRate) {
                  'slow' => 'Yavaş konuşma',
                  'fast' => 'Hızlı konuşma',
                  _ => 'Normal hız',
                }),
                visualDensity: VisualDensity.compact,
              ),
              if (widget.exercise.speakers.isNotEmpty)
                Chip(
                  avatar: const Icon(Icons.people_alt_outlined, size: 17),
                  label: Text('${widget.exercise.speakers.length} konuşmacı'),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 12),
          widget.audioControlsBuilder?.call(widget.exercise) ??
              ListeningAudioControls(exercise: widget.exercise),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${isRetry ? 'HATA TEKRARI • ' : 'SORU '}${_session.currentIndex + 1} / ${_session.questionCount}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Text('${_session.correctAnswers} doğru'),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: (_session.currentIndex + (_session.hasAnswered ? 1 : 0)) /
                _session.questionCount,
          ),
          const SizedBox(height: 18),
          Text(
            question.prompt,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          ...question.options.map((option) {
            final selected = selectedId == option.id;
            final correct = option.id == question.correctOptionId;
            final answered = _session.hasAnswered;
            final color = !answered
                ? null
                : correct
                    ? Colors.green.withValues(alpha: 0.12)
                    : selected
                        ? Theme.of(context).colorScheme.errorContainer
                        : null;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                elevation: 0,
                color: color,
                child: ListTile(
                  title: Text(option.text),
                  trailing: !answered
                      ? Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off)
                      : correct
                          ? const Icon(Icons.check_circle, color: Colors.green)
                          : selected
                              ? const Icon(Icons.cancel_outlined)
                              : null,
                  onTap: answered
                      ? null
                      : () {
                          setState(() {
                            _session.selectOption(option.id);
                            _session.submitAnswer();
                          });
                          _saveCheckpoint();
                        },
                ),
              ),
            );
          }),
          if (_session.hasAnswered) ...[
            const SizedBox(height: 8),
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  '${_session.isCurrentAnswerCorrect ? 'Doğru!' : 'Doğru cevap: ${question.options.firstWhere((option) => option.id == question.correctOptionId).text}'}\n${_session.currentExplanation}',
                ),
              ),
            ),
            const SizedBox(height: 8),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Dinleme metnini gör'),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SelectableText(
                    widget.exercise.transcript,
                    style: const TextStyle(fontSize: 16, height: 1.5),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: !_session.hasAnswered || _saving ? null : _advance,
            child: Text(
              _saving
                  ? 'Kaydediliyor...'
                  : !_session.isRetryRound &&
                          _session.currentIndex + 1 == _session.questionCount
                      ? 'Yanlışları tekrar et veya bitir'
                      : _session.currentIndex + 1 == _session.questionCount
                          ? 'Dinlemeyi tamamla'
                          : 'Sonraki soru',
            ),
          ),
        ),
      ),
    );
  }
}
