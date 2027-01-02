import 'package:flutter/material.dart';
import 'package:wordmaster/learning_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/features/progress/presentation/learning_statistics_screen.dart';
import 'package:wordmaster/progress_repository.dart';
import 'support/tall_view.dart';

void main() {
  testWidgets('shows weekly totals and each day in the report', (tester) async {
    useTallView(tester);
    final repository = InMemoryProgressRepository();
    await repository.recordStudyDuration(
      sessionId: 'report-study',
      duration: const Duration(minutes: 25),
      completedAt: DateTime(2026, 12, 31, 18),
    );
    await repository.recordLearningResult(
      sessionId: 'report-vocab',
      activity: LearningActivityType.vocabularyLesson,
      itemsCompleted: 10,
      correctAnswers: 8,
      completedAt: DateTime(2026, 12, 31, 18),
    );
    await repository.recordLearningResult(
      sessionId: 'report-grammar',
      activity: LearningActivityType.grammarLesson,
      itemsCompleted: 4,
      correctAnswers: 3,
      completedAt: DateTime(2026, 12, 31, 18),
    );
    final summary = WeeklyLearningSummary.fromProgress(
      await repository.load(),
      endDate: DateTime(2026, 12, 31),
    );
    String? openedTopic;

    await tester.pumpWidget(
      MaterialApp(
        home: LearningStatisticsScreen(
          summary: summary,
          level: 'B1',
          grammarTopics: const [
            GrammarTopicPerformance(
              topicId: 'present-perfect',
              attempts: 10,
              correct: 7,
            ),
            GrammarTopicPerformance(
              topicId: 'passive-voice',
              attempts: 8,
              correct: 3,
            ),
          ],
          grammarMasteries: [
            GrammarTopicMastery(
              topicId: 'present-perfect',
              lifetimeAttempts: 10,
              lifetimeCorrect: 7,
              recentAttempts: 10,
              recentCorrect: 9,
              lastPracticedAt: DateTime(2026, 12, 30),
            ),
            GrammarTopicMastery(
              topicId: 'passive-voice',
              lifetimeAttempts: 8,
              lifetimeCorrect: 3,
              recentAttempts: 5,
              recentCorrect: 4,
              lastPracticedAt: DateTime(2026, 12, 29),
            ),
          ],
          grammarLastPracticedAt: {
            'present-perfect': DateTime(2026, 12, 30),
            'passive-voice': DateTime(2026, 12, 29),
          },
          now: DateTime(2027, 1, 2),
          onOpenGrammarTopic: (topicId) => openedTopic = topicId,
        ),
      ),
    );

    expect(find.text('B1 seviyesi • Son 7 gün'), findsOneWidget);
    expect(find.text('25 dk'), findsAtLeastNWidgets(2));
    expect(find.text('Doğru kelime yanıtı'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    expect(find.text('75%'), findsOneWidget);
    expect(find.text('Konu bazında gramer performansı'), findsOneWidget);
    expect(find.text('passive voice'), findsWidgets);
    expect(find.text('present perfect'), findsNWidgets(3));
    expect(find.text('65%'), findsOneWidget);
    expect(find.text('83%'), findsOneWidget);
    expect(find.text('Son 14 gün: 4/5 doğru • 80%'), findsOneWidget);
    expect(find.text('Son 14 gün: 9/10 doğru • 90%'), findsOneWidget);
    expect(find.text('Ustalık aşaması: Gelişiyor'), findsOneWidget);
    expect(find.text('Ustalık aşaması: İyi öğrenildi'), findsOneWidget);
    expect(find.text('Kişisel gramer öğrenme rotan'), findsOneWidget);
    expect(find.text('Akıllı gramer tekrar planı'), findsOneWidget);
    final routeLaunch = find.widgetWithText(TextButton, 'Konuyu çalış').first;
    await tester.ensureVisible(routeLaunch);
    await tester.pump();
    await tester.tap(routeLaunch);
    expect(openedTopic, 'passive-voice');
    expect(find.text('1 konu tekrar zamanı geldi'), findsOneWidget);
    expect(find.text('Tekrar zamanı geldi'), findsOneWidget);
    expect(find.text('Tekrar: 06.01.2027'), findsOneWidget);
    openedTopic = null;
    await tester.ensureVisible(find.byTooltip('Konuyu çalış'));
    await tester.pump();
    await tester.tap(find.byTooltip('Konuyu çalış'));
    expect(openedTopic, 'passive-voice');
    expect(find.text('Günlük çalışma dökümü'), findsOneWidget);
    expect(find.textContaining('Perşembe • 31.12'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNWidgets(15));
  });

  testWidgets('shows reading skill performance when listening data is absent', (tester) async {
    final summary = WeeklyLearningSummary.fromProgress(
      const LearnerProgress(),
      endDate: DateTime(2026, 12, 31),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: LearningStatisticsScreen(
          summary: summary,
          level: 'B1',
          readingSkills: const [
            GrammarTopicPerformance(
              topicId: 'detail',
              attempts: 10,
              correct: 8,
            ),
            GrammarTopicPerformance(
              topicId: 'inference',
              attempts: 5,
              correct: 2,
            ),
          ],
          listeningSkills: const [
            GrammarTopicPerformance(topicId: 'mainIdea', attempts: 8, correct: 6),
          ],
        ),
      ),
    );

    expect(find.text('Okuma becerileri performansı'), findsOneWidget);
    expect(find.text('Detayları anlama'), findsOneWidget);
    expect(find.text('Çıkarım yapma'), findsOneWidget);
    expect(find.text('80%'), findsWidgets);
    expect(find.text('40%'), findsWidgets);
    expect(find.text('8/10 toplam doğru yanıt'), findsOneWidget);
    expect(find.text('Ana fikri anlama'), findsOneWidget);
    expect(find.text('6/8 toplam doğru yanıt'), findsOneWidget);
    expect(find.text('Kişisel çalışma önerileri'), findsOneWidget);
    expect(find.textContaining('Okumada çıkarım yapma'), findsOneWidget);
  });

  testWidgets('shows lifetime reading skill performance', (tester) async {
    final summary = WeeklyLearningSummary.fromProgress(
      const LearnerProgress(),
      endDate: DateTime(2026, 12, 31),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: LearningStatisticsScreen(
          summary: summary,
          level: 'B1',
          readingSkills: const [
            GrammarTopicPerformance(topicId: 'detail', attempts: 10, correct: 8),
            GrammarTopicPerformance(topicId: 'inference', attempts: 5, correct: 2),
          ],
        ),
      ),
    );

    expect(find.text('Okuma becerileri performansı'), findsOneWidget);
    expect(find.text('Detayları anlama'), findsOneWidget);
    expect(find.text('Çıkarım yapma'), findsOneWidget);
    expect(find.text('80%'), findsWidgets);
    expect(find.text('40%'), findsNWidgets(2));
    expect(find.text('8/10 toplam doğru yanıt'), findsOneWidget);
  });

  testWidgets('shows a balanced recent profile across all six modules', (tester) async {
    final summary = WeeklyLearningSummary.fromProgress(
      const LearnerProgress(),
      endDate: DateTime(2027, 1, 14),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: LearningStatisticsScreen(
          summary: summary,
          level: 'A2',
          now: DateTime(2027, 1, 14),
          dailyLearningStats: const {
            '2027-01-14': DailyLearningStats(
              vocabularyWordsReviewed: 12,
              vocabularyKnown: 9,
              grammarQuestionsAnswered: 8,
              grammarCorrectAnswers: 6,
              readingQuestionsAnswered: 5,
              readingCorrectAnswers: 4,
              listeningQuestionsAnswered: 6,
              listeningCorrectAnswers: 3,
              speakingPromptsCompleted: 4,
              speakingPracticesCompleted: 1,
              writingTasksCompleted: 2,
              writingWordsWritten: 120,
            ),
          },
        ),
      ),
    );

    expect(find.text('Öğrenme profilin • Son 7 gün'), findsOneWidget);
    expect(find.text('Çalışma planın'), findsOneWidget);
    expect(find.textContaining('görev tamamlandı'), findsOneWidget);
    expect(find.textContaining('Çalışma süresi:'), findsOneWidget);
    expect(find.text('Tamamlanan: 1/7 gün'), findsOneWidget);
    expect(find.textContaining('Reading'), findsWidgets);
    await tester.ensureVisible(find.text('12 kelime tekrarlandı • 9 bilinen olarak işaretlendi'));
    expect(find.text('12 kelime tekrarlandı • 9 bilinen olarak işaretlendi'), findsOneWidget);
    expect(find.text('6/8 doğru • 75%'), findsOneWidget);
    expect(find.text('4/5 doğru • 80%'), findsOneWidget);
    expect(find.text('3/6 doğru • 50%'), findsOneWidget);
    expect(find.text('1 çalışma • 4 konuşma istemi tamamlandı'), findsOneWidget);
    expect(find.text('2 görev • 120 kelime yazıldı'), findsOneWidget);
  });

  testWidgets('compares this week with the previous seven-day period', (tester) async {
    final repository = InMemoryProgressRepository();
    await repository.recordStudyDuration(
      sessionId: 'previous-week-study',
      duration: const Duration(minutes: 30),
      completedAt: DateTime(2027, 1, 5, 12),
    );
    await repository.recordStudyDuration(
      sessionId: 'current-week-study',
      duration: const Duration(minutes: 45),
      completedAt: DateTime(2027, 1, 12, 12),
    );
    final progress = await repository.load();
    final current = WeeklyLearningSummary.fromProgress(
      progress,
      endDate: DateTime(2027, 1, 12),
    );
    final previous = WeeklyLearningSummary.fromProgress(
      progress,
      endDate: DateTime(2027, 1, 5),
    );

    await tester.pumpWidget(MaterialApp(
      home: LearningStatisticsScreen(
        summary: current,
        previousWeekSummary: previous,
        level: 'A2',
        now: DateTime(2027, 1, 12),
      ),
    ));

    expect(find.text('Geçen haftayla karşılaştırma'), findsOneWidget);
    expect(find.text('+15 dk'), findsOneWidget);
    expect(find.text('Değişmedi'), findsOneWidget);
    expect(find.text('+11 puan'), findsOneWidget);
    expect(find.textContaining('Hedefin bu hafta %32'), findsOneWidget);
  });

  testWidgets('shows activity totals for all six modules over 28 days', (tester) async {
    final repository = InMemoryProgressRepository();
    await repository.recordLearningResult(
      sessionId: 'module-vocabulary',
      activity: LearningActivityType.vocabularyLesson,
      itemsCompleted: 12,
      correctAnswers: 9,
      completedAt: DateTime(2027, 1, 12),
    );
    await repository.recordLearningResult(
      sessionId: 'module-grammar',
      activity: LearningActivityType.grammarLesson,
      itemsCompleted: 7,
      correctAnswers: 5,
      completedAt: DateTime(2027, 1, 12),
    );
    final progress = await repository.load();
    final summary = WeeklyLearningSummary.fromProgress(
      progress,
      endDate: DateTime(2027, 1, 14),
    );

    await tester.pumpWidget(MaterialApp(
      home: LearningStatisticsScreen(
        summary: summary,
        level: 'A2',
        now: DateTime(2027, 1, 14),
        dailyLearningStats: progress.dailyLearningStats,
      ),
    ));

    expect(find.text('Modül etkinliği • Son 28 gün'), findsOneWidget);
    expect(find.text('1/28 gün etkinlik kaydedildi'), findsOneWidget);
    expect(find.text('Kelime'), findsOneWidget);
    expect(find.text('Dil bilgisi'), findsWidgets);
    expect(find.text('Okuma'), findsWidgets);
    expect(find.text('Dinleme'), findsNWidgets(2));
    expect(find.text('Konuşma'), findsOneWidget);
    expect(find.text('Yazma'), findsOneWidget);
    expect(find.text('12'), findsNWidgets(2));
    expect(find.text('7'), findsNWidgets(2));
  });

  testWidgets('shows total study time across the 28-day activity window', (tester) async {
    final summary = WeeklyLearningSummary.fromProgress(
      const LearnerProgress(),
      endDate: DateTime(2027, 1, 14),
    );

    await tester.pumpWidget(MaterialApp(
      home: LearningStatisticsScreen(
        summary: summary,
        level: 'A2',
        now: DateTime(2027, 1, 14, 18),
        dailyStudySeconds: const {
          '2027-01-13': 900,
          '2027-01-12': 1200,
          '2026-12-17': 600,
          '2027-01-15': 300,
        },
      ),
    ));

    expect(find.text('Toplam çalışma süresi: 35 dk'), findsOneWidget);
  });

  testWidgets('counts study-time-only days in 28-day activity without double counting', (tester) async {
    final summary = WeeklyLearningSummary.fromProgress(
      const LearnerProgress(),
      endDate: DateTime(2027, 1, 14),
    );

    await tester.pumpWidget(MaterialApp(
      home: LearningStatisticsScreen(
        summary: summary,
        level: 'A2',
        now: DateTime(2027, 1, 14),
        dailyStudySeconds: const {
          '2027-01-13': 900,
          '2027-01-12': 1200,
        },
        dailyLearningStats: const {
          '2027-01-13': DailyLearningStats(
            grammarQuestionsAnswered: 5,
          ),
        },
      ),
    ));

    expect(find.text('2/28 gün etkinlik kaydedildi'), findsOneWidget);
  });

  testWidgets('shows four-week accuracy trends without inventing missing data', (tester) async {
    final summary = WeeklyLearningSummary.fromProgress(
      const LearnerProgress(),
      endDate: DateTime(2027, 1, 28),
    );

    await tester.pumpWidget(MaterialApp(
      home: LearningStatisticsScreen(
        summary: summary,
        level: 'B1',
        now: DateTime(2027, 1, 28),
        dailyLearningStats: const {
          '2027-01-28': DailyLearningStats(
            grammarQuestionsAnswered: 10,
            grammarCorrectAnswers: 8,
            readingQuestionsAnswered: 5,
            readingCorrectAnswers: 3,
          ),
          '2027-01-21': DailyLearningStats(
            grammarQuestionsAnswered: 4,
            grammarCorrectAnswers: 2,
            listeningQuestionsAnswered: 8,
            listeningCorrectAnswers: 6,
          ),
          // Sunday belongs to the previous calendar week even though it is
          // only four days before the Thursday report date.
          '2027-01-24': DailyLearningStats(
            grammarQuestionsAnswered: 4,
            grammarCorrectAnswers: 3,
          ),
          // A later day in the same week must not leak into this report.
          '2027-01-29': DailyLearningStats(
            grammarQuestionsAnswered: 10,
            grammarCorrectAnswers: 10,
          ),
        },
      ),
    ));

    final accuracyHeading = find.text('Doğruluk eğilimi • Son 4 hafta');
    await tester.ensureVisible(accuracyHeading);
    expect(accuracyHeading, findsOneWidget);
    final grammarTrend = find.text('Bu hafta: 80%');
    await tester.ensureVisible(grammarTrend);
    expect(grammarTrend, findsOneWidget);
    final readingTrend = find.text('Geçen hafta: 63%');
    await tester.ensureVisible(readingTrend);
    expect(readingTrend, findsOneWidget);
    final listeningTrend = find.text('Bu hafta: 60%');
    await tester.ensureVisible(listeningTrend);
    expect(listeningTrend, findsOneWidget);
    expect(find.text('2 hafta önce: Veri yok'), findsNWidgets(3));
  });

  testWidgets('shows streak and four-week learning history', (tester) async {
    final summary = WeeklyLearningSummary.fromProgress(
      const LearnerProgress(
        currentStreak: 4,
        longestStreak: 9,
        dailyStudySeconds: {
          '2027-01-01': 1200,
          '2027-01-11': 600,
          '2027-01-12': 2400,
          '2027-01-13': 600,
          '2027-01-14': 600,
        },
      ),
      endDate: DateTime(2027, 1, 14),
    );

    await tester.pumpWidget(MaterialApp(
      home: LearningStatisticsScreen(
        summary: summary,
        level: 'A2',
        now: DateTime(2027, 1, 14),
      ),
    ));

    final streakHeading = find.text('Çalışma serisi ve geçmiş');
    await tester.ensureVisible(streakHeading);
    expect(streakHeading, findsOneWidget);
    final currentStreak = find.text('4 gün');
    await tester.ensureVisible(currentStreak);
    expect(currentStreak, findsOneWidget);
    expect(find.text('9 gün'), findsOneWidget);
    expect(find.text('Son 4 hafta • çalışma süresi'), findsOneWidget);
  });

  testWidgets('uses the supplied weekly goal in the plan and progress summary', (tester) async {
    final summary = WeeklyLearningSummary.fromProgress(
      const LearnerProgress(),
      endDate: DateTime(2027, 1, 14),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: LearningStatisticsScreen(
          summary: summary,
          level: 'A2',
          now: DateTime(2027, 1, 14),
          weeklyGoalMinutes: 210,
        ),
      ),
    );

    expect(find.textContaining('/ 210 dk haftalık hedef'), findsOneWidget);
    expect(find.text('30 dk'), findsWidgets);
  });

  testWidgets('shows an honest empty state when no data exists', (tester) async {
    final summary = WeeklyLearningSummary.fromProgress(
      const LearnerProgress(),
      endDate: DateTime(2026, 12, 31),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: LearningStatisticsScreen(summary: summary, level: 'A1'),
      ),
    );

    expect(find.text('Veri yok'), findsNWidgets(3));
    expect(find.textContaining('Henüz bu haftaya ait çalışma kaydın yok'), findsOneWidget);
  });
  testWidgets('shows reading speaking and listening in weekly report',
      (tester) async {
    final repository = InMemoryProgressRepository();
    await repository.recordLearningResult(
      sessionId: 'report-reading',
      activity: LearningActivityType.readingLesson,
      itemsCompleted: 5,
      correctAnswers: 4,
      completedAt: DateTime(2026, 12, 31, 18),
    );
    await repository.recordLearningResult(
      sessionId: 'report-speaking',
      activity: LearningActivityType.speakingPractice,
      itemsCompleted: 4,
      correctAnswers: 0,
      completedAt: DateTime(2026, 12, 31, 18),
    );
    await repository.recordLearningResult(
      sessionId: 'report-listening',
      activity: LearningActivityType.listeningLesson,
      itemsCompleted: 6,
      correctAnswers: 5,
      completedAt: DateTime(2026, 12, 31, 18),
    );
    final summary = WeeklyLearningSummary.fromProgress(
      await repository.load(),
      endDate: DateTime(2026, 12, 31),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: LearningStatisticsScreen(summary: summary, level: 'A1'),
      ),
    );

    expect(find.text('Okuma dersleri'), findsOneWidget);
    expect(find.text('Konuşma çalışmaları'), findsOneWidget);
    expect(find.text('Dinleme dersleri'), findsOneWidget);
    expect(find.text('Dinleme doğruluğu'), findsOneWidget);
    expect(find.text('83%'), findsOneWidget);
    expect(summary.readingLessonsCompleted, 1);
    expect(summary.speakingPracticesCompleted, 1);
    expect(summary.listeningLessonsCompleted, 1);
    expect(summary.activeDays, 1);
  });

  testWidgets('shows writing totals in the weekly report', (tester) async {
    final repository = InMemoryProgressRepository();
    await repository.recordLearningResult(
      sessionId: 'report-writing',
      activity: LearningActivityType.writingPractice,
      itemsCompleted: 92,
      correctAnswers: 3,
      completedAt: DateTime(2026, 12, 31, 18),
    );
    final summary = WeeklyLearningSummary.fromProgress(
      await repository.load(),
      endDate: DateTime(2026, 12, 31),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: LearningStatisticsScreen(summary: summary, level: 'A2'),
      ),
    );

    expect(find.text('Yazma görevleri'), findsOneWidget);
    expect(find.text('Yazılan kelime'), findsOneWidget);
    expect(find.text('Tamamlanan yazma öz değerlendirmesi'), findsOneWidget);
    expect(summary.writingTasksCompleted, 1);
    expect(summary.writingWordsWritten, 92);
  });

}
