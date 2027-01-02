// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/data/grammar_content_repository.dart';
import 'package:wordmaster/features/grammar/presentation/grammar_lesson_screen.dart';
import 'package:wordmaster/features/grammar/presentation/grammar_curriculum_screen.dart';
import 'package:wordmaster/features/grammar/presentation/grammar_mixed_practice_screen.dart';
import 'package:wordmaster/learning_engine.dart';
import 'package:wordmaster/models/grammar_lesson.dart';
import 'package:wordmaster/progress_repository.dart';
import 'support/tall_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('grammar lesson parser rejects duplicate or blank answer options', () {
    expect(
      () => GrammarQuestion.fromJson({
        'prompt': 'Choose the correct form.',
        'options': ['goes', 'Goes', 'go'],
        'correctIndex': 0,
        'explanation': 'Third-person singular takes -es.',
      }),
      throwsFormatException,
    );
    expect(
      () => GrammarQuestion.fromJson({
        'prompt': 'Choose the correct form.',
        'options': ['goes', ''],
        'correctIndex': 0,
        'explanation': 'Third-person singular takes -es.',
      }),
      throwsFormatException,
    );
  });

  test('grammar question options cannot be mutated after parsing', () {
    final question = GrammarQuestion.fromJson({
      'prompt': 'She ___ every day.',
      'options': ['work', 'works'],
      'correctIndex': 1,
      'explanation': 'Use -s with she.',
    });

    expect(() => question.options.add('working'), throwsUnsupportedError);
  });

  test('grammar repository loads the A1 Present Simple lesson', () async {
    final lessons = await const GrammarContentRepository().loadLessons();

    expect(lessons.length, greaterThanOrEqualTo(25));
    final lesson = lessons.singleWhere(
      (item) => item.id == 'en-tr-a1-present-simple-v1',
    );
    expect(lesson.questions, hasLength(12));
    expect(lesson.status, 'prototype_draft');
    expect(lesson.reviewRequiredBeforePublication, isTrue);
    expect(
      lessons.map((item) => item.id).toSet(),
      hasLength(lessons.length),
      reason: 'Grammar lesson IDs must be unique.',
    );
    expect(
      lessons.any((item) => item.id == 'en-tr-c1-inversion'),
      isTrue,
    );
    expect(
      lessons.any((item) => item.id == 'en-tr-b2-reported-speech'),
      isTrue,
    );
    expect(
      lessons.map((item) => item.id).toSet(),
      containsAll([
        'en-tr-a2-used-to',
        'en-tr-b1-wish',
        'en-tr-b1-in-case',
        'en-tr-b1-unless-even-if-as-long-as',
        'en-tr-b2-mixed-conditionals',
        'en-tr-b2-modal-deduction',
        'en-tr-c1-cleft-sentences',
        'en-tr-c1-participle-clauses',
      ]),
    );
    for (final item in lessons) {
      expect(item.questions, isNotEmpty, reason: item.id);
      for (final question in item.questions) {
        expect(question.options.length, greaterThanOrEqualTo(2));
        expect(question.correctIndex, inInclusiveRange(0, question.options.length - 1));
      }
    }
  });

  test('grammar lessons parse immutable prerequisite metadata', () {
    final lesson = GrammarLesson.fromJson({
      'id': 'en-tr-b1-test',
      'title': 'Test lesson',
      'level': 'B1',
      'explanation': 'A clear explanation.',
      'prerequisiteIds': ['en-tr-a2-test'],
      'questions': [
        {
          'prompt': 'Choose one.',
          'options': ['A', 'B'],
          'correctIndex': 0,
          'explanation': 'A is correct.',
        },
      ],
    });

    expect(lesson.prerequisiteIds, ['en-tr-a2-test']);
    expect(() => lesson.prerequisiteIds.add('other'), throwsUnsupportedError);
  });

  test('completed grammar lesson IDs are recovered from persisted activity keys', () {
    final completed = GrammarCurriculumPlanner.completedLessonIdsFromActivityKeys([
      'grammarLesson:en-tr-a1-present-simple-v1:2027-01-01',
      'grammarLesson:en-tr-b1-wish:2027-01-02',
      'vocabularySession:word-pack:2027-01-02',
      'grammarLesson::2027-01-03',
      'grammarLesson:en-tr-b1-wish:2027-01-04',
    ]);

    expect(completed, {
      'en-tr-a1-present-simple-v1',
      'en-tr-b1-wish',
    });
    expect(() => completed.add('other'), throwsUnsupportedError);
  });

  testWidgets('grammar curriculum refreshes newly unlocked lessons after completion',
      (tester) async {
    const question = GrammarQuestion(
      prompt: 'Choose one.',
      options: ['A', 'B'],
      correctIndex: 0,
      explanation: 'A is correct.',
    );
    const first = GrammarLesson(
      id: 'curriculum-first',
      title: 'Temel konu',
      level: 'A1',
      status: 'reviewed',
      reviewRequiredBeforePublication: false,
      explanation: 'First lesson.',
      examples: [],
      questions: [question],
    );
    const second = GrammarLesson(
      id: 'curriculum-second',
      title: 'İleri konu',
      level: 'A1',
      status: 'reviewed',
      reviewRequiredBeforePublication: false,
      explanation: 'Second lesson.',
      examples: [],
      questions: [question],
      prerequisiteIds: ['curriculum-first'],
    );

    await tester.pumpWidget(MaterialApp(
      home: GrammarCurriculumScreen(
        level: 'A1',
        lessons: const [first, second],
        allLessons: const [first, second],
        completedLessonIds: const {},
        reviewSchedule: [
          GrammarTopicSchedule(
            topicId: 'curriculum-first',
            accuracy: 0.4,
            attempts: 5,
            nextReviewAt: DateTime(2027, 1, 1),
            intervalDays: 1,
            isDue: true,
          ),
        ],
        onStartTopicReview: (_) {},
        onStartMixedPractice: () {},
        onOpenLesson: (lesson) async => {'curriculum-first'},
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Kişisel tekrar planın'), findsOneWidget);
    expect(find.text('Tekrar zamanı geldi • 5 soru'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Önce tamamla: Temel konu'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Önce tamamla: Temel konu'), findsOneWidget);
    // The prerequisite card is below the recommendation card; return to the
    // top before tapping the now-unlocked lesson action.
    await tester.drag(find.byType(ListView).first, const Offset(0, 600));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Derse başla'));
    await tester.pumpAndSettle();

    expect(find.text('Önce tamamla: Temel konu'), findsNothing);
    expect(find.text('İleri konu'), findsOneWidget);
    expect(find.text('SIRADAKİ ÖNERİ'), findsOneWidget);
  });

  test('grammar curriculum unlocks lessons only after all prerequisites', () async {
    final lessons = await const GrammarContentRepository().loadLessons();
    final wish = lessons.singleWhere((item) => item.id == 'en-tr-b1-wish');
    expect(wish.prerequisiteIds, containsAll(['en-tr-b1-present-perfect', 'en-tr-a1-past-simple']));
    expect(GrammarCurriculumPlanner.isUnlocked(
      lesson: wish,
      completedLessonIds: {'en-tr-a1-past-simple'},
    ), isFalse);
    expect(GrammarCurriculumPlanner.isUnlocked(
      lesson: wish,
      completedLessonIds: {'en-tr-a1-past-simple', 'en-tr-b1-present-perfect'},
    ), isTrue);
    final available = GrammarCurriculumPlanner.availableLessons(
      lessons: [wish],
      completedLessonIds: {'en-tr-a1-past-simple'},
    );
    expect(available, isEmpty);
  });

  test('A1 pronouns lesson provides expanded practice and examples', () async {
    final lessons = await const GrammarContentRepository().loadLessons(level: 'A1');
    final lesson = lessons.singleWhere((item) => item.id == 'en-tr-a1-pronouns');

    expect(lesson.questions, hasLength(10));
    expect(lesson.examples, hasLength(8));
    expect(lesson.questions.map((question) => question.prompt).toSet(),
        hasLength(lesson.questions.length));
    expect(lesson.explanation, contains('Subject pronoun'));
    expect(lesson.explanation, contains('Object pronoun'));
    for (final question in lesson.questions) {
      expect(question.options.toSet(), hasLength(question.options.length));
      expect(question.correctIndex, inInclusiveRange(0, question.options.length - 1));
    }
  });

  test('A1 Present Continuous lesson covers statements, negatives and questions', () async {
    final lessons = await const GrammarContentRepository().loadLessons(level: 'A1');
    final lesson = lessons.singleWhere((item) => item.id == 'en-tr-a1-present-continuous');

    expect(lesson.questions, hasLength(10));
    expect(lesson.examples, hasLength(8));
    expect(lesson.questions.map((question) => question.prompt).toSet(),
        hasLength(lesson.questions.length));
    expect(lesson.explanation, contains('am/is/are'));
    expect(lesson.explanation, contains('fiil-ing'));
    for (final question in lesson.questions) {
      expect(question.options.toSet(), hasLength(question.options.length));
      expect(question.correctIndex, inInclusiveRange(0, question.options.length - 1));
    }
  });

  test('A1 Past Simple lesson covers regular, irregular and negative forms', () async {
    final lessons = await const GrammarContentRepository().loadLessons(level: 'A1');
    final lesson = lessons.singleWhere((item) => item.id == 'en-tr-a1-past-simple');

    expect(lesson.questions, hasLength(10));
    expect(lesson.examples, hasLength(8));
    expect(lesson.questions.map((question) => question.prompt).toSet(),
        hasLength(lesson.questions.length));
    expect(lesson.explanation, contains('didn\'t + V1'));
    expect(lesson.explanation, contains('went'));
    for (final question in lesson.questions) {
      expect(question.options.toSet(), hasLength(question.options.length));
      expect(question.correctIndex, inInclusiveRange(0, question.options.length - 1));
    }
  });

  test('A2 comparison and future lessons have balanced practice coverage', () async {
    final lessons = await const GrammarContentRepository().loadLessons(level: 'A2');
    for (final id in ['en-tr-a2-comparatives', 'en-tr-a2-future']) {
      final lesson = lessons.singleWhere((item) => item.id == id);
      expect(lesson.questions, hasLength(10), reason: id);
      expect(lesson.examples, hasLength(8), reason: id);
      expect(lesson.questions.map((question) => question.prompt).toSet(),
          hasLength(lesson.questions.length), reason: id);
      for (final question in lesson.questions) {
        expect(question.options.toSet(), hasLength(question.options.length), reason: question.prompt);
        expect(question.correctIndex, inInclusiveRange(0, question.options.length - 1));
      }
    }
    final comparisons = lessons.singleWhere((item) => item.id == 'en-tr-a2-comparatives');
    expect(comparisons.explanation, contains('Comparative'));
    expect(comparisons.explanation, contains('Superlative'));
    final future = lessons.singleWhere((item) => item.id == 'en-tr-a2-future');
    expect(future.explanation, contains('will + V1'));
    expect(future.explanation, contains('going to'));
  });

  test('B1 core grammar lessons have balanced question and example coverage', () async {
    final lessons = await const GrammarContentRepository().loadLessons(level: 'B1');
    const ids = [
      'en-tr-b1-present-perfect',
      'en-tr-b1-modals',
      'en-tr-b1-first-conditional',
      'en-tr-b1-passive',
      'en-tr-b1-gerund-infinitive',
    ];
    for (final id in ids) {
      final lesson = lessons.singleWhere((item) => item.id == id);
      expect(lesson.questions, hasLength(10), reason: id);
      expect(lesson.examples, hasLength(8), reason: id);
      expect(lesson.questions.map((question) => question.prompt).toSet(),
          hasLength(lesson.questions.length), reason: id);
      expect(lesson.reviewRequiredBeforePublication, isTrue, reason: id);
      for (final question in lesson.questions) {
        expect(question.options.toSet(), hasLength(question.options.length), reason: question.prompt);
        expect(question.correctIndex, inInclusiveRange(0, question.options.length - 1));
        expect(question.explanation.trim(), isNotEmpty);
      }
    }
    expect(lessons.singleWhere((item) => item.id == 'en-tr-b1-present-perfect').explanation,
        contains('have/has + V3'));
    expect(lessons.singleWhere((item) => item.id == 'en-tr-b1-passive').explanation,
        contains('be + V3'));
  });

  test('B2 and C1 advanced grammar lessons have complete practice coverage', () async {
    final lessons = await const GrammarContentRepository().loadLessons();
    const ids = [
      'en-tr-b2-past-perfect',
      'en-tr-b2-present-perfect-continuous',
      'en-tr-b2-reported-speech',
      'en-tr-b2-second-conditional',
      'en-tr-b2-mixed-conditionals',
      'en-tr-b2-modal-deduction',
      'en-tr-c1-inversion',
      'en-tr-c1-subjunctive',
      'en-tr-c1-cleft-sentences',
      'en-tr-c1-participle-clauses',
    ];
    for (final id in ids) {
      final lesson = lessons.singleWhere((item) => item.id == id);
      expect(lesson.questions, hasLength(10), reason: id);
      expect(lesson.examples, hasLength(8), reason: id);
      expect(lesson.questions.map((question) => question.prompt).toSet(),
          hasLength(lesson.questions.length), reason: id);
      expect(lesson.reviewRequiredBeforePublication, isTrue, reason: id);
      for (final question in lesson.questions) {
        expect(question.options.toSet(), hasLength(question.options.length),
            reason: question.prompt);
        expect(question.correctIndex,
            inInclusiveRange(0, question.options.length - 1));
        expect(question.explanation.trim(), isNotEmpty);
      }
    }
  });

  test('C2 grammar curriculum loads advanced ellipsis and nominalisation lessons', () async {
    final lessons = await const GrammarContentRepository().loadLessons(level: 'C2');
    expect(lessons, hasLength(2));
    final ellipsis = lessons.singleWhere(
      (item) => item.id == 'en-tr-c2-ellipsis-substitution',
    );
    final nominalisation = lessons.singleWhere(
      (item) => item.id == 'en-tr-c2-nominalisation',
    );

    for (final lesson in [ellipsis, nominalisation]) {
      expect(lesson.level, 'C2');
      expect(lesson.questions, hasLength(10), reason: lesson.id);
      expect(lesson.examples, hasLength(8), reason: lesson.id);
      expect(lesson.reviewRequiredBeforePublication, isTrue, reason: lesson.id);
      expect(lesson.prerequisiteIds, isNotEmpty, reason: lesson.id);
      expect(lesson.questions.map((question) => question.prompt).toSet(),
          hasLength(lesson.questions.length), reason: lesson.id);
      for (final question in lesson.questions) {
        expect(question.options.toSet(), hasLength(question.options.length),
            reason: question.prompt);
        expect(question.correctIndex,
            inInclusiveRange(0, question.options.length - 1));
        expect(question.explanation.trim(), isNotEmpty);
      }
    }
    expect(ellipsis.prerequisiteIds, contains('en-tr-c1-cleft-sentences'));
    expect(nominalisation.prerequisiteIds, contains('en-tr-c1-participle-clauses'));
    expect(nominalisation.explanation, contains('Nominalisation'));
  });

  test('A2 quantifiers lesson covers countable and uncountable usage', () async {
    final lessons = await const GrammarContentRepository().loadLessons(level: 'A2');
    final lesson = lessons.singleWhere((item) => item.id == 'en-tr-a2-quantifiers');

    expect(lesson.questions, hasLength(8));
    expect(lesson.examples.length, greaterThanOrEqualTo(6));
    expect(lesson.explanation, contains('How many'));
    expect(lesson.explanation, contains('How much'));
    expect(lesson.prerequisiteIds, contains('en-tr-a1-present-simple-v1'));
    expect(lesson.reviewRequiredBeforePublication, isTrue);
  });

  test('A2 question tags lesson teaches polarity, auxiliaries and special forms', () async {
    final lessons = await const GrammarContentRepository().loadLessons(level: 'A2');
    final lesson = lessons.singleWhere((item) => item.id == 'en-tr-a2-question-tags');

    expect(lesson.questions, hasLength(10));
    expect(lesson.examples, hasLength(8));
    expect(lesson.explanation, contains("olumlu cümleden sonra olumsuz tag"));
    expect(lesson.explanation, contains("aren't I?"));
    expect(lesson.explanation, contains("shall we?"));
    expect(lesson.prerequisiteIds, contains('en-tr-a1-present-simple-v1'));
    expect(lesson.reviewRequiredBeforePublication, isTrue);
    expect(lesson.questions.map((question) => question.prompt).toSet(),
        hasLength(lesson.questions.length));
  });

  test('A2 articles lesson distinguishes sound-based a/an, the and zero article', () async {
    final lessons = await const GrammarContentRepository().loadLessons(level: 'A2');
    final lesson = lessons.singleWhere((item) => item.id == 'en-tr-a2-articles');

    expect(lesson.questions, hasLength(10));
    expect(lesson.examples, hasLength(8));
    expect(lesson.explanation, contains('ilk sese göre'));
    expect(lesson.explanation, contains('the Netherlands'));
    expect(lesson.prerequisiteIds, contains('en-tr-a1-present-simple-v1'));
    expect(lesson.reviewRequiredBeforePublication, isTrue);
    expect(lesson.questions.map((question) => question.prompt).toSet(),
        hasLength(lesson.questions.length));
    for (final question in lesson.questions) {
      expect(question.correctIndex, inInclusiveRange(0, question.options.length - 1));
      expect(question.options.toSet(), hasLength(question.options.length));
    }
  });

  test('A2 prepositions lesson covers time and place contrasts', () async {
    final lessons = await const GrammarContentRepository().loadLessons(level: 'A2');
    final lesson = lessons.singleWhere(
      (item) => item.id == 'en-tr-a2-prepositions-time-place',
    );

    expect(lesson.questions, hasLength(12));
    expect(lesson.examples, hasLength(10));
    expect(lesson.explanation, contains("at 7 o'clock"));
    expect(lesson.explanation, contains('on the table'));
    expect(lesson.explanation, contains('in Bursa'));
    expect(lesson.prerequisiteIds, contains('en-tr-a1-present-simple-v1'));
    expect(lesson.reviewRequiredBeforePublication, isTrue);
    expect(lesson.questions.map((question) => question.prompt).toSet(),
        hasLength(lesson.questions.length));
    for (final question in lesson.questions) {
      expect(question.correctIndex, inInclusiveRange(0, question.options.length - 1));
      expect(question.options.toSet(), hasLength(question.options.length));
    }
  });

  test('grammar catalogue can be filtered to the learner level', () async {
    final a1 = await const GrammarContentRepository().loadLessons(level: 'A1');
    final b2 = await const GrammarContentRepository().loadLessons(level: 'B2');
    expect(a1, isNotEmpty);
    expect(a1.every((lesson) => lesson.level == 'A1'), isTrue);
    expect(b2, isNotEmpty);
    expect(b2.every((lesson) => lesson.level == 'B2'), isTrue);
  });

  testWidgets('learner can answer a grammar question and see feedback',
      (tester) async {
    useTallView(tester);
    final lessons = await const GrammarContentRepository().loadLessons();

    final lesson = lessons.singleWhere(
      (item) => item.id == 'en-tr-a1-present-simple-v1',
    );
    final repository = InMemoryProgressRepository();

    // Narrowly identify which widget-test operation stalls in CI.
    debugPrint('GRAMMAR_TEST: before pumpWidget');
    await tester.pumpWidget(
      MaterialApp(
        home: GrammarLessonScreen(
          lesson: lesson,
          repository: repository,
        ),
      ),
    );
    debugPrint('GRAMMAR_TEST: after pumpWidget');
    await tester.pump();
    debugPrint('GRAMMAR_TEST: after first pump');

    expect(find.text('Present Simple'), findsOneWidget);
    expect(find.text('goes'), findsOneWidget);
    debugPrint('GRAMMAR_TEST: before answer tap');
    await tester.tap(find.text('goes'));
    debugPrint('GRAMMAR_TEST: after answer tap');
    await tester.pump();
    debugPrint('GRAMMAR_TEST: after feedback pump');

    expect(find.textContaining('Doğru!'), findsOneWidget);
    expect(find.textContaining('She üçüncü tekil şahıstır.'), findsOneWidget);
    expect(find.text('Sonraki soru'), findsOneWidget);
  });

  testWidgets('completing all grammar questions awards activity XP',
      (tester) async {
    useTallView(tester);
    final lessons = await const GrammarContentRepository().loadLessons();
    final repository = InMemoryProgressRepository();
    final studyDay = DateTime.now();

    await tester.pumpWidget(
      MaterialApp(
        home: GrammarLessonScreen(
          lesson: lessons.singleWhere((item) => item.id == 'en-tr-a1-present-simple-v1'),
          repository: repository,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    for (final answer in ['goes', 'Do', 'drink', 'boils', 'watches', "don't", 'Does', 'leaves', 'have', "doesn't", 'She doesn\'t like tea.', 'do']) {
      await tester.tap(find.text(answer));
      await tester.pump(const Duration(milliseconds: 100));
      final button = find.text(
        answer == 'do' ? 'Dersi tamamla' : 'Sonraki soru',
      );
      await tester.tap(button);
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('Dersi tamamladın!'), findsOneWidget);
    expect(find.text('12 / 12 doğru cevap'), findsOneWidget);
    expect(find.text('+25 XP  •  Toplam 25 XP'), findsOneWidget);
    final stats = (await repository.load()).statsFor(studyDay);
    expect(stats.grammarQuestionsAnswered, 12);
    expect(stats.grammarCorrectAnswers, 12);
    expect(stats.grammarAccuracy, 1.0);
  });
  testWidgets('repeats only incorrect grammar questions without awarding XP twice',
      (tester) async {
    useTallView(tester);
    final lessons = await const GrammarContentRepository().loadLessons();
    final repository = InMemoryProgressRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: GrammarLessonScreen(
          lesson: lessons.singleWhere(
            (item) => item.id == 'en-tr-a1-present-simple-v1',
          ),
          repository: repository,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    // First question is deliberately answered incorrectly.
    await tester.tap(find.text('go'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Sonraki soru'));
    await tester.pump(const Duration(milliseconds: 100));

    for (final answer in ['Do', 'drink', 'boils', 'watches', "don't", 'Does', 'leaves', 'have', "doesn't", 'She doesn\'t like tea.', 'do']) {
      await tester.tap(find.text(answer));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text(
        answer == 'do' ? 'Dersi tamamla' : 'Sonraki soru',
      ));
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.textContaining('HATA TEKRARI'), findsOneWidget);
    expect(find.text('She ___ to school every morning.'), findsOneWidget);

    await tester.tap(find.text('goes'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Tekrarı bitir'));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Dersi tamamladın!'), findsOneWidget);
    expect(find.text('1 yanlış soru tekrar edildi.'), findsOneWidget);
    expect(find.text('+25 XP  •  Toplam 25 XP'), findsOneWidget);
    final progress = await repository.load();
    expect(progress.totalXp, 25);
    expect(progress.statsFor(DateTime.now()).grammarQuestionsAnswered, 12);
  });


  test('targeted grammar practice contains questions from the requested topic only', () {
    const firstQuestion = GrammarQuestion(
      prompt: 'First topic only?', options: ['A', 'B'], correctIndex: 0, explanation: 'A.',
    );
    const secondQuestion = GrammarQuestion(
      prompt: 'Second topic only?', options: ['A', 'B'], correctIndex: 1, explanation: 'B.',
    );
    const otherQuestion = GrammarQuestion(
      prompt: 'Other topic?', options: ['A', 'B'], correctIndex: 0, explanation: 'A.',
    );
    const target = GrammarLesson(
      id: 'target-topic', title: 'Target', level: 'A1',
      status: 'prototype_draft', reviewRequiredBeforePublication: true,
      explanation: 'Target.', examples: [], questions: [firstQuestion, secondQuestion],
    );
    const other = GrammarLesson(
      id: 'other-topic', title: 'Other', level: 'A1',
      status: 'prototype_draft', reviewRequiredBeforePublication: true,
      explanation: 'Other.', examples: [], questions: [otherQuestion],
    );
    final items = GrammarMixedPracticePlanner.buildForTopic(
      lessons: [target, other], topicId: 'target-topic', limit: 10,
    );
    expect(items, hasLength(2));
    expect(items.every((item) => item.lessonId == 'target-topic'), isTrue);
    expect(GrammarMixedPracticePlanner.buildForTopic(
      lessons: [target, other], topicId: 'missing-topic',
    ), isEmpty);
    expect(GrammarMixedPracticePlanner.buildForTopic(
      lessons: [target], topicId: 'target-topic', level: 'B2',
    ), isEmpty);
  });

  test('mixed grammar practice balances topics and respects level and unlocks', () {
    const q1 = GrammarQuestion(
      prompt: 'First topic question?',
      options: ['A', 'B'],
      correctIndex: 0,
      explanation: 'A.',
    );
    const q2 = GrammarQuestion(
      prompt: 'Second topic question?',
      options: ['A', 'B'],
      correctIndex: 1,
      explanation: 'B.',
    );
    const q3 = GrammarQuestion(
      prompt: 'A different second-topic question?',
      options: ['A', 'B'],
      correctIndex: 0,
      explanation: 'A.',
    );
    const first = GrammarLesson(
      id: 'mixed-a1-first',
      title: 'First',
      level: 'A1',
      status: 'prototype_draft',
      reviewRequiredBeforePublication: true,
      explanation: 'First.',
      examples: [],
      questions: [q1, q2],
    );
    const second = GrammarLesson(
      id: 'mixed-a1-second',
      title: 'Second',
      level: 'A1',
      status: 'prototype_draft',
      reviewRequiredBeforePublication: true,
      explanation: 'Second.',
      examples: [],
      questions: [q3, q2],
    );
    const locked = GrammarLesson(
      id: 'mixed-a1-locked',
      title: 'Locked',
      level: 'A1',
      status: 'prototype_draft',
      reviewRequiredBeforePublication: true,
      explanation: 'Locked.',
      examples: [],
      questions: [q1],
      prerequisiteIds: ['missing-completion'],
    );
    const otherLevel = GrammarLesson(
      id: 'mixed-b1-topic',
      title: 'B1',
      level: 'B1',
      status: 'prototype_draft',
      reviewRequiredBeforePublication: true,
      explanation: 'B1.',
      examples: [],
      questions: [q1],
    );

    final items = GrammarMixedPracticePlanner.build(
      lessons: [first, second, locked, otherLevel],
      completedLessonIds: const {},
      level: 'A1',
      limit: 10,
    );

    // One question per topic per round; the shared prompt appears only once.
    expect(items.map((item) => item.lessonId),
        ['mixed-a1-first', 'mixed-a1-second', 'mixed-a1-first']);
    expect(items.map((item) => item.question.prompt).toSet(), hasLength(3));
    expect(GrammarMixedPracticePlanner.build(
      lessons: [first, second],
      completedLessonIds: const {},
      limit: 0,
    ), isEmpty);
  });

  testWidgets('mixed practice retries wrong answers without inflating the original score', (tester) async {
    const wrongFirst = GrammarQuestion(
      prompt: 'Retry this question?',
      options: ['right', 'wrong'],
      correctIndex: 0,
      explanation: 'The first option is correct.',
    );
    const correctSecond = GrammarQuestion(
      prompt: 'Second question?',
      options: ['yes', 'no'],
      correctIndex: 0,
      explanation: 'Yes.',
    );
    const items = [
      GrammarPracticeItem(
        lessonId: 'retry-topic',
        lessonTitle: 'Retry topic',
        level: 'A1',
        question: wrongFirst,
      ),
      GrammarPracticeItem(
        lessonId: 'retry-topic',
        lessonTitle: 'Retry topic',
        level: 'A1',
        question: correctSecond,
      ),
    ];
    final repository = InMemoryProgressRepository();
    await tester.pumpWidget(MaterialApp(
      home: GrammarMixedPracticeScreen(
        level: 'A1',
        items: items,
        repository: repository,
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('wrong'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sonraki soru'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('yes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yanlışları tekrar et'));
    await tester.pumpAndSettle();

    expect(find.text('HATA TEKRARI • İlk turda yanlış cevaplanan sorular'), findsOneWidget);
    expect(find.text('Retry this question?'), findsOneWidget);
    await tester.tap(find.text('right'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sonucu kaydet ve bitir'));
    await tester.pumpAndSettle();

    expect(find.text('50%'), findsOneWidget);
    expect(find.text(' 1 / 2 doğru cevap'), findsOneWidget);
    final progress = await repository.load();
    final stats = progress.statsFor(DateTime.now());
    expect(stats.grammarQuestionsAnswered, 2);
    expect(stats.grammarCorrectAnswers, 1);
    expect(stats.grammarTopicStats['retry-topic']?.attempts, 2);
    expect(stats.grammarTopicStats['retry-topic']?.correct, 1);
  });

  testWidgets('mixed grammar practice shows feedback and final score', (tester) async {
    const question = GrammarQuestion(
      prompt: 'Choose the correct answer.',
      options: ['correct', 'wrong'],
      correctIndex: 0,
      explanation: 'The first option is correct.',
    );
    const item = GrammarPracticeItem(
      lessonId: 'mixed-test',
      lessonTitle: 'Present Simple',
      level: 'A1',
      question: question,
    );

    final repository = InMemoryProgressRepository();
    await tester.pumpWidget(MaterialApp(
      home: GrammarMixedPracticeScreen(
        level: 'A1',
        items: const [item],
        repository: repository,
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('correct'));
    await tester.pumpAndSettle();
    expect(find.textContaining('The first option is correct.'), findsOneWidget);
    await tester.tap(find.text('Sonucu kaydet ve bitir'));
    await tester.pumpAndSettle();

    expect(find.text('100%'), findsOneWidget);
    expect(find.text(' 1 / 1 doğru cevap'), findsOneWidget);
    expect(find.text('Konu bazında sonuçlar'), findsOneWidget);
    expect(find.text('Present Simple'), findsOneWidget);
    expect(find.text('1 / 1'), findsOneWidget);
    expect(find.textContaining('XP veya ders tamamlama'), findsOneWidget);
    final progress = await repository.load();
    final stats = progress.statsFor(DateTime.now());
    expect(progress.totalXp, 0);
    expect(stats.grammarQuestionsAnswered, 1);
    expect(stats.grammarCorrectAnswers, 1);
    expect(stats.grammarLessonsCompleted, 0);
    expect(stats.grammarTopicStats['mixed-test']?.attempts, 1);
    expect(stats.grammarTopicStats['mixed-test']?.correct, 1);
  });

  test('grammar curriculum prerequisites reference existing lessons and are acyclic', () async {
    final lessons = await const GrammarContentRepository().loadLessons();
    final lessonsById = {for (final lesson in lessons) lesson.id: lesson};

    for (final lesson in lessons) {
      for (final prerequisiteId in lesson.prerequisiteIds) {
        expect(
          lessonsById.containsKey(prerequisiteId),
          isTrue,
          reason: '${lesson.id} references missing prerequisite $prerequisiteId.',
        );
        expect(
          prerequisiteId,
          isNot(lesson.id),
          reason: '${lesson.id} cannot depend on itself.',
        );
      }
    }

    final visiting = <String>{};
    final visited = <String>{};

    void visit(String lessonId) {
      if (visited.contains(lessonId)) return;
      expect(
        visiting.contains(lessonId),
        isFalse,
        reason: 'Grammar prerequisite cycle detected at $lessonId.',
      );
      visiting.add(lessonId);
      for (final prerequisiteId
          in lessonsById[lessonId]!.prerequisiteIds) {
        visit(prerequisiteId);
      }
      visiting.remove(lessonId);
      visited.add(lessonId);
    }

    for (final lessonId in lessonsById.keys) {
      visit(lessonId);
    }
    expect(visited, hasLength(lessons.length));
  });

}
