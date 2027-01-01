import 'package:flutter/material.dart';

import '../../../learning_engine.dart';
import '../../../learning_session_clock.dart';
import '../../../models/reading_content.dart';
import '../../../progress_repository.dart';

class ReadingLessonScreen extends StatefulWidget {
  const ReadingLessonScreen({
    super.key,
    required this.lesson,
    required this.repository,
  });

  final ReadingLesson lesson;
  final ProgressRepository repository;

  @override
  State<ReadingLessonScreen> createState() => _ReadingLessonScreenState();
}

class _ReadingLessonScreenState extends State<ReadingLessonScreen>
    with WidgetsBindingObserver {
  int _index = 0;
  int? _selected;
  late List<ReadingQuestion> _sessionQuestions;
  final List<ReadingQuestion> _incorrectQuestions = [];
  int _originalQuestionCount = 0;
  bool _isRetryRound = false;
  int _correct = 0;
  final Map<ReadingSkill, int> _skillCorrect = {};
  bool _saving = false;
  bool _finished = false;
  int _xp = 0;
  int _totalXp = 0;
  late PracticeSessionResult _result;
  late final String _sessionId;
  final StudySessionClock _clock = StudySessionClock();

  @override
  void initState() {
    super.initState();
    _sessionId = '${widget.lesson.id}:${DateTime.now().microsecondsSinceEpoch}';
    _sessionQuestions = List.of(widget.lesson.questions);
    _originalQuestionCount = widget.lesson.questions.length;
    WidgetsBinding.instance.addObserver(this);
    _clock.start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _clock.resume();
    } else {
      _clock.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock.pause();
    super.dispose();
  }

  Future<void> _next() async {
    if (_selected == null || _saving) return;
    if (_index + 1 < _sessionQuestions.length) {
      setState(() {
        _index++;
        _selected = null;
      });
      return;
    }
    if (!_isRetryRound && _incorrectQuestions.isNotEmpty) {
      setState(() {
        _sessionQuestions = List.of(_incorrectQuestions);
        _incorrectQuestions.clear();
        _index = 0;
        _selected = null;
        _isRetryRound = true;
      });
      return;
    }
    _result = PracticeSessionResult(totalItems: _originalQuestionCount, correctAnswers: _correct);
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      await widget.repository.recordLearningResult(
        sessionId: _sessionId,
        activity: LearningActivityType.readingLesson,
        itemsCompleted: widget.lesson.questions.length,
        correctAnswers: _correct,
        completedAt: now,
        readingSkillResults: {
          for (final item in ReadingSkillResult.summarize(
            widget.lesson.questions,
            _skillCorrect,
          ))
            item.skill.name: GrammarTopicPerformance(
              topicId: item.skill.name,
              attempts: item.total,
              correct: item.correct,
            ),
        },
      );
      await widget.repository.recordStudyDuration(
        sessionId: _sessionId,
        duration: _clock.elapsed,
        completedAt: now,
      );
      final completion = await widget.repository.completeActivity(
        activity: LearningActivityType.readingLesson,
        activityId: widget.lesson.id,
        completedAt: now,
      );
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
        const SnackBar(content: Text('Okuma ilerlemesi kaydedilemedi. Tekrar dene.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_finished) {
      final skillResults = ReadingSkillResult.summarize(
        widget.lesson.questions,
        _skillCorrect,
      );
      return Scaffold(
        appBar: AppBar(title: const Text('Okuma tamamlandı')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.emoji_events_outlined, size: 60),
                const SizedBox(height: 14),
                const Text('Okuma çalışması tamamlandı',
                    style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
                    textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text('${_result.correctAnswers} / ${_result.totalItems} doğru cevap'),
                Text('Başarı oranı: %${_result.accuracyPercent}'),
                if (skillResults.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text('Okuma becerilerine göre sonuç',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  ...skillResults.map((item) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Expanded(child: Text(item.skill.label)),
                            Text('${item.correct}/${item.total} • %${item.accuracyPercent}'),
                          ],
                        ),
                      )),
                ],
                if (_result.isPerfect) const Text('Mükemmel sonuç!'),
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

    final question = _sessionQuestions[_index];
    return Scaffold(
      appBar: AppBar(title: Text(widget.lesson.title)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('${widget.lesson.level} • OKUMA',
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              )),
          const SizedBox(height: 12),
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: SelectableText(widget.lesson.passage,
                  style: const TextStyle(fontSize: 17, height: 1.65)),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${_isRetryRound ? 'HATA TEKRARI • ' : 'SORU '}${_index + 1} / ${_sessionQuestions.length}',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              Text('$_correct doğru'),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: (_index + (_selected == null ? 0 : 1)) /
                _sessionQuestions.length,
          ),
          const SizedBox(height: 16),
          Chip(
            avatar: const Icon(Icons.auto_awesome, size: 16),
            label: Text(question.skill.label),
            visualDensity: VisualDensity.compact,
          ),
          const SizedBox(height: 6),
          Text(question.prompt,
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          ...List.generate(question.options.length, (index) {
            final selected = _selected == index;
            final correct = PracticeAnswerEvaluator.choice(selectedIndex: index, correctIndex: question.correctIndex);
            final color = _selected == null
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
                  title: Text(question.options[index]),
                  trailing: _selected == null
                      ? const Icon(Icons.circle_outlined)
                      : correct
                          ? const Icon(Icons.check_circle, color: Colors.green)
                          : selected
                              ? const Icon(Icons.cancel_outlined)
                              : null,
                  onTap: _selected != null
                      ? null
                      : () => setState(() {
                            _selected = index;
                            if (!_isRetryRound) {
                              if (correct) {
                                _correct++;
                                _skillCorrect.update(
                                  question.skill,
                                  (value) => value + 1,
                                  ifAbsent: () => 1,
                                );
                              } else {
                                _incorrectQuestions.add(question);
                              }
                            }
                          }),
                ),
              ),
            );
          }),
          if (_selected != null) ...[
            const SizedBox(height: 8),
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  '${PracticeAnswerEvaluator.choice(selectedIndex: _selected, correctIndex: question.correctIndex) ? 'Doğru!' : 'Doğru cevap: ${question.options[question.correctIndex]}'}\n${question.explanation}',
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: FilledButton(
          onPressed: _selected == null || _saving ? null : _next,
          child: Text(_saving
              ? 'Kaydediliyor...'
              : !_isRetryRound &&
                      _index + 1 == _sessionQuestions.length &&
                      _incorrectQuestions.isNotEmpty
                  ? 'Yanlışları tekrar et'
                  : _index + 1 == _sessionQuestions.length
                      ? 'Okumayı tamamla'
                      : 'Sonraki soru'),
        ),
      ),
    );
  }
}
