// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../../learning_engine.dart';
import '../../../learning_session_clock.dart';
import '../../../models/grammar_lesson.dart';
import '../../../progress_repository.dart';

class GrammarLessonScreen extends StatefulWidget {
  const GrammarLessonScreen({
    super.key,
    required this.lesson,
    required this.repository,
  });

  final GrammarLesson lesson;
  final ProgressRepository repository;

  @override
  State<GrammarLessonScreen> createState() => _GrammarLessonScreenState();
}

class _GrammarLessonScreenState extends State<GrammarLessonScreen>
    with WidgetsBindingObserver {
  int _questionIndex = 0;
  int? _selectedIndex;
  int _correctAnswers = 0;
  bool _finished = false;
  bool _isSaving = false;
  int _earnedXp = 0;
  int _totalXp = 0;
  final StudySessionClock _studyClock = StudySessionClock();
  late final String _studySessionId;

  @override
  void initState() {
    super.initState();
    _studySessionId = '${widget.lesson.id}:${DateTime.now().microsecondsSinceEpoch}';
    WidgetsBinding.instance.addObserver(this);
    _studyClock.start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _studyClock.resume();
    } else {
      _studyClock.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _studyClock.pause();
    super.dispose();
  }

  GrammarQuestion get _question =>
      widget.lesson.questions[_questionIndex];

  bool get _answered => _selectedIndex != null;

  void _selectAnswer(int index) {
    if (_answered || _isSaving) return;
    setState(() {
      _selectedIndex = index;
      if (index == _question.correctIndex) _correctAnswers++;
    });
  }

  void _nextQuestion() {
    if (!_answered || _isSaving) return;
    if (_questionIndex + 1 < widget.lesson.questions.length) {
      setState(() {
        _questionIndex++;
        _selectedIndex = null;
      });
    } else {
      _completeLesson();
    }
  }

  Future<void> _completeLesson() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      await widget.repository.recordLearningResult(
        sessionId: _studySessionId,
        activity: LearningActivityType.grammarLesson,
        itemsCompleted: widget.lesson.questions.length,
        correctAnswers: _correctAnswers,
        completedAt: DateTime.now(),
        grammarTopicId: widget.lesson.id,
      );
      await widget.repository.recordStudyDuration(
        sessionId: _studySessionId,
        duration: _studyClock.elapsed,
        completedAt: DateTime.now(),
      );
      final completion = await widget.repository.completeActivity(
        activity: LearningActivityType.grammarLesson,
        activityId: widget.lesson.id,
        completedAt: DateTime.now(),
      );
      if (!mounted) return;
      setState(() {
        _earnedXp = completion.xpAwarded;
        _totalXp = completion.progress.totalXp;
        _finished = true;
        _isSaving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('İlerleme kaydedilemedi. Tekrar dene.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_finished) {
      return Scaffold(
        appBar: AppBar(title: const Text('Gramer dersi tamamlandı')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.workspace_premium_outlined, size: 64),
                const SizedBox(height: 16),
                const Text(
                  'Dersi tamamladın!',
                  style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                Text(
                  '$_correctAnswers / ${widget.lesson.questions.length} doğru cevap',
                ),
                const SizedBox(height: 8),
                Text('+$_earnedXp XP  •  Toplam $_totalXp XP'),
                const SizedBox(height: 22),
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

    final questionProgress =
        (_questionIndex + (_answered ? 1 : 0)) /
            widget.lesson.questions.length;
    return Scaffold(
      appBar: AppBar(title: Text(widget.lesson.title)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            '${widget.lesson.level} • GRAMER',
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            widget.lesson.explanation,
            style: const TextStyle(fontSize: 16, height: 1.5),
          ),
          const SizedBox(height: 12),
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Örnekler',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  ...widget.lesson.examples.map(
                    (example) => Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Text(example),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'SORU ${_questionIndex + 1} / ${widget.lesson.questions.length}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Text('$_correctAnswers doğru'),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: questionProgress),
          const SizedBox(height: 16),
          Text(
            _question.prompt,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          ...List.generate(_question.options.length, (index) {
            final isCorrect = index == _question.correctIndex;
            final isSelected = index == _selectedIndex;
            final color = !_answered
                ? null
                : isCorrect
                    ? Colors.green.withValues(alpha: 0.12)
                    : isSelected
                        ? Theme.of(context).colorScheme.errorContainer
                        : null;
            return Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Card(
                elevation: 0,
                color: color,
                child: ListTile(
                  onTap: () => _selectAnswer(index),
                  title: Text(_question.options[index]),
                  trailing: !_answered
                      ? const Icon(Icons.circle_outlined)
                      : isCorrect
                          ? const Icon(Icons.check_circle, color: Colors.green)
                          : isSelected
                              ? const Icon(Icons.cancel_outlined)
                              : null,
                ),
              ),
            );
          }),
          if (_answered) ...[
            const SizedBox(height: 8),
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  '${_selectedIndex == _question.correctIndex ? 'Doğru!' : 'Doğru cevap: ${_question.options[_question.correctIndex]}'}\n${_question.explanation}',
                  style: const TextStyle(height: 1.4),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: !_answered || _isSaving ? null : _nextQuestion,
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Text(
                _isSaving
                    ? 'Kaydediliyor...'
                    : _questionIndex + 1 == widget.lesson.questions.length
                        ? 'Dersi tamamla'
                        : 'Sonraki soru',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
