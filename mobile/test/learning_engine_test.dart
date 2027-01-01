import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/learning_engine.dart';
import 'package:wordmaster/models/study_content.dart';

void main() {
  group('WordReviewState', () {
    final now = DateTime.utc(2026, 12, 30, 12);

    test('new word is immediately due', () {
      const state = WordReviewState(wordId: 'apple');
      expect(state.isDueAt(now), isTrue);
    });

    test('good answer schedules first review for tomorrow', () {
      const state = WordReviewState(wordId: 'apple');
      final next = state.review(ReviewRating.good, now);

      expect(next.intervalDays, 1);
      expect(next.repetitions, 1);
      expect(next.dueAt, now.add(const Duration(days: 1)));
      expect(next.correctCount, 1);
    });

    test('again schedules a short retry and resets repetitions', () {
      const state = WordReviewState(
        wordId: 'apple',
        repetitions: 3,
        intervalDays: 12,
      );
      final next = state.review(ReviewRating.again, now);

      expect(next.repetitions, 0);
      expect(next.dueAt, now.add(const Duration(minutes: 10)));
      expect(next.againCount, 1);
    });

    test('easy answer gives a longer first interval', () {
      const state = WordReviewState(wordId: 'apple');
      final next = state.review(ReviewRating.easy, now);

      expect(next.intervalDays, 2);
      expect(next.easeFactor, greaterThan(2.5));
    });

    test('falls back safely when persisted scheduler signals are non-finite', () {
      final next = WordReviewState(
        wordId: 'malformed',
        repetitions: 2,
        intervalDays: 3,
        stabilityDays: double.nan,
        easeFactor: double.infinity,
        correctCount: 2,
      ).review(ReviewRating.good, now);

      expect(next.stabilityDays.isFinite, isTrue);
      expect(next.easeFactor, 2.5);
      expect(next.intervalDays, 8);
    });

    test('normalizes malformed counters before scheduling the next review', () {
      final next = const WordReviewState(
        wordId: 'malformed-review',
        repetitions: -4,
        intervalDays: -8,
        correctCount: -3,
        againCount: 2,
      ).review(ReviewRating.good, now);

      expect(next.repetitions, 1);
      expect(next.intervalDays, 1);
      expect(next.correctCount, 1);
      expect(next.againCount, 2);
      expect(next.dueAt, now.add(const Duration(days: 1)));
    });

    test('persists adaptive stability and restores legacy states', () {
      final reviewed = const WordReviewState(wordId: 'legacy')
          .review(ReviewRating.good, now);
      final restored = WordReviewState.fromJson(reviewed.toJson());
      expect(restored.stabilityDays, 1);

      final legacyJson = <String, dynamic>{
        'wordId': 'old-record',
        'intervalDays': 4,
        'repetitions': 2,
        'easeFactor': 2.5,
      };
      final legacy = WordReviewState.fromJson(legacyJson);
      expect(legacy.stabilityDays, 0);
      expect(legacy.review(ReviewRating.good, now).intervalDays, 10);
    });

    test('shortens future intervals when review history has repeated lapses', () {
      final clean = const WordReviewState(
        wordId: 'clean',
        repetitions: 2,
        intervalDays: 4,
        stabilityDays: 4,
        correctCount: 8,
        againCount: 0,
      ).review(ReviewRating.good, now);
      final lapsed = const WordReviewState(
        wordId: 'lapsed',
        repetitions: 2,
        intervalDays: 4,
        stabilityDays: 4,
        correctCount: 4,
        againCount: 4,
      ).review(ReviewRating.good, now);

      expect(lapsed.intervalDays, lessThan(clean.intervalDays));
    });

    test('caps unusually long intervals to ten years', () {
      final next = const WordReviewState(
        wordId: 'long',
        repetitions: 8,
        intervalDays: 3000,
        stabilityDays: 3000,
        easeFactor: 3.2,
      ).review(ReviewRating.easy, now);

      expect(next.intervalDays, 3650);
      expect(next.dueAt, now.add(const Duration(days: 3650)));
    });

    test('review state survives JSON round trip', () {
      final state = const WordReviewState(wordId: 'book')
          .review(ReviewRating.good, now);
      final restored = WordReviewState.fromJson(state.toJson());

      expect(restored.wordId, state.wordId);
      expect(restored.intervalDays, state.intervalDays);
      expect(restored.dueAt, state.dueAt);
      expect(restored.correctCount, state.correctCount);
    });
  });



  group('WordDifficultyAssessment', () {
    test('labels unseen words as new rather than easy', () {
      final result = WordDifficultyAssessment.fromState(
        const WordReviewState(wordId: 'unseen'),
      );

      expect(result.level, WordDifficultyLevel.newWord);
      expect(result.score, 0);
      expect(result.totalRatings, 0);
    });

    test('uses repeated lapses to identify difficult words', () {
      final result = WordDifficultyAssessment.fromState(
        const WordReviewState(
          wordId: 'difficult',
          correctCount: 1,
          againCount: 4,
          easeFactor: 1.5,
        ),
      );

      expect(result.level, WordDifficultyLevel.hard);
      expect(result.score, greaterThanOrEqualTo(60));
      expect(result.totalRatings, 5);
    });

    test('recognizes consistently recalled words as easy', () {
      final result = WordDifficultyAssessment.fromState(
        const WordReviewState(
          wordId: 'known',
          correctCount: 8,
          againCount: 0,
          easeFactor: 2.8,
        ),
      );

      expect(result.level, WordDifficultyLevel.easy);
      expect(result.score, lessThan(30));
    });

    test('keeps the score bounded for unusual input values', () {
      final result = WordDifficultyAssessment.fromState(
        const WordReviewState(
          wordId: 'edge',
          correctCount: 0,
          againCount: 4,
          easeFactor: 0.1,
        ),
      );

      expect(result.score, 100);
      expect(result.level, WordDifficultyLevel.hard);
    });

    test('treats negative review counters and non-finite ease as invalid input', () {
      final result = WordDifficultyAssessment.fromState(
        const WordReviewState(
          wordId: 'malformed',
          correctCount: -5,
          againCount: 3,
          easeFactor: double.nan,
        ),
      );

      expect(result.totalRatings, 3);
      expect(result.score, 70);
      expect(result.level, WordDifficultyLevel.hard);
    });

    test('treats negative-only history as unseen', () {
      final result = WordDifficultyAssessment.fromState(
        const WordReviewState(
          wordId: 'negative',
          correctCount: -2,
          againCount: -1,
        ),
      );

      expect(result.totalRatings, 0);
      expect(result.level, WordDifficultyLevel.newWord);
    });
  });


  group('WordMasteryAssessment', () {
    test('keeps unseen words separate from low mastery', () {
      final result = WordMasteryAssessment.fromState(
        const WordReviewState(wordId: 'unseen'),
      );

      expect(result.level, WordMasteryLevel.newWord);
      expect(result.score, 0);
      expect(result.isReliable, isFalse);
    });

    test('does not label a word mastered from a tiny sample', () {
      final result = WordMasteryAssessment.fromState(
        const WordReviewState(
          wordId: 'small-sample',
          correctCount: 2,
          repetitions: 2,
        ),
      );

      expect(result.level, WordMasteryLevel.developing);
      expect(result.score, 100);
      expect(result.isReliable, isFalse);
    });

    test('recognizes consistent recall after sufficient practice', () {
      final result = WordMasteryAssessment.fromState(
        const WordReviewState(
          wordId: 'well-known',
          correctCount: 9,
          againCount: 1,
          repetitions: 8,
        ),
      );

      expect(result.level, WordMasteryLevel.mastered);
      expect(result.score, 90);
      expect(result.totalRatings, 10);
      expect(result.isReliable, isTrue);
    });

    test('flags repeated difficulty without calling it a permanent trait', () {
      final result = WordMasteryAssessment.fromState(
        const WordReviewState(
          wordId: 'needs-review',
          correctCount: 2,
          againCount: 3,
          repetitions: 0,
        ),
      );

      expect(result.level, WordMasteryLevel.needsPractice);
      expect(result.score, 40);
      expect(result.isReliable, isTrue);
    });

    test('uses familiar label for good recall without enough mastery history', () {
      final result = WordMasteryAssessment.fromState(
        const WordReviewState(
          wordId: 'familiar',
          correctCount: 4,
          againCount: 1,
          repetitions: 3,
        ),
      );

      expect(result.level, WordMasteryLevel.familiar);
      expect(result.score, 80);
    });
  });


  group('ReviewQueuePlanner', () {
    final now = DateTime.utc(2026, 12, 30, 12);

    test('excludes future reviews and prioritizes overdue cards', () {
      final states = [
        WordReviewState(
          wordId: 'future',
          dueAt: now.add(const Duration(hours: 1)),
        ),
        WordReviewState(
          wordId: 'recently-overdue',
          dueAt: now.subtract(const Duration(hours: 1)),
        ),
        WordReviewState(
          wordId: 'long-overdue',
          dueAt: now.subtract(const Duration(days: 3)),
        ),
      ];

      final queue = ReviewQueuePlanner.selectDue(states: states, now: now);

      expect(queue.map((state) => state.wordId),
          ['long-overdue', 'recently-overdue']);
    });

    test('prioritizes difficult cards when due times are equal', () {
      final dueAt = now.subtract(const Duration(days: 1));
      final states = [
        WordReviewState(wordId: 'easy', dueAt: dueAt, easeFactor: 2.8),
        WordReviewState(
          wordId: 'difficult',
          dueAt: dueAt,
          easeFactor: 1.7,
          againCount: 3,
        ),
        WordReviewState(
          wordId: 'somewhat-difficult',
          dueAt: dueAt,
          easeFactor: 2.1,
          againCount: 1,
        ),
      ];

      final queue = ReviewQueuePlanner.selectDue(states: states, now: now);

      expect(queue.map((state) => state.wordId),
          ['difficult', 'somewhat-difficult', 'easy']);
    });

    test('applies a maximum queue size and handles invalid limits', () {
      final states = List.generate(
        5,
        (index) => WordReviewState(
          wordId: 'word-$index',
          dueAt: now.subtract(Duration(days: index + 1)),
        ),
      );

      expect(
        ReviewQueuePlanner.selectDue(
          states: states,
          now: now,
          limit: 2,
        ),
        hasLength(2),
      );
      expect(
        ReviewQueuePlanner.selectDue(
          states: states,
          now: now,
          limit: 0,
        ),
        isEmpty,
      );
    });

    test('keeps only the latest state when a word appears more than once', () {
      final older = WordReviewState(
        wordId: 'duplicate',
        dueAt: now.subtract(const Duration(days: 5)),
        lastReviewedAt: now.subtract(const Duration(days: 10)),
        againCount: 4,
      );
      final latest = WordReviewState(
        wordId: 'duplicate',
        dueAt: now.add(const Duration(days: 2)),
        lastReviewedAt: now.subtract(const Duration(days: 1)),
      );
      final queue = ReviewQueuePlanner.selectDue(
        states: [older, latest],
        now: now,
      );

      expect(queue, isEmpty);
    });

    test('uses stable word ID ordering for exact ties', () {
      final dueAt = now.subtract(const Duration(days: 1));
      final states = [
        WordReviewState(wordId: 'zebra', dueAt: dueAt),
        WordReviewState(wordId: 'apple', dueAt: dueAt),
      ];

      final queue = ReviewQueuePlanner.selectDue(states: states, now: now);

      expect(queue.map((state) => state.wordId), ['apple', 'zebra']);
    });
  });



  group('AdaptiveVocabularyQuizPlanner', () {
    final now = DateTime.utc(2026, 12, 31, 12);
    const words = [
      StudyWord(
        id: 'steady',
        word: 'steady',
        meaning: 'istikrarlı',
        example: 'Keep a steady pace.',
        translation: 'İstikrarlı bir tempo tuttur.',
        partOfSpeech: 'adjective',
      ),
      StudyWord(
        id: 'lapse',
        word: 'lapse',
        meaning: 'hata; aksama',
        example: 'A brief lapse in memory.',
        translation: 'Hafızada kısa süreli bir aksama.',
        partOfSpeech: 'noun',
      ),
      StudyWord(
        id: 'unseen',
        word: 'unseen',
        meaning: 'görülmemiş',
        example: 'An unseen problem.',
        translation: 'Görülmemiş bir sorun.',
        partOfSpeech: 'adjective',
      ),
      StudyWord(
        id: 'due',
        word: 'due',
        meaning: 'vadesi gelen',
        example: 'The review is due.',
        translation: 'Tekrar zamanı geldi.',
        partOfSpeech: 'adjective',
      ),
    ];

    test('prioritizes repeated lapses, due reviews, unseen, then future cards', () {
      final selected = AdaptiveVocabularyQuizPlanner.selectWords(
        words: words,
        now: now,
        states: [
          WordReviewState(
            wordId: 'steady',
            correctCount: 5,
            againCount: 0,
            dueAt: now.add(const Duration(days: 3)),
          ),
          WordReviewState(
            wordId: 'lapse',
            correctCount: 1,
            againCount: 2,
            dueAt: now.add(const Duration(days: 2)),
          ),
          WordReviewState(
            wordId: 'due',
            correctCount: 2,
            againCount: 0,
            dueAt: now.subtract(const Duration(days: 2)),
          ),
        ],
      );

      expect(
        selected.map((word) => word.id).toList(),
        ['lapse', 'due', 'unseen', 'steady'],
      );
    });

    test('limits output, removes duplicate word IDs, and is immutable', () {
      final selected = AdaptiveVocabularyQuizPlanner.selectWords(
        words: [words.first, words.first, words.last],
        states: const [],
        now: now,
        limit: 1,
      );

      expect(selected, hasLength(1));
      expect(selected.single.id, 'due');
      expect(
        () => selected.add(words.last),
        throwsUnsupportedError,
      );
      expect(
        AdaptiveVocabularyQuizPlanner.selectWords(
          words: words,
          states: const [],
          now: now,
          limit: 0,
        ),
        isEmpty,
      );
    });


    test('uses meaning-level review history when prioritizing a headword', () {
      const multiSense = StudyWord(
        id: 'break',
        word: 'break',
        meaning: 'kırmak',
        example: 'Do not break it.',
        translation: 'Onu kırma.',
        partOfSpeech: 'verb',
        senses: [
          StudyWordSense(
            id: 'break_pause',
            meaning: 'ara vermek',
            partOfSpeech: 'noun',
            example: 'Take a break.',
            translation: 'Ara ver.',
          ),
        ],
      );
      final selected = AdaptiveVocabularyQuizPlanner.selectWords(
        words: [
          words.first,
          multiSense,
          words.last,
        ],
        states: [
          const WordReviewState(
            wordId: 'break_pause',
            correctCount: 1,
            againCount: 2,
            dueAt: null,
          ),
        ],
        now: now,
      );

      expect(selected.first.id, 'break');
    });

    test('uses latest duplicate review state for adaptive priority', () {
      final selected = AdaptiveVocabularyQuizPlanner.selectWords(
        words: [words.first, words.last],
        states: [
          WordReviewState(
            wordId: 'steady',
            correctCount: 1,
            againCount: 3,
            dueAt: now.subtract(const Duration(days: 2)),
            lastReviewedAt: now.subtract(const Duration(days: 5)),
          ),
          WordReviewState(
            wordId: 'steady',
            correctCount: 5,
            againCount: 0,
            dueAt: now.add(const Duration(days: 2)),
            lastReviewedAt: now.subtract(const Duration(days: 1)),
          ),
        ],
        now: now,
      );

      expect(selected.map((word) => word.id).toList(), ['due', 'steady']);
    });

    test('ignores negative counters when prioritizing adaptive words', () {
      final selected = AdaptiveVocabularyQuizPlanner.selectWords(
        words: [words.first, words[1]],
        states: [
          const WordReviewState(
            wordId: 'steady',
            correctCount: -4,
            againCount: 5,
          ),
        ],
        now: now,
      );

      expect(selected.first.id, 'steady');
    });

    test('treats missing history as unseen rather than low performance', () {
      final selected = AdaptiveVocabularyQuizPlanner.selectWords(
        words: words,
        states: const [],
        now: now,
      );

      expect(selected.map((word) => word.id).toSet(),
          words.map((word) => word.id).toSet());
    });
  });

  group('WordPracticePlanner', () {
    test('selects repeatedly difficult words and sorts by score', () {
      final selected = WordPracticePlanner.select(
        states: const [
          WordReviewState(
            wordId: 'medium',
            correctCount: 2,
            againCount: 2,
            easeFactor: 2.3,
          ),
          WordReviewState(
            wordId: 'hard',
            correctCount: 1,
            againCount: 4,
            easeFactor: 1.5,
          ),
          WordReviewState(
            wordId: 'not-enough-data',
            correctCount: 0,
            againCount: 2,
          ),
          WordReviewState(
            wordId: 'easy',
            correctCount: 8,
            againCount: 0,
          ),
        ],
      );

      expect(selected.map((state) => state.wordId), ['hard', 'medium']);
    });

    test('keeps only the latest state for duplicate word ids', () {
      final selected = WordPracticePlanner.select(
        states: [
          WordReviewState(
            wordId: 'same',
            correctCount: 1,
            againCount: 4,
            lastReviewedAt: DateTime.utc(2026, 1, 1),
          ),
          WordReviewState(
            wordId: 'same',
            correctCount: 5,
            againCount: 0,
            lastReviewedAt: DateTime.utc(2026, 1, 2),
          ),
          const WordReviewState(
            wordId: 'other',
            correctCount: 1,
            againCount: 3,
          ),
        ],
      );

      expect(selected.map((state) => state.wordId), ['other']);
    });

    test('ignores negative counters when finding difficult words', () {
      final selected = WordPracticePlanner.select(
        states: const [
          WordReviewState(
            wordId: 'negative',
            correctCount: -5,
            againCount: 5,
          ),
          WordReviewState(
            wordId: 'difficult',
            correctCount: 1,
            againCount: 3,
          ),
        ],
      );

      expect(selected.map((state) => state.wordId), ['difficult']);
    });

    test('respects limit and returns immutable results', () {
      final selected = WordPracticePlanner.select(
        states: const [
          WordReviewState(wordId: 'a', correctCount: 1, againCount: 4),
          WordReviewState(wordId: 'b', correctCount: 1, againCount: 3),
        ],
        limit: 1,
      );

      expect(selected, hasLength(1));
      expect(() => selected.add(const WordReviewState(wordId: 'c')),
          throwsUnsupportedError);
    });

    test('returns empty list for a non-positive limit', () {
      final selected = WordPracticePlanner.select(
        states: const [
          WordReviewState(wordId: 'a', correctCount: 1, againCount: 4),
        ],
        limit: 0,
      );

      expect(selected, isEmpty);
    });
  });



  group('WeeklyLearningReport', () {
    test('summarizes active days, time, and reviewed words', () {
      final report = WeeklyLearningReport.fromDailyTotals(
        studySeconds: [600, 0, 900, 300, 0, 0, 1200],
        wordsReviewed: [5, 0, 3, 2, 0, 0, 8],
      );

      expect(report.activeDays, 4);
      expect(report.totalStudySeconds, 3000);
      expect(report.totalWordsReviewed, 18);
      expect(report.averageSecondsPerActiveDay, 750);
    });

    test('uses only the latest seven daily totals', () {
      final report = WeeklyLearningReport.fromDailyTotals(
        studySeconds: [100, 200, 300, 400, 500, 600, 700, 800, 900],
        wordsReviewed: [1, 2, 3, 4, 5, 6, 7, 8, 9],
      );

      expect(report.activeDays, 7);
      expect(report.totalStudySeconds, 4200);
      expect(report.totalWordsReviewed, 42);
      expect(report.averageSecondsPerActiveDay, 600);
    });

    test('handles empty and negative inputs safely', () {
      final report = WeeklyLearningReport.fromDailyTotals(
        studySeconds: [-10, 0],
        wordsReviewed: [-2, 0],
      );

      expect(report.activeDays, 0);
      expect(report.totalStudySeconds, 0);
      expect(report.totalWordsReviewed, 0);
      expect(report.averageSecondsPerActiveDay, 0);
    });
  });

  group('WordLearningHistoryPlanner', () {
    final now = DateTime.utc(2026, 12, 30, 12);

    test('returns reviewed words newest first and excludes unseen words', () {
      final history = WordLearningHistoryPlanner.latest(
        states: [
          WordReviewState(
            wordId: 'older',
            lastReviewedAt: now.subtract(const Duration(days: 2)),
          ),
          const WordReviewState(wordId: 'unseen'),
          WordReviewState(
            wordId: 'newest',
            lastReviewedAt: now,
          ),
        ],
      );

      expect(history.map((state) => state.wordId), ['newest', 'older']);
    });

    test('keeps only the newest record for each word', () {
      final history = WordLearningHistoryPlanner.latest(
        states: [
          WordReviewState(
            wordId: 'repeat',
            correctCount: 1,
            againCount: 3,
            lastReviewedAt: now.subtract(const Duration(days: 3)),
          ),
          WordReviewState(
            wordId: 'other',
            lastReviewedAt: now.subtract(const Duration(days: 1)),
          ),
          WordReviewState(
            wordId: 'repeat',
            correctCount: 4,
            againCount: 1,
            lastReviewedAt: now,
          ),
        ],
      );

      expect(history.map((state) => state.wordId), ['repeat', 'other']);
      expect(history.first.correctCount, 4);
      expect(history.first.againCount, 1);
    });

    test('uses stable IDs for equal timestamps and respects limit', () {
      final history = WordLearningHistoryPlanner.latest(
        states: [
          WordReviewState(wordId: 'z', lastReviewedAt: now),
          WordReviewState(wordId: 'a', lastReviewedAt: now),
          WordReviewState(
            wordId: 'older',
            lastReviewedAt: now.subtract(const Duration(days: 1)),
          ),
        ],
        limit: 2,
      );

      expect(history.map((state) => state.wordId), ['a', 'z']);
      expect(
        () => history.add(const WordReviewState(wordId: 'x')),
        throwsUnsupportedError,
      );
    });

    test('returns empty for a non-positive limit', () {
      expect(
        WordLearningHistoryPlanner.latest(
          states: const [],
          limit: 0,
        ),
        isEmpty,
      );
    });
  });

  group('DailyStudyPlan', () {
    test('keeps new learning modest when there is a large review backlog', () {
      final plan = DailyStudyPlan.build(
        dailyGoalMinutes: 15,
        studiedSeconds: 0,
        dueReviewCount: 12,
        unseenWordCount: 20,
      );

      expect(plan.remainingMinutes, 15);
      expect(plan.reviewWords, 12);
      expect(plan.newWords, 3);
    });

    test('does not recommend new words after daily goal is reached', () {
      final plan = DailyStudyPlan.build(
        dailyGoalMinutes: 10,
        studiedSeconds: 600,
        dueReviewCount: 4,
        unseenWordCount: 20,
      );

      expect(plan.remainingMinutes, 0);
      expect(plan.reviewWords, 4);
      expect(plan.newWords, 0);
    });

    test('caps review workload and available new words', () {
      final plan = DailyStudyPlan.build(
        dailyGoalMinutes: 30,
        studiedSeconds: 0,
        dueReviewCount: 40,
        unseenWordCount: 2,
      );

      expect(plan.reviewWords, 20);
      expect(plan.newWords, 2);
    });

    test('reduces new words when recent recall is below fifty percent', () {
      final plan = DailyStudyPlan.build(
        dailyGoalMinutes: 15,
        studiedSeconds: 0,
        dueReviewCount: 0,
        unseenWordCount: 20,
        recallRate: 0.4,
      );

      expect(plan.newWords, 3);
    });

    test('keeps the normal plan when recall data is unavailable', () {
      final plan = DailyStudyPlan.build(
        dailyGoalMinutes: 15,
        studiedSeconds: 0,
        dueReviewCount: 0,
        unseenWordCount: 20,
      );

      expect(plan.newWords, 5);
    });

    test('does not reduce new words when recall is at the threshold', () {
      final plan = DailyStudyPlan.build(
        dailyGoalMinutes: 15,
        studiedSeconds: 0,
        dueReviewCount: 0,
        unseenWordCount: 20,
        recallRate: 0.5,
      );

      expect(plan.newWords, 5);
    });

    test('treats invalid recall rates as unavailable and negative caps as zero', () {
      final plan = DailyStudyPlan.build(
        dailyGoalMinutes: 15,
        studiedSeconds: 0,
        dueReviewCount: 8,
        unseenWordCount: 10,
        recallRate: 1.5,
        maxReviewWords: -3,
      );

      expect(plan.reviewWords, 0);
      expect(plan.newWords, 5);
    });

    test('handles short goals and partial minutes conservatively', () {
      final plan = DailyStudyPlan.build(
        dailyGoalMinutes: 5,
        studiedSeconds: 240,
        dueReviewCount: 0,
        unseenWordCount: 10,
      );

      expect(plan.remainingMinutes, 1);
      expect(plan.newWords, 1);
    });

    test('does not create negative workload from invalid inputs', () {
      final plan = DailyStudyPlan.build(
        dailyGoalMinutes: -5,
        studiedSeconds: -60,
        dueReviewCount: -2,
        unseenWordCount: -3,
      );

      expect(plan.remainingMinutes, 0);
      expect(plan.reviewWords, 0);
      expect(plan.newWords, 0);
    });
  });


  group('GrammarMasteryRoutePlanner', () {
    test('assigns stages using sufficient and recent evidence', () {
      final developing = GrammarTopicMastery(
        topicId: 'articles',
        lifetimeAttempts: 4,
        lifetimeCorrect: 2,
        recentAttempts: 4,
        recentCorrect: 2,
        lastPracticedAt: DateTime(2026, 12, 31),
      );
      final secure = GrammarTopicMastery(
        topicId: 'present-perfect',
        lifetimeAttempts: 8,
        lifetimeCorrect: 7,
        recentAttempts: 4,
        recentCorrect: 3,
        lastPracticedAt: DateTime(2026, 12, 31),
      );
      final mastered = GrammarTopicMastery(
        topicId: 'passive-voice',
        lifetimeAttempts: 12,
        lifetimeCorrect: 11,
        recentAttempts: 5,
        recentCorrect: 5,
        lastPracticedAt: DateTime(2026, 12, 31),
      );

      expect(developing.stage, GrammarMasteryStage.developing);
      expect(secure.stage, GrammarMasteryStage.secure);
      expect(mastered.stage, GrammarMasteryStage.mastered);
      expect(GrammarMasteryStage.newlyLearned.label, 'Yeni öğrenildi');
    });

    test('bounds invalid lifetime and recent accuracy counters', () {
      final mastery = GrammarTopicMastery(
        topicId: 'invalid-counters',
        lifetimeAttempts: 5,
        lifetimeCorrect: 9,
        recentAttempts: 3,
        recentCorrect: -2,
        lastPracticedAt: DateTime(2026, 12, 31),
      );

      expect(mastery.lifetimeAccuracy, 1);
      expect(mastery.recentAccuracy, 0);
      expect(mastery.effectiveAccuracy, closeTo(0.35, 0.0001));
      expect(mastery.priority, 65);
    });

    test('treats negative attempt counts as no evidence', () {
      final mastery = GrammarTopicMastery(
        topicId: 'negative-attempts',
        lifetimeAttempts: -4,
        lifetimeCorrect: 3,
        recentAttempts: -2,
        recentCorrect: 1,
        lastPracticedAt: null,
      );

      expect(mastery.lifetimeAccuracy, 0);
      expect(mastery.recentAccuracy, isNull);
      expect(mastery.effectiveAccuracy, 0);
      expect(mastery.stage, GrammarMasteryStage.developing);
    });

    test('orders developing topics before secure and mastered topics', () {
      final route = GrammarMasteryRoutePlanner.build(
        topics: const [
          GrammarTopicPerformance(
            topicId: 'mastered',
            attempts: 12,
            correct: 11,
          ),
          GrammarTopicPerformance(
            topicId: 'developing',
            attempts: 4,
            correct: 2,
          ),
          GrammarTopicPerformance(
            topicId: 'secure',
            attempts: 8,
            correct: 7,
          ),
        ],
        masteries: [
          GrammarTopicMastery(
            topicId: 'mastered',
            lifetimeAttempts: 12,
            lifetimeCorrect: 11,
            recentAttempts: 5,
            recentCorrect: 5,
            lastPracticedAt: DateTime(2026, 12, 31),
          ),
          GrammarTopicMastery(
            topicId: 'developing',
            lifetimeAttempts: 4,
            lifetimeCorrect: 2,
            recentAttempts: 4,
            recentCorrect: 2,
            lastPracticedAt: DateTime(2026, 12, 31),
          ),
          GrammarTopicMastery(
            topicId: 'secure',
            lifetimeAttempts: 8,
            lifetimeCorrect: 7,
            recentAttempts: 4,
            recentCorrect: 3,
            lastPracticedAt: DateTime(2026, 12, 31),
          ),
        ],
      );

      expect(
        route.map((item) => item.topicId),
        ['developing', 'secure', 'mastered'],
      );
      expect(route.first.action, contains('Kısa konu tekrarı'));
      expect(route.last.action, contains('karma test'));
    });

    test('treats unattempted topics as newly learned and is immutable', () {
      final route = GrammarMasteryRoutePlanner.build(
        topics: const [
          GrammarTopicPerformance(
            topicId: 'new-topic',
            attempts: 0,
            correct: 0,
          ),
        ],
        masteries: [],
      );

      expect(route.single.stage, GrammarMasteryStage.newlyLearned);
      expect(route.single.accuracy, 0);
      expect(() => route.add(route.single), throwsUnsupportedError);
    });
  });

  group('GrammarTopicMasteryPlanner', () {
    test('weights recent accuracy after enough recent answers', () {
      final mastery = GrammarTopicMasteryPlanner.build(
        now: DateTime(2026, 12, 31),
        dailyTopicStats: {
          '2026-12-01': {
            'articles': const GrammarTopicPerformance(
              topicId: 'articles',
              attempts: 10,
              correct: 5,
            ),
          },
          '2026-12-30': {
            'articles': const GrammarTopicPerformance(
              topicId: 'articles',
              attempts: 10,
              correct: 9,
            ),
          },
        },
      );

      expect(mastery, hasLength(1));
      expect(mastery.single.lifetimeAttempts, 20);
      expect(mastery.single.lifetimeAccuracy, 0.7);
      expect(mastery.single.recentAttempts, 10);
      expect(mastery.single.recentAccuracy, 0.9);
      expect(mastery.single.effectiveAccuracy, closeTo(0.83, 0.0001));
    });

    test('does not overreact to fewer than three recent answers', () {
      final mastery = GrammarTopicMasteryPlanner.build(
        now: DateTime(2026, 12, 31),
        dailyTopicStats: {
          '2026-12-30': {
            'wish': const GrammarTopicPerformance(
              topicId: 'wish',
              attempts: 2,
              correct: 0,
            ),
          },
          '2026-12-01': {
            'wish': const GrammarTopicPerformance(
              topicId: 'wish',
              attempts: 8,
              correct: 6,
            ),
          },
        },
      );

      expect(mastery.single.recentAttempts, 2);
      expect(mastery.single.effectiveAccuracy, 0.6);
    });

    test('excludes records outside the recent window and future dates', () {
      final mastery = GrammarTopicMasteryPlanner.build(
        now: DateTime(2026, 12, 31),
        dailyTopicStats: {
          '2026-12-17': {
            'past': const GrammarTopicPerformance(
              topicId: 'past',
              attempts: 5,
              correct: 4,
            ),
          },
          '2027-01-01': {
            'future': const GrammarTopicPerformance(
              topicId: 'future',
              attempts: 5,
              correct: 0,
            ),
          },
        },
      );

      expect(mastery, hasLength(1));
      expect(mastery.single.topicId, 'past');
      expect(mastery.single.recentAttempts, 0);
      expect(mastery.single.lastPracticedAt, DateTime(2026, 12, 17));
    });

    test('accepts only canonical valid calendar-date keys', () {
      final mastery = GrammarTopicMasteryPlanner.build(
        now: DateTime(2026, 12, 31),
        dailyTopicStats: {
          '2026-12-30': {
            'articles': const GrammarTopicPerformance(
              topicId: 'articles',
              attempts: 3,
              correct: 2,
            ),
          },
          '2026-12-30T12:00:00Z': {
            'articles': const GrammarTopicPerformance(
              topicId: 'articles',
              attempts: 7,
              correct: 0,
            ),
          },
          '2026-02-30': {
            'articles': const GrammarTopicPerformance(
              topicId: 'articles',
              attempts: 5,
              correct: 0,
            ),
          },
          '2026-2-3': {
            'articles': const GrammarTopicPerformance(
              topicId: 'articles',
              attempts: 9,
              correct: 0,
            ),
          },
        },
      );

      expect(mastery, hasLength(1));
      expect(mastery.single.lifetimeAttempts, 3);
      expect(mastery.single.lifetimeCorrect, 2);
      expect(mastery.single.lastPracticedAt, DateTime(2026, 12, 30));
    });

    test('uses stable priority ordering and respects limits', () {
      final mastery = GrammarTopicMasteryPlanner.build(
        now: DateTime(2026, 12, 31),
        dailyTopicStats: {
          '2026-12-31': {
            'z-topic': const GrammarTopicPerformance(
              topicId: 'z-topic',
              attempts: 5,
              correct: 2,
            ),
            'a-topic': const GrammarTopicPerformance(
              topicId: 'a-topic',
              attempts: 5,
              correct: 2,
            ),
            'strong': const GrammarTopicPerformance(
              topicId: 'strong',
              attempts: 5,
              correct: 5,
            ),
          },
        },
        limit: 2,
      );

      expect(mastery.map((item) => item.topicId), ['a-topic', 'z-topic']);
      expect(() => mastery.add(mastery.first), throwsUnsupportedError);
    });
  });

  group('GrammarTopicSchedulePlanner', () {
    test('schedules weak topics sooner and marks overdue topics', () {
      final now = DateTime(2026, 12, 30, 12);
      final schedules = GrammarTopicSchedulePlanner.build(
        topics: const [
          GrammarTopicPerformance(topicId: 'strong', attempts: 10, correct: 9),
          GrammarTopicPerformance(topicId: 'weak', attempts: 10, correct: 4),
          GrammarTopicPerformance(topicId: 'medium', attempts: 10, correct: 6),
        ],
        lastPracticedAt: {
          'strong': DateTime(2026, 12, 29),
          'weak': DateTime(2026, 12, 28),
          'medium': DateTime(2026, 12, 28),
        },
        now: now,
      );

      expect(schedules.first.topicId, 'weak');
      expect(schedules.first.intervalDays, 1);
      expect(schedules.first.isDue, isTrue);
      expect(schedules.first.nextReviewAt, DateTime(2026, 12, 29));
      expect(schedules.last.topicId, 'strong');
      expect(schedules.last.intervalDays, 14);
      expect(schedules.last.isDue, isFalse);
    });

    test('new topics are due immediately and weak evidence is ignored', () {
      final now = DateTime(2026, 12, 30);
      final schedules = GrammarTopicSchedulePlanner.build(
        topics: const [
          GrammarTopicPerformance(topicId: 'new-topic', attempts: 5, correct: 3),
          GrammarTopicPerformance(topicId: 'few', attempts: 4, correct: 0),
        ],
        lastPracticedAt: {},
        now: now,
      );

      expect(schedules, hasLength(1));
      expect(schedules.single.isDue, isTrue);
      expect(schedules.single.nextReviewAt, now);
    });

    test('deduplicates repeated topic IDs before scheduling', () {
      final schedules = GrammarTopicSchedulePlanner.build(
        topics: const [
          GrammarTopicPerformance(topicId: 'articles', attempts: 8, correct: 7),
          GrammarTopicPerformance(topicId: ' articles ', attempts: 8, correct: 4),
          GrammarTopicPerformance(topicId: 'articles', attempts: 5, correct: 1),
        ],
        lastPracticedAt: {},
        now: DateTime(2027, 1, 1),
      );

      expect(schedules, hasLength(1));
      expect(schedules.single.topicId, 'articles');
      expect(schedules.single.attempts, 8);
      expect(schedules.single.accuracy, 0.5);
    });

    test('uses deterministic ordering and respects limit', () {
      final schedules = GrammarTopicSchedulePlanner.build(
        topics: const [
          GrammarTopicPerformance(topicId: 'z', attempts: 10, correct: 5),
          GrammarTopicPerformance(topicId: 'a', attempts: 10, correct: 5),
          GrammarTopicPerformance(topicId: 'b', attempts: 10, correct: 5),
        ],
        lastPracticedAt: {},
        now: DateTime(2026, 12, 30),
        limit: 2,
      );

      expect(schedules.map((item) => item.topicId), ['a', 'b']);
      expect(() => schedules.add(
            GrammarTopicSchedule(
              topicId: 'extra',
              accuracy: 0.5,
              attempts: 10,
              nextReviewAt: DateTime(2026, 12, 30),
              intervalDays: 3,
              isDue: true,
            ),
          ), throwsUnsupportedError);
    });
  });

  group('GrammarTopicSchedulePlanner recent evidence', () {
    test('uses aggregated lifetime attempts with aggregated mastery accuracy', () {
      final mastery = GrammarTopicMastery(
        topicId: 'articles',
        lifetimeAttempts: 20,
        lifetimeCorrect: 12,
        recentAttempts: 5,
        recentCorrect: 5,
        lastPracticedAt: DateTime(2027, 1, 1),
      );
      final schedules = GrammarTopicSchedulePlanner.build(
        topics: const [
          GrammarTopicPerformance(
            topicId: 'articles',
            attempts: 2,
            correct: 1,
          ),
        ],
        lastPracticedAt: {
          'articles': DateTime(2027, 1, 1),
        },
        masteryByTopic: {'articles': mastery},
        now: DateTime(2027, 1, 2),
      );

      expect(schedules, hasLength(1));
      expect(schedules.single.attempts, 20);
      expect(schedules.single.accuracy, closeTo(0.86, 0.0001));
      expect(schedules.single.intervalDays, 14);
    });

    test('uses recent improvement to extend the review interval', () {
      final mastery = GrammarTopicMastery(
        topicId: 'articles',
        lifetimeAttempts: 20,
        lifetimeCorrect: 10,
        recentAttempts: 10,
        recentCorrect: 9,
        lastPracticedAt: DateTime(2026, 12, 30),
      );
      final schedules = GrammarTopicSchedulePlanner.build(
        topics: const [
          GrammarTopicPerformance(
            topicId: 'articles',
            attempts: 20,
            correct: 10,
          ),
        ],
        lastPracticedAt: {
          'articles': DateTime(2026, 12, 30),
        },
        masteryByTopic: {'articles': mastery},
        now: DateTime(2027, 1, 2),
      );

      expect(schedules.single.accuracy, closeTo(0.76, 0.0001));
      expect(schedules.single.intervalDays, 7);
      expect(schedules.single.isDue, isFalse);
      expect(schedules.single.recentAccuracy, 0.9);
    });
  });

  group('GrammarTopicPlanner', () {
    test('prioritizes topics with the lowest measured accuracy', () {
      final recommendations = GrammarTopicPlanner.prioritize(
        topics: const [
          GrammarTopicPerformance(topicId: 'present-simple', attempts: 10, correct: 9),
          GrammarTopicPerformance(topicId: 'past-perfect', attempts: 12, correct: 5),
          GrammarTopicPerformance(topicId: 'passive-voice', attempts: 8, correct: 4),
        ],
      );

      expect(recommendations.map((item) => item.topicId),
          ['past-perfect', 'passive-voice', 'present-simple']);
      expect(recommendations.first.priority, 58);
    });

    test('deduplicates repeated topic IDs using strongest sample conservatively', () {
      final recommendations = GrammarTopicPlanner.prioritize(
        topics: const [
          GrammarTopicPerformance(topicId: 'wish', attempts: 6, correct: 5),
          GrammarTopicPerformance(topicId: ' wish ', attempts: 10, correct: 4),
          GrammarTopicPerformance(topicId: 'wish', attempts: 10, correct: 8),
        ],
      );

      expect(recommendations, hasLength(1));
      expect(recommendations.single.topicId, 'wish');
      expect(recommendations.single.attempts, 10);
      expect(recommendations.single.accuracy, 0.4);
    });

    test('ignores low-sample, empty and invalid topic records', () {
      final recommendations = GrammarTopicPlanner.prioritize(
        topics: const [
          GrammarTopicPerformance(topicId: 'few-answers', attempts: 4, correct: 0),
          GrammarTopicPerformance(topicId: '', attempts: 20, correct: 0),
          GrammarTopicPerformance(topicId: 'no-data', attempts: 0, correct: 0),
          GrammarTopicPerformance(topicId: 'invalid-count', attempts: 6, correct: -4),
        ],
      );

      expect(recommendations, isEmpty);
    });

    test('uses deterministic tie-breaking and respects result limit', () {
      final recommendations = GrammarTopicPlanner.prioritize(
        topics: const [
          GrammarTopicPerformance(topicId: 'z-topic', attempts: 10, correct: 5),
          GrammarTopicPerformance(topicId: 'a-topic', attempts: 10, correct: 5),
          GrammarTopicPerformance(topicId: 'b-topic', attempts: 10, correct: 5),
        ],
        limit: 2,
      );

      expect(recommendations.map((item) => item.topicId), ['a-topic', 'b-topic']);
      expect(() => recommendations.add(
            const GrammarPracticeRecommendation(
              topicId: 'extra',
              accuracy: 0,
              attempts: 5,
              priority: 100,
            ),
          ), throwsUnsupportedError);
    });
  });


  group('GrammarTopicLevelFilter', () {
    test('keeps only topics belonging to the selected CEFR level', () {
      final filtered = GrammarTopicLevelFilter.filter(
        topics: const [
          GrammarTopicPerformance(topicId: 'en-tr-a1-pronouns', attempts: 4, correct: 3),
          GrammarTopicPerformance(topicId: 'en-tr-b1-wish', attempts: 6, correct: 4),
          GrammarTopicPerformance(topicId: 'en-tr-b2-conditionals', attempts: 5, correct: 2),
        ],
        level: ' B1 ',
      );

      expect(filtered.map((topic) => topic.topicId), ['en-tr-b1-wish']);
    });

    test('normalizes case, removes duplicate IDs and rejects unsupported levels', () {
      final filtered = GrammarTopicLevelFilter.filter(
        topics: const [
          GrammarTopicPerformance(topicId: 'EN-TR-C1-CLEFT', attempts: 3, correct: 2),
          GrammarTopicPerformance(topicId: 'en-tr-c1-cleft', attempts: 5, correct: 4),
          GrammarTopicPerformance(topicId: 'en-tr-c2-expertise', attempts: 2, correct: 1),
        ],
        level: 'c1',
      );

      expect(filtered.map((topic) => topic.topicId), ['EN-TR-C1-CLEFT']);
      expect(GrammarTopicLevelFilter.filter(
        topics: const [],
        level: 'D1',
      ), isEmpty);
    });
  });

  group('AdaptiveStudyRoutePlanner', () {
    test('balances due reviews, weakest grammar topic, and new vocabulary', () {
      final route = AdaptiveStudyRoutePlanner.build(
        remainingMinutes: 20,
        dueReviewCount: 12,
        unseenWordCount: 40,
        grammarRecommendations: const [
          GrammarPracticeRecommendation(
            topicId: 'past-perfect',
            accuracy: 0.4,
            attempts: 10,
            priority: 60,
          ),
          GrammarPracticeRecommendation(
            topicId: 'articles',
            accuracy: 0.8,
            attempts: 10,
            priority: 20,
          ),
        ],
      );

      expect(route.steps.map((step) => step.activity).toList(), [
        StudyRouteActivity.vocabularyReview,
        StudyRouteActivity.grammarPractice,
        StudyRouteActivity.vocabularyNew,
      ]);
      expect(route.totalMinutes, 20);
      expect(route.steps[0].targetCount, 12);
      expect(route.steps[1].reason, contains('past-perfect'));
      expect(route.steps.last.targetCount, greaterThan(0));
    });

    test('returns an empty route when the daily goal is complete', () {
      final route = AdaptiveStudyRoutePlanner.build(
        remainingMinutes: 0,
        dueReviewCount: 10,
        unseenWordCount: 20,
      );

      expect(route.steps, isEmpty);
      expect(route.totalMinutes, 0);
    });

    test('does not invent tasks when no work is available', () {
      final route = AdaptiveStudyRoutePlanner.build(
        remainingMinutes: 10,
        dueReviewCount: 0,
        unseenWordCount: 0,
      );

      expect(route.steps, hasLength(1));
      expect(route.steps.single.activity, StudyRouteActivity.vocabularyNew);
      expect(route.steps.single.targetCount, 0);
      expect(route.totalMinutes, 10);
    });

    test('keeps route steps immutable and clamps negative workload', () {
      final route = AdaptiveStudyRoutePlanner.build(
        remainingMinutes: -5,
        dueReviewCount: -2,
        unseenWordCount: -8,
      );

      expect(route.totalMinutes, 0);
      expect(route.steps, isEmpty);
      expect(() => route.steps.add(
            const StudyRouteStep(
              activity: StudyRouteActivity.vocabularyNew,
              title: 'Extra',
              targetCount: 1,
              minutes: 1,
              reason: 'test',
            ),
          ), throwsUnsupportedError);
    });
  });

  group('LearningProfileReport', () {
    test('recommends the weakest domain only after minimum evidence', () {
      final report = LearningProfileReport.build(
        vocabularyAttempts: 20,
        vocabularyCorrect: 18,
        grammarAttempts: 12,
        grammarCorrect: 6,
      );

      expect(report.recommendedFocus?.domain, LearningDomain.grammar);
      expect(report.recommendedFocus?.accuracy, 0.5);
    });

    test('does not rank domains with insufficient or missing data', () {
      final report = LearningProfileReport.build(
        vocabularyAttempts: 4,
        vocabularyCorrect: 0,
        grammarAttempts: 0,
        grammarCorrect: 0,
      );

      expect(report.recommendedFocus, isNull);
      expect(
        report.metrics
            .where((metric) => metric.domain == LearningDomain.listening)
            .single
            .accuracy,
        isNull,
      );
    });

    test('clamps invalid counts and returns immutable domain metrics', () {
      final report = LearningProfileReport.build(
        vocabularyAttempts: -2,
        vocabularyCorrect: 99,
        grammarAttempts: 5,
        grammarCorrect: 7,
        minimumAttempts: 0,
      );

      final vocabulary = report.metrics
          .where((metric) => metric.domain == LearningDomain.vocabulary)
          .single;
      expect(vocabulary.attempts, 0);
      expect(vocabulary.accuracy, isNull);
      expect(report.minimumAttempts, 1);
      expect(() => report.metrics.add(
            const LearningDomainMetric(
              domain: LearningDomain.reading,
              attempts: 1,
              correct: 1,
            ),
          ), throwsUnsupportedError);
    });
  });

  group('WordRecallAnalytics', () {
    test('aggregates recall ratings without mixing them with XP', () {
      final analytics = WordRecallAnalytics.fromStates([
        const WordReviewState(
          wordId: 'apple',
          correctCount: 3,
          againCount: 1,
        ),
        const WordReviewState(
          wordId: 'book',
          correctCount: 1,
          againCount: 2,
        ),
        const WordReviewState(wordId: 'unused'),
      ]);

      expect(analytics.wordsTracked, 2);
      expect(analytics.totalRatings, 7);
      expect(analytics.correctRatings, 4);
      expect(analytics.againRatings, 3);
      expect(analytics.recallRate, closeTo(4 / 7, 0.0001));
      expect(analytics.wordsNeedingPractice, 1);
    });

    test('uses only the newest state for duplicate word IDs', () {
      final analytics = WordRecallAnalytics.fromStates([
        WordReviewState(
          wordId: 'same',
          correctCount: 1,
          againCount: 4,
          lastReviewedAt: DateTime.utc(2026, 12, 1),
        ),
        WordReviewState(
          wordId: 'same',
          correctCount: 4,
          againCount: 1,
          lastReviewedAt: DateTime.utc(2026, 12, 2),
        ),
      ]);

      expect(analytics.wordsTracked, 1);
      expect(analytics.totalRatings, 5);
      expect(analytics.correctRatings, 4);
      expect(analytics.againRatings, 1);
      expect(analytics.recallRate, 0.8);
      expect(analytics.wordsNeedingPractice, 0);
    });

    test('normalizes negative counters before calculating recall', () {
      final analytics = WordRecallAnalytics.fromStates(const [
        WordReviewState(
          wordId: 'malformed',
          correctCount: -3,
          againCount: 4,
        ),
      ]);

      expect(analytics.wordsTracked, 1);
      expect(analytics.totalRatings, 4);
      expect(analytics.correctRatings, 0);
      expect(analytics.againRatings, 4);
      expect(analytics.recallRate, 0);
      expect(analytics.wordsNeedingPractice, 1);
    });

    test('does not flag a word from fewer than three ratings', () {
      final analytics = WordRecallAnalytics.fromStates([
        const WordReviewState(
          wordId: 'new-word',
          correctCount: 0,
          againCount: 2,
        ),
      ]);

      expect(analytics.wordsNeedingPractice, 0);
      expect(analytics.recallRate, 0);
    });

    test('returns unavailable recall rate when there are no ratings', () {
      final analytics = WordRecallAnalytics.fromStates(const []);

      expect(analytics.wordsTracked, 0);
      expect(analytics.totalRatings, 0);
      expect(analytics.recallRate, isNull);
      expect(analytics.wordsNeedingPractice, 0);
    });
  });

  group('LearnerLevel', () {
    test('starts at level one with a bounded progress value', () {
      final level = LearnerLevel.fromTotalXp(0);

      expect(level.level, 1);
      expect(level.xpIntoLevel, 0);
      expect(level.xpForNextLevel, 100);
      expect(level.progress, 0);
    });

    test('moves to the next level at the exact threshold', () {
      final level = LearnerLevel.fromTotalXp(100);

      expect(level.level, 2);
      expect(level.xpIntoLevel, 0);
      expect(level.xpForNextLevel, 150);
    });

    test('does not confuse app level with language proficiency', () {
      final level = LearnerLevel.fromTotalXp(275);

      expect(level.level, 3);
      expect(level.xpIntoLevel, 25);
      expect(level.xpForNextLevel, 250);
      expect(level.progress, closeTo(0.1, 0.0001));
    });
  });

  test('XP is awarded by completed activity, not answer rating', () {
    expect(
      XpPolicy.pointsFor(LearningActivityType.vocabularyLesson),
      20,
    );
    expect(
      XpPolicy.pointsFor(LearningActivityType.vocabularyReview),
      15,
    );
    expect(
      XpPolicy.pointsFor(LearningActivityType.grammarLesson),
      25,
    );
    expect(
      XpPolicy.pointsFor(LearningActivityType.collocationPractice),
      15,
    );
    expect(
      XpPolicy.pointsFor(LearningActivityType.wordFamilyPractice),
      15,
    );
  });

  test('recall rate remains separate from XP', () {
    const result = StudySessionResult(
      reviewedWords: 5,
      knownWords: 3,
      reviewAgainWords: 2,
    );

    expect(result.selfReportedRecallRate, 0.6);
  });

  group('WordRelationshipEngine', () {
    test('groups lexical relations and removes duplicates ignoring case and spacing', () {
      final relations = WordRelationshipEngine.build(
        synonyms: ['rapid', ' swift ', 'RAPID', ''],
        antonyms: ['slow', ' swift'],
        wordFamily: ['rapidly', 'rapidity'],
        collocations: ['rapid growth', 'make rapid progress'],
      );

      expect(relations.map((item) => item.term).toList(), [
        'rapid',
        'swift',
        'slow',
        'rapidly',
        'rapidity',
        'rapid growth',
        'make rapid progress',
      ]);
      expect(relations.map((item) => item.type).toList(), [
        LexicalRelationType.synonym,
        LexicalRelationType.synonym,
        LexicalRelationType.antonym,
        LexicalRelationType.wordFamily,
        LexicalRelationType.wordFamily,
        LexicalRelationType.collocation,
        LexicalRelationType.collocation,
      ]);
    });

    test('returns immutable results and respects the requested limit', () {
      final relations = WordRelationshipEngine.build(
        synonyms: ['a', 'b', 'c'],
        antonyms: ['d'],
        limit: 2,
      );

      expect(relations, hasLength(2));
      expect(
        () => relations.add(
          const LexicalRelation(
            term: 'e',
            type: LexicalRelationType.synonym,
          ),
        ),
        throwsUnsupportedError,
      );
    });

    test('handles empty data and non-positive limits', () {
      expect(WordRelationshipEngine.build(), isEmpty);
      expect(
        WordRelationshipEngine.build(synonyms: ['rapid'], limit: 0),
        isEmpty,
      );
    });
  });


  group('ContextualVocabularyExercisePlanner', () {
    const words = [
      StudyWord(
        id: 'en-rapid',
        word: 'rapid',
        meaning: 'hızlı',
        example: 'The rapid growth surprised everyone.',
        translation: 'Hızlı büyüme herkesi şaşırttı.',
        partOfSpeech: 'adjective',
        senses: [
          StudyWordSense(
            id: 'rapid-fast',
            meaning: 'hızlı',
            partOfSpeech: 'adjective',
            example: 'The rapid train reached the city early.',
            translation: 'Hızlı tren şehre erken ulaştı.',
          ),
          StudyWordSense(
            id: 'rapid-steep',
            meaning: 'ani ve büyük',
            partOfSpeech: 'adjective',
            example: 'There was a rapid change in temperature.',
            translation: 'Sıcaklıkta ani bir değişim oldu.',
          ),
        ],
      ),
      StudyWord(
        id: 'en-careful',
        word: 'careful',
        meaning: 'dikkatli',
        example: 'Be careful when crossing the road.',
        translation: 'Yoldan geçerken dikkatli ol.',
        partOfSpeech: 'adjective',
      ),
      StudyWord(
        id: 'en-carefully',
        word: 'carefully',
        meaning: 'dikkatlice',
        example: 'Read the instructions carefully.',
        translation: 'Talimatları dikkatlice oku.',
        partOfSpeech: 'adverb',
      ),
      StudyWord(
        id: 'en-unmatched',
        word: 'unmatched',
        meaning: 'eşsiz',
        example: 'The result was remarkable.',
        translation: 'Sonuç dikkat çekiciydi.',
        partOfSpeech: 'adjective',
      ),
    ];

    test('creates one contextual exercise for each curated sense', () {
      final exercises = ContextualVocabularyExercisePlanner.build(
        words: words,
      );

      expect(exercises, hasLength(4));
      expect(exercises.take(2).map((item) => item.senseId), [
        'rapid-fast',
        'rapid-steep',
      ]);
      expect(exercises[0].prompt,
          'The _____ train reached the city early.');
      expect(exercises[1].prompt,
          'There was a _____ change in temperature.');
      expect(exercises[0].translation,
          'Hızlı tren şehre erken ulaştı.');
    });

    test('uses only same-part-of-speech distractors', () {
      final exercises = ContextualVocabularyExercisePlanner.build(
        words: words,
      );
      final rapidChoices = exercises.first.choices;

      expect(rapidChoices.first, 'rapid');
      expect(rapidChoices, contains('careful'));
      expect(rapidChoices, isNot(contains('carefully')));
      expect(rapidChoices, hasLength(3));
    });

    test('matches target headwords without case sensitivity', () {
      const word = StudyWord(
        id: 'en-quiet',
        word: 'quiet',
        meaning: 'sessiz',
        example: 'The QUIET room helped me focus.',
        translation: 'Sessiz oda odaklanmama yardımcı oldu.',
        partOfSpeech: 'adjective',
      );
      final exercises = ContextualVocabularyExercisePlanner.build(
        words: [word],
      );

      expect(exercises.single.prompt, 'The _____ room helped me focus.');
    });

    test('matches distractors to each individual word sense', () {
      const book = StudyWord(
        id: 'book',
        word: 'book',
        meaning: 'kitap',
        example: 'This book is interesting.',
        translation: 'Bu kitap ilginç.',
        partOfSpeech: 'noun',
        senses: [
          StudyWordSense(
            id: 'book-n',
            meaning: 'kitap',
            partOfSpeech: 'noun',
            example: 'I read a book.',
            translation: 'Kitap okurum.',
          ),
          StudyWordSense(
            id: 'book-v',
            meaning: 'rezervasyon yapmak',
            partOfSpeech: 'verb',
            example: 'I book a room.',
            translation: 'Bir oda ayırtırım.',
          ),
        ],
      );
      const novel = StudyWord(
        id: 'novel',
        word: 'novel',
        meaning: 'roman',
        example: 'I read a novel.',
        translation: 'Roman okurum.',
        partOfSpeech: 'noun',
      );
      const reserve = StudyWord(
        id: 'reserve',
        word: 'reserve',
        meaning: 'ayırtmak',
        example: 'Please reserve a table.',
        translation: 'Lütfen masa ayırt.',
        partOfSpeech: 'verb',
      );

      final exercises = ContextualVocabularyExercisePlanner.build(
        words: [book, novel, reserve],
        distractorCount: 1,
      );

      final bookExercises = exercises.where((item) => item.wordId == 'book').toList();
      expect(bookExercises, hasLength(2));
      expect(bookExercises[0].senseId, 'book-n');
      expect(bookExercises[0].choices, contains('novel'));
      expect(bookExercises[0].choices, isNot(contains('reserve')));
      expect(bookExercises[1].senseId, 'book-v');
      expect(bookExercises[1].choices, contains('reserve'));
      expect(bookExercises[1].choices, isNot(contains('novel')));
    });

    test('skips examples that do not contain the target headword', () {
      final exercises = ContextualVocabularyExercisePlanner.build(
        words: [words.last],
      );

      expect(exercises, isEmpty);
    });

    test('respects limits and returns an immutable list', () {
      final exercises = ContextualVocabularyExercisePlanner.build(
        words: words,
        limit: 1,
      );

      expect(exercises, hasLength(1));
      expect(
        () => exercises.add(exercises.first),
        throwsUnsupportedError,
      );
      expect(
        ContextualVocabularyExercisePlanner.build(words: words, limit: 0),
        isEmpty,
      );
    });
  });



  group('WordFamilyExercisePlanner', () {
    const words = [
      StudyWord(
        id: 'decide',
        word: 'decide',
        meaning: 'karar vermek',
        example: 'I decide now.',
        translation: 'Şimdi karar veriyorum.',
        partOfSpeech: 'verb',
        wordFamily: ['decision', 'decisive', '  decision  '],
      ),
      StudyWord(
        id: 'move',
        word: 'move',
        meaning: 'hareket etmek',
        example: 'Move slowly.',
        translation: 'Yavaş hareket et.',
        partOfSpeech: 'verb',
        wordFamily: ['movement', 'movable'],
      ),
    ];

    test('creates word-family questions with distinct curated distractors', () {
      final exercises = WordFamilyExercisePlanner.build(words: words);

      expect(exercises, hasLength(4));
      for (final exercise in exercises) {
        expect(exercise.choices, contains(exercise.answer));
        expect(exercise.choices.toSet(), hasLength(exercise.choices.length));
        expect(exercise.choices.length, greaterThan(1));
      }
      expect(exercises.first.headword, 'decide');
      expect(exercises.first.answer, 'decision');
      expect(exercises.first.choices, contains('movement'));
    });

    test('deduplicates terms and returns immutable results', () {
      final exercises = WordFamilyExercisePlanner.build(
        words: words,
        limit: 2,
      );

      expect(exercises, hasLength(2));
      expect(
        () => exercises.add(exercises.first),
        throwsUnsupportedError,
      );
    });

    test('handles insufficient family data and invalid limits', () {
      expect(
        WordFamilyExercisePlanner.build(words: [words.first]),
        isEmpty,
      );
      expect(
        WordFamilyExercisePlanner.build(words: words, limit: 0),
        isEmpty,
      );
      expect(
        WordFamilyExercisePlanner.build(words: words, distractorCount: 0),
        isEmpty,
      );
    });
  });

  group('CollocationExercisePlanner', () {
    const words = [
      StudyWord(
        id: 'make',
        word: 'make',
        meaning: 'yapmak',
        example: 'I make breakfast.',
        translation: 'Kahvaltı hazırlarım.',
        partOfSpeech: 'verb',
        collocations: ['make a decision', 'make progress', '  make a decision  ', 'make   a decision'],
      ),
      StudyWord(
        id: 'take',
        word: 'take',
        meaning: 'almak',
        example: 'Take a seat.',
        translation: 'Otur.',
        partOfSpeech: 'verb',
        collocations: ['take a break', 'take responsibility'],
      ),
      StudyWord(
        id: 'heavy',
        word: 'heavy',
        meaning: 'ağır',
        example: 'A heavy bag.',
        translation: 'Ağır bir çanta.',
        partOfSpeech: 'adjective',
        collocations: ['heavy rain'],
      ),
    ];

    test('creates curated questions with distinct distractors', () {
      final exercises = CollocationExercisePlanner.build(words: words);

      expect(exercises, hasLength(5));
      for (final exercise in exercises) {
        expect(exercise.choices, contains(exercise.answer));
        expect(exercise.choices.toSet(), hasLength(exercise.choices.length));
        expect(exercise.choices.length, greaterThan(1));
      }
      expect(exercises.first.headword, 'make');
      expect(exercises.first.answer, 'make a decision');
    });

    test('removes repeated phrases and returns immutable results', () {
      final exercises = CollocationExercisePlanner.build(
        words: words,
        limit: 2,
      );

      expect(exercises, hasLength(2));
      expect(
        () => exercises.add(exercises.first),
        throwsUnsupportedError,
      );
      expect(
        exercises.first.choices.toSet(),
        hasLength(exercises.first.choices.length),
      );
    });

    test('handles insufficient data and non-positive limits', () {
      expect(
        CollocationExercisePlanner.build(words: [words.first]),
        isEmpty,
      );
      expect(
        CollocationExercisePlanner.build(words: words, limit: 0),
        isEmpty,
      );
      expect(
        CollocationExercisePlanner.build(words: words, distractorCount: 0),
        isEmpty,
      );
    });
  });
}
