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
  String _textAnswer = '';
  final List<String> _orderedTokens = <String>[];
  final Map<int, int> _matchSelections = <int, int>{};
  int? _selectedMatchLeft;
  final TextEditingController _answerController = TextEditingController();
  int _correctAnswers = 0;
  bool _finished = false;
  bool _isSaving = false;
  bool _reviewingMistakes = false;
  final Set<int> _wrongQuestionIndices = <int>{};
  late final List<GrammarQuestion> _mistakeQuestions;
  int _earnedXp = 0;
  int _totalXp = 0;
  final StudySessionClock _studyClock = StudySessionClock();
  late final String _studySessionId;

  @override
  void initState() {
    debugPrint('GRAMMAR_DIAG: initState entered');
    super.initState();
    debugPrint('GRAMMAR_DIAG: initState super completed');
    _studySessionId = '${widget.lesson.id}:${DateTime.now().microsecondsSinceEpoch}';
    _mistakeQuestions = <GrammarQuestion>[];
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
    _answerController.dispose();
    super.dispose();
  }

  List<GrammarQuestion> get _activeQuestions => _reviewingMistakes
      ? _mistakeQuestions
      : widget.lesson.questions;

  GrammarQuestion get _question => _activeQuestions[_questionIndex];

  bool get _answered {
    if (_question.type == GrammarExerciseType.multipleChoice) return _selectedIndex != null;
    if (_question.type == GrammarExerciseType.matching) {
      return _matchSelections.length == _question.matchingPairs.length;
    }
    return _textAnswer.trim().isNotEmpty;
  }

  bool get _isCorrect {
    if (_question.type == GrammarExerciseType.multipleChoice) {
      return PracticeAnswerEvaluator.choice(selectedIndex: _selectedIndex, correctIndex: _question.correctIndex);
    }
    if (_question.type == GrammarExerciseType.matching) {
      return PracticeAnswerEvaluator.matching(selections: _matchSelections, pairCount: _question.matchingPairs.length);
    }
    return PracticeAnswerEvaluator.text(answer: _textAnswer, acceptedAnswers: [_question.expectedAnswer ?? '', ..._question.acceptedAnswers]);
  }

  void _selectMatchRight(int rightIndex) {
    final leftIndex = _selectedMatchLeft;
    if (leftIndex == null || _answered || _isSaving) return;
    setState(() {
      _matchSelections[leftIndex] = rightIndex;
      _selectedMatchLeft = null;
    });
  }

  void _selectAnswer(int index) {
    if (_answered || _isSaving) return;
    setState(() => _selectedIndex = index);
  }

  void _nextQuestion() {
    if (!_answered || _isSaving) return;
    if (!_reviewingMistakes) {
      if (_isCorrect) {
        _correctAnswers++;
      } else {
        _wrongQuestionIndices.add(_questionIndex);
      }
    }
    if (_questionIndex + 1 < _activeQuestions.length) {
      setState(() {
        _questionIndex++;
        _selectedIndex = null;
        _textAnswer = '';
        _orderedTokens.clear();
        _matchSelections.clear();
        _selectedMatchLeft = null;
        _answerController.clear();
      });
    } else if (_reviewingMistakes) {
      setState(() => _finished = true);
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
        _isSaving = false;
        if (_wrongQuestionIndices.isEmpty) {
          _finished = true;
        } else {
          _mistakeQuestions
            ..clear()
            ..addAll(_wrongQuestionIndices.map(
              (index) => widget.lesson.questions[index],
            ));
          _reviewingMistakes = true;
          _questionIndex = 0;
          _selectedIndex = null;
        }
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
    debugPrint('GRAMMAR_DIAG: build entered');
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
                if (_wrongQuestionIndices.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text('${_wrongQuestionIndices.length} yanlış soru tekrar edildi.'),
                ],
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

    debugPrint('GRAMMAR_DIAG: build preparing question');
    final activeCount = _activeQuestions.length;
    final questionProgress =
        (_questionIndex + (_answered ? 1 : 0)) / activeCount;
    debugPrint('GRAMMAR_DIAG: before app bar');
    final appBar = AppBar(title: Text(widget.lesson.title));
    debugPrint('GRAMMAR_DIAG: app bar constructed');
    final body = ListView(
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
          if (_reviewingMistakes)
            Card(
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Hata tekrarı: Yanlış cevapladığın soruları yeniden çöz. Bu tur ek XP veya ikinci bir başarı kaydı oluşturmaz.',
                ),
              ),
            ),
          const SizedBox(height: 12),
          if (!_reviewingMistakes)
            Text(
              widget.lesson.explanation,
            style: const TextStyle(fontSize: 16, height: 1.5),
          ),
          if (!_reviewingMistakes) const SizedBox(height: 12),
          if (!_reviewingMistakes)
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
          if (!_reviewingMistakes) const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_reviewingMistakes ? 'HATA TEKRARI' : 'SORU'} ${_questionIndex + 1} / $activeCount',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Text(_reviewingMistakes
                  ? 'Yanlışları pekiştir'
                  : '$_correctAnswers doğru'),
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
          if (_question.type == GrammarExerciseType.multipleChoice)
            ...List.generate(_question.options.length, (index) {
              final isCorrect = index == _question.correctIndex;
              final isSelected = index == _selectedIndex;
              final color = !_answered ? null : isCorrect
                  ? Colors.green.withValues(alpha: 0.12)
                  : isSelected ? Theme.of(context).colorScheme.errorContainer : null;
              return Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Card(
                  elevation: 0,
                  color: color,
                  child: ListTile(
                    onTap: () => _selectAnswer(index),
                    title: Text(_question.options[index]),
                    trailing: !_answered ? const Icon(Icons.circle_outlined)
                        : isCorrect ? const Icon(Icons.check_circle, color: Colors.green)
                        : isSelected ? const Icon(Icons.cancel_outlined) : null,
                  ),
                ),
              );
            })
          else if (_question.type == GrammarExerciseType.matching) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      const Text('Eşleştir', style: TextStyle(fontWeight: FontWeight.w700)),
                      for (var i = 0; i < _question.matchingPairs.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: _matchSelections.containsKey(i)
                                  ? Theme.of(context).colorScheme.primaryContainer
                                  : _selectedMatchLeft == i
                                      ? Theme.of(context).colorScheme.secondaryContainer
                                      : null,
                            ),
                            onPressed: _answered || _isSaving ? null : () => setState(() {
                              _selectedMatchLeft = i;
                            }),
                            child: Text(_question.matchingPairs[i].left),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    children: [
                      const Text('Karşılığı', style: TextStyle(fontWeight: FontWeight.w700)),
                      for (var i = 0; i < _question.matchingPairs.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: OutlinedButton(
                            onPressed: _answered || _isSaving ||
                                _matchSelections.entries.any((entry) =>
                                  entry.value == i && entry.key != _selectedMatchLeft)
                                ? null : () => _selectMatchRight(i),
                            child: Text(_question.matchingPairs[i].right),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (_matchSelections.isNotEmpty)
              TextButton(
                onPressed: _answered || _isSaving ? null : () => setState(() {
                  _matchSelections.clear();
                  _selectedMatchLeft = null;
                }),
                child: const Text('Eşleştirmeleri sıfırla'),
              ),
          ] else if (_question.type == GrammarExerciseType.wordOrder &&
              _question.wordTokens.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _question.wordTokens.length; i++)
                  if (!_orderedTokens.contains('${i}'))
                    ActionChip(
                      label: Text(_question.wordTokens[i]),
                      onPressed: _answered || _isSaving ? null : () => setState(() {
                        _orderedTokens.add('${i}');
                        _textAnswer = _orderedTokens
                            .map((key) => _question.wordTokens[int.parse(key)])
                            .join(' ');
                        _answerController.text = _textAnswer;
                      }),
                    ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final key in _orderedTokens)
                  InputChip(
                    label: Text(_question.wordTokens[int.parse(key)]),
                    onDeleted: _answered || _isSaving ? null : () => setState(() {
                      _orderedTokens.remove(key);
                      _textAnswer = _orderedTokens
                          .map((item) => _question.wordTokens[int.parse(item)])
                          .join(' ');
                      _answerController.text = _textAnswer;
                    }),
                  ),
              ],
            ),
          ] else
            TextField(
              controller: _answerController,
              enabled: !_answered && !_isSaving,
              textInputAction: TextInputAction.done,
              onChanged: (value) => setState(() => _textAnswer = value),
              decoration: InputDecoration(
                labelText: switch (_question.type) {
                  GrammarExerciseType.fillBlank => 'Boşluğu doldur',
                  GrammarExerciseType.wordOrder => 'Doğru cümleyi yaz',
                  GrammarExerciseType.sentenceCorrection => 'Düzeltilmiş cümle',
                  GrammarExerciseType.multipleChoice => 'Cevabın',
                  GrammarExerciseType.matching => 'Eşleştirme',
                },
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.edit_outlined),
              ),
            ),
          if (_answered) ...[
            const SizedBox(height: 8),
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  '${_isCorrect ? 'Doğru!' : _question.type == GrammarExerciseType.multipleChoice ? 'Doğru cevap: ${_question.options[_question.correctIndex]}' : 'Beklenen cevap: ${_question.expectedAnswer}'}\n${_question.explanation}',
                  style: const TextStyle(height: 1.4),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
        ],
      ),
    );
    debugPrint('GRAMMAR_DIAG: list body constructed');
    final bottomBar = SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: !_answered || _isSaving ? null : _nextQuestion,
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Text(
                _isSaving
                    ? 'Kaydediliyor...'
                    : _questionIndex + 1 == activeCount
                        ? (_reviewingMistakes ? 'Tekrarı bitir' : 'Dersi tamamla')
                        : 'Sonraki soru',
              ),
            ),
          ),
        ),
      );
    debugPrint('GRAMMAR_DIAG: bottom bar constructed');
    return Scaffold(appBar: appBar, body: body, bottomNavigationBar: bottomBar);
  }
}
