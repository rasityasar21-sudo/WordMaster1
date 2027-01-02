import 'package:flutter/material.dart';

import '../../../learning_engine.dart';
import '../../../learning_recommendation_engine.dart';
import '../../../progress_repository.dart';

class LearningStatisticsScreen extends StatelessWidget {
  const LearningStatisticsScreen({
    super.key,
    required this.summary,
    required this.level,
    this.grammarTopics = const [],
    this.readingSkills = const [],
    this.listeningSkills = const [],
    this.dailyLearningStats = const {},
    this.dailyStudySeconds = const {},
    this.grammarMasteries = const [],
    this.grammarLastPracticedAt = const {},
    this.now,
    this.weeklyGoalMinutes = 140,
    this.previousWeekSummary,
    this.onOpenGrammarTopic,
  });

  final WeeklyLearningSummary summary;
  final String level;
  final List<GrammarTopicPerformance> grammarTopics;
  final List<GrammarTopicPerformance> readingSkills;
  final List<GrammarTopicPerformance> listeningSkills;
  final Map<String, DailyLearningStats> dailyLearningStats;
  final Map<String, int> dailyStudySeconds;
  final List<GrammarTopicMastery> grammarMasteries;
  final Map<String, DateTime> grammarLastPracticedAt;
  final DateTime? now;
  final int weeklyGoalMinutes;
  final WeeklyLearningSummary? previousWeekSummary;
  final ValueChanged<String>? onOpenGrammarTopic;

  String _dateLabel(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}';

  Widget _streakMetric(String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 3),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        ],
      );

  int _activeDaysInLast28Days() {
    final end = now ?? summary.days.last.date;
    final endDay = DateTime(end.year, end.month, end.day);
    final start = endDay.subtract(const Duration(days: 27));
    final activeDates = <String>{};
    for (final entry in dailyStudySeconds.entries) {
      if (entry.value <= 0) continue;
      final date = DateTime.tryParse(entry.key);
      if (date == null) continue;
      final dayDate = DateTime(date.year, date.month, date.day);
      if (!dayDate.isBefore(start) && !dayDate.isAfter(endDay)) {
        activeDates.add('${dayDate.year}-${dayDate.month}-${dayDate.day}');
      }
    }
    for (final entry in dailyLearningStats.entries) {
      final date = DateTime.tryParse(entry.key);
      if (date == null) continue;
      final dayDate = DateTime(date.year, date.month, date.day);
      if (dayDate.isBefore(start) || dayDate.isAfter(endDay)) continue;
      final day = entry.value;
      final hasLearningActivity = day.vocabularyWordsReviewed > 0 ||
          day.grammarQuestionsAnswered > 0 ||
          day.readingQuestionsAnswered > 0 ||
          day.readingLessonsCompleted > 0 ||
          day.listeningQuestionsAnswered > 0 ||
          day.listeningLessonsCompleted > 0 ||
          day.speakingPracticesCompleted > 0 ||
          day.writingTasksCompleted > 0;
      if (hasLearningActivity) {
        activeDates.add('${dayDate.year}-${dayDate.month}-${dayDate.day}');
      }
    }
    return activeDates.length;
  }

  int _studySecondsInLast28Days() {
    final end = now ?? summary.days.last.date;
    final endDay = DateTime(end.year, end.month, end.day);
    final start = endDay.subtract(const Duration(days: 27));
    return dailyStudySeconds.entries.fold<int>(0, (total, entry) {
      if (entry.value <= 0) return total;
      final date = DateTime.tryParse(entry.key);
      if (date == null) return total;
      final dayDate = DateTime(date.year, date.month, date.day);
      if (dayDate.isBefore(start) || dayDate.isAfter(endDay)) return total;
      return total + entry.value;
    });
  }

  Map<String, int> _moduleActivityTotals() {
    final end = now ?? summary.days.last.date;
    final endDay = DateTime(end.year, end.month, end.day);
    final start = endDay.subtract(const Duration(days: 27));
    final totals = <String, int>{
      'Kelime': 0,
      'Dil bilgisi': 0,
      'Okuma': 0,
      'Dinleme': 0,
      'Konuşma': 0,
      'Yazma': 0,
    };
    for (final entry in dailyLearningStats.entries) {
      final date = DateTime.tryParse(entry.key);
      if (date == null) continue;
      final dayDate = DateTime(date.year, date.month, date.day);
      if (dayDate.isBefore(start) || dayDate.isAfter(endDay)) continue;
      final day = entry.value;
      totals['Kelime'] = totals['Kelime']! + day.vocabularyWordsReviewed;
      totals['Dil bilgisi'] = totals['Dil bilgisi']! + day.grammarQuestionsAnswered;
      totals['Okuma'] = totals['Okuma']! + day.readingQuestionsAnswered + day.readingLessonsCompleted;
      totals['Dinleme'] = totals['Dinleme']! + day.listeningQuestionsAnswered + day.listeningLessonsCompleted;
      totals['Konuşma'] = totals['Konuşma']! + day.speakingPracticesCompleted;
      totals['Yazma'] = totals['Yazma']! + day.writingTasksCompleted;
    }
    return totals;
  }

  Map<String, List<double?>> _weeklyAccuracyTrends() {
    final end = now ?? summary.days.last.date;
    final endDay = DateTime(end.year, end.month, end.day);
    // The labels below describe calendar weeks (Monday through Sunday), not
    // rolling seven-day windows ending on the report date.
    // UTC calendar dates keep week arithmetic independent of DST shifts.
    DateTime weekStartOf(DateTime date) => DateTime.utc(
        date.year, date.month, date.day - (date.weekday - DateTime.monday));
    final currentWeekStart = weekStartOf(endDay);
    final totals = <String, List<int>>{
      'Dil bilgisi': List<int>.filled(8, 0),
      'Okuma': List<int>.filled(8, 0),
      'Dinleme': List<int>.filled(8, 0),
    };
    for (final entry in dailyLearningStats.entries) {
      final date = DateTime.tryParse(entry.key);
      if (date == null) continue;
      final dateDay = DateTime(date.year, date.month, date.day);
      // Exclude records after the report's end date, including later
      // days in the same calendar week.
      if (dateDay.isAfter(endDay)) continue;
      final bucket =
          currentWeekStart.difference(weekStartOf(dateDay)).inDays ~/ 7;
      if (bucket >= 4) continue;
      final day = entry.value;
      totals['Dil bilgisi']![bucket * 2] += day.grammarCorrectAnswers;
      totals['Dil bilgisi']![bucket * 2 + 1] += day.grammarQuestionsAnswered;
      totals['Okuma']![bucket * 2] += day.readingCorrectAnswers;
      totals['Okuma']![bucket * 2 + 1] += day.readingQuestionsAnswered;
      totals['Dinleme']![bucket * 2] += day.listeningCorrectAnswers;
      totals['Dinleme']![bucket * 2 + 1] += day.listeningQuestionsAnswered;
    }
    return totals.map((module, values) => MapEntry(
      module,
      List<double?>.generate(4, (index) {
        final correct = values[index * 2];
        final attempts = values[index * 2 + 1];
        return attempts == 0 ? null : correct / attempts;
      }),
    ));
  }

  int _goalProgressPercent(WeeklyLearningSummary value) {
    if (weeklyGoalMinutes <= 0) return 0;
    return (value.totalStudySeconds / (weeklyGoalMinutes * 60) * 100).round();
  }

  Widget _comparisonRow(
    String label,
    int difference,
    {required String unit, required String Function(int) formatDelta}
  ) {
    final delta = difference == 0 ? 'Değişmedi' : formatDelta(
      unit == 'dk' ? (difference / 60).round() : difference,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label),
        Text(delta, style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    );
  }

  String _durationLabel(int seconds) {
    if (seconds < 60) return '${seconds} sn';
    final minutes = seconds ~/ 60;
    final hours = minutes ~/ 60;
    return hours == 0 ? '${minutes} dk' : '${hours} sa ${minutes % 60} dk';
  }

  @override
  Widget build(BuildContext context) {
    final maxSeconds = summary.days.fold<int>(
      1,
      (maximum, day) =>
          day.studySeconds > maximum ? day.studySeconds : maximum,
    );
    final theme = Theme.of(context);
    final rankedListeningSkills = listeningSkills
        .where((skill) => skill.topicId.trim().isNotEmpty && skill.attempts > 0 && skill.correct >= 0 && skill.correct <= skill.attempts)
        .toList()
      ..sort((a, b) => a.accuracy!.compareTo(b.accuracy!));
    final weeklyPlan = LearningSkillRecommendationPlanner.rescheduleMissedDays(
      plan: LearningSkillRecommendationPlanner.buildWeeklyPlan(
        dailyLearningStats: dailyLearningStats,
        now: now,
        weeklyGoalMinutes: weeklyGoalMinutes,
      ),
      now: now,
    );
    final planProgress = LearningSkillRecommendationPlanner.summarizeWeeklyPlan(
      plan: weeklyPlan,
      actualStudySeconds: summary.totalStudySeconds,
    );
    final moduleOverview = LearningSkillRecommendationPlanner.buildModuleOverview(
      dailyLearningStats: dailyLearningStats,
      now: now,
    );
    final skillRecommendations = LearningSkillRecommendationPlanner.build(
      readingSkills: readingSkills,
      listeningSkills: listeningSkills,
      dailyLearningStats: dailyLearningStats,
      now: now,
    );
    final rankedReadingSkills = readingSkills
        .where((skill) =>
            skill.topicId.trim().isNotEmpty &&
            skill.attempts > 0 &&
            skill.correct >= 0 &&
            skill.correct <= skill.attempts)
        .toList()
      ..sort((a, b) => a.accuracy!.compareTo(b.accuracy!));
    final masteryByTopic = {
      for (final mastery in grammarMasteries) mastery.topicId: mastery,
    };
    final grammarSchedule = GrammarTopicSchedulePlanner.build(
      topics: grammarTopics,
      lastPracticedAt: grammarLastPracticedAt,
      masteryByTopic: masteryByTopic,
      now: now ?? DateTime.now(),
      minimumAttempts: 3,
      limit: 8,
    );
    final dueGrammarTopics = grammarSchedule.where((item) => item.isDue).toList();
    final masteryRoute = GrammarMasteryRoutePlanner.build(
      topics: grammarTopics,
      masteries: grammarMasteries,
      limit: 8,
    );
    final rankedGrammarTopics = grammarTopics
        .where((topic) =>
            topic.topicId.trim().isNotEmpty &&
            topic.attempts > 0 &&
            topic.correct >= 0 &&
            topic.correct <= topic.attempts)
        .toList()
      ..sort((a, b) {
        final accuracyA = masteryByTopic[a.topicId]?.effectiveAccuracy ?? a.accuracy!;
        final accuracyB = masteryByTopic[b.topicId]?.effectiveAccuracy ?? b.accuracy!;
        final accuracyOrder = accuracyA.compareTo(accuracyB);
        if (accuracyOrder != 0) return accuracyOrder;
        final attemptOrder = b.attempts.compareTo(a.attempts);
        if (attemptOrder != 0) return attemptOrder;
        return a.topicId.compareTo(b.topicId);
      });
    return Scaffold(
      appBar: AppBar(title: const Text('Öğrenme raporun')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          Text(
            '$level seviyesi • Son 7 gün',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Haftalık özet', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 14),
                  _MetricRow(
                    label: 'Toplam çalışma',
                    value: _durationLabel(summary.totalStudySeconds),
                    icon: Icons.timer_outlined,
                  ),
                  _MetricRow(
                    label: 'Aktif gün',
                    value: '${summary.activeDays}/7',
                    icon: Icons.calendar_today_outlined,
                  ),
                  _MetricRow(
                    label: 'Tekrar edilen kelime',
                    value: '${summary.vocabularyWordsReviewed}',
                    icon: Icons.menu_book_outlined,
                  ),
                  _MetricRow(
                    label: 'Doğru kelime yanıtı',
                    value: '${summary.vocabularyKnown}',
                    icon: Icons.check_circle_outline,
                  ),
                  _MetricRow(
                    label: 'Kelime hatırlama',
                    value: summary.vocabularyWordsReviewed == 0
                        ? 'Veri yok'
                        : '${(summary.vocabularyRecallRate * 100).round()}%',
                    icon: Icons.psychology_outlined,
                  ),
                  _MetricRow(
                    label: 'Gramer doğruluğu',
                    value: summary.grammarQuestionsAnswered == 0
                        ? 'Veri yok'
                        : '${(summary.grammarAccuracy * 100).round()}%',
                    icon: Icons.fact_check_outlined,
                  ),
                  _MetricRow(
                    label: 'Okuma dersleri',
                    value: '${summary.readingLessonsCompleted}',
                    icon: Icons.chrome_reader_mode_outlined,
                  ),
                  _MetricRow(
                    label: 'Konuşma çalışmaları',
                    value: '${summary.speakingPracticesCompleted}',
                    icon: Icons.record_voice_over_outlined,
                  ),
                  _MetricRow(
                    label: 'Dinleme dersleri',
                    value: '${summary.listeningLessonsCompleted}',
                    icon: Icons.headphones_outlined,
                  ),
                  _MetricRow(
                    label: 'Dinleme doğruluğu',
                    value: summary.listeningQuestionsAnswered == 0
                        ? 'Veri yok'
                        : '${(summary.listeningAccuracy * 100).round()}%',
                    icon: Icons.hearing_outlined,
                  ),
                  _MetricRow(
                    label: 'Yazma görevleri',
                    value: '${summary.writingTasksCompleted}',
                    icon: Icons.edit_note_outlined,
                  ),
                  _MetricRow(
                    label: 'Yazılan kelime',
                    value: '${summary.writingWordsWritten}',
                    icon: Icons.notes_outlined,
                  ),
                  _MetricRow(
                    label: 'Tamamlanan yazma öz değerlendirmesi',
                    value: '${summary.writingSelfReviewItemsCompleted}',
                    icon: Icons.fact_check_outlined,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Öğrenme profilin • Son 7 gün',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            child: Column(
              children: [
                for (var index = 0; index < moduleOverview.length; index++) ...[
                  if (index > 0) const Divider(height: 1),
                  ListTile(
                    dense: true,
                    title: Text(
                      moduleOverview[index].label,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(moduleOverview[index].description),
                    trailing: moduleOverview[index].hasActivity
                        ? const Icon(Icons.check_circle_outline, size: 18)
                        : const Icon(Icons.remove_circle_outline, size: 18),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Çalışma serisi ve geçmiş',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: _streakMetric('Mevcut seri', '${summary.currentStreakDays} gün')),
                      Expanded(child: _streakMetric('En uzun seri', '${summary.longestStreakDays} gün')),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text('Son 4 hafta • çalışma süresi'),
                  const SizedBox(height: 10),
                  ...summary.weeklyStudyMinutes.asMap().entries.map((entry) {
                    final maximum = summary.weeklyStudyMinutes.fold<int>(
                      1, (value, item) => item > value ? item : value,
                    );
                    final labels = ['3 hafta önce', '2 hafta önce', 'Geçen hafta', 'Bu hafta'];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          SizedBox(width: 92, child: Text(labels[entry.key], style: theme.textTheme.bodySmall)),
                          Expanded(
                            child: LinearProgressIndicator(
                              value: (entry.value / maximum).clamp(0, 1).toDouble(),
                              minHeight: 8,
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(width: 48, child: Text('${entry.value} dk', textAlign: TextAlign.end, style: theme.textTheme.bodySmall)),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Modül etkinliği • Son 28 gün',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            '${_activeDaysInLast28Days()}/28 gün etkinlik kaydedildi',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            'Toplam çalışma süresi: ${_durationLabel(_studySecondsInLast28Days())}',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            'Gösterilen sayılar her modülün kendi etkinlik adedidir; '
            'modüller arasında başarı karşılaştırması değildir. '
            'Kelime = tekrar edilen kelime; gramer = yanıtlanan soru; '
            'okuma/dinleme = tamamlanan ders ve yanıtlanan soru; '
            'konuşma = pratik; yazma = tamamlanan görev.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: _moduleActivityTotals().entries.map((entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(entry.key, style: theme.textTheme.bodyMedium),
                      ),
                      Text(
                        '${entry.value}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                )).toList(),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Doğruluk eğilimi • Son 4 hafta',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Yalnızca cevaplanan soruların doğruluğu gösterilir.'),
                  const SizedBox(height: 10),
                  ..._weeklyAccuracyTrends().entries.map((entry) {
                    final labels = ['Bu hafta', 'Geçen hafta', '2 hafta önce', '3 hafta önce'];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(entry.key, style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: List<Widget>.generate(4, (index) {
                              final accuracy = entry.value[index];
                              return Chip(
                                label: Text(
                                  '${labels[index]}: ${accuracy == null ? 'Veri yok' : '${(accuracy * 100).round()}%'}',
                                ),
                                visualDensity: VisualDensity.compact,
                              );
                            }),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          if (previousWeekSummary != null) ...[
            const SizedBox(height: 18),
            Text(
              'Geçen haftayla karşılaştırma',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: previousWeekSummary!.activeDays == 0
                    ? const Text('Önceki haftada kayıt bulunmuyor. Karşılaştırma için biraz daha çalışma geçmişi biriktir.')
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _comparisonRow(
                            'Çalışma süresi',
                            summary.totalStudySeconds - previousWeekSummary!.totalStudySeconds,
                            unit: 'dk',
                            formatDelta: (value) => '${value > 0 ? '+' : ''}$value dk',
                          ),
                          const SizedBox(height: 8),
                          _comparisonRow(
                            'Aktif gün',
                            summary.activeDays - previousWeekSummary!.activeDays,
                            unit: 'gün',
                            formatDelta: (value) => '${value > 0 ? '+' : ''}$value gün',
                          ),
                          const SizedBox(height: 8),
                          _comparisonRow(
                            'Haftalık hedef oranı',
                            _goalProgressPercent(summary) -
                                _goalProgressPercent(previousWeekSummary!),
                            unit: 'puan',
                            formatDelta: (value) =>
                                '${value > 0 ? '+' : ''}$value puan',
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Hedefin bu hafta %${_goalProgressPercent(summary)}’i • Önceki hafta %${_goalProgressPercent(previousWeekSummary!)}',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Süre: ${_durationLabel(summary.totalStudySeconds)} • Önceki: ${_durationLabel(previousWeekSummary!.totalStudySeconds)}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          Text(
            'Çalışma planın',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Tamamlanan: ${weeklyPlan.where((day) => day.completed).length}/7 gün',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${planProgress.completedDays}/${planProgress.plannedDays} görev tamamlandı',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(value: planProgress.completionRate),
                  const SizedBox(height: 12),
                  Text(
                    'Çalışma süresi: ${_durationLabel(summary.totalStudySeconds)} / ${planProgress.targetMinutes} dk haftalık hedef',
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(value: planProgress.timeProgress),
                  const SizedBox(height: 4),
                  Text(
                    planProgress.remainingMinutes == 0
                        ? 'Haftalık süre hedefi tamamlandı.'
                        : 'Hedefe kalan: ${planProgress.remainingMinutes} dk',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            child: Column(
              children: [
                for (var index = 0; index < weeklyPlan.length; index++) ...[
                  if (index > 0) const Divider(height: 1),
                  ListTile(
                    dense: true,
                    leading: CircleAvatar(
                      radius: 16,
                      child: Text('${index + 1}', style: const TextStyle(fontSize: 12)),
                    ),
                    title: Text(
                      '${weeklyPlan[index].date.day.toString().padLeft(2, '0')}.${weeklyPlan[index].date.month.toString().padLeft(2, '0')} • ${weeklyPlan[index].moduleLabel}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('${weeklyPlan[index].focus}\n${weeklyPlan[index].reason}'),
                    isThreeLine: true,
                    trailing: weeklyPlan[index].completed
                        ? const Icon(Icons.check_circle, color: Colors.green)
                        : Text('${weeklyPlan[index].durationMinutes} dk'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Kişisel çalışma önerileri',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          if (skillRecommendations.isEmpty)
            const Card(
              elevation: 0,
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Kişisel öneriler için her beceride en az 3 cevaplık veri gerekir. Okuma ve dinleme çalışmaların arttıkça sana uygun tekrar alanları burada belirecek.',
                ),
              ),
            )
          else
            ...skillRecommendations.map((recommendation) => Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                recommendation.skillLabel,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                            Text(
                              '${(recommendation.accuracy * 100).round()}%',
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(recommendation.guidance),
                        if (recommendation.trendLabel != null) ...[
                          const SizedBox(height: 4),
                          Text(recommendation.trendLabel!, style: theme.textTheme.bodySmall),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          '${recommendation.moduleLabel} • ${recommendation.attempts} cevap',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                )),
          const SizedBox(height: 18),
          Text(
            'Okuma becerileri performansı',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          if (rankedReadingSkills.isEmpty)
            const Card(
              elevation: 0,
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Henüz okuma becerisi verisi yok. Okuma derslerini tamamladıkça ana fikir, detay, çıkarım ve diğer becerilerdeki gelişimini burada görebilirsin.',
                ),
              ),
            )
          else
            ...rankedReadingSkills.map((skill) {
              const labels = {
                'detail': 'Detayları anlama',
                'mainIdea': 'Ana fikri bulma',
                'inference': 'Çıkarım yapma',
                'vocabularyInContext': 'Bağlamdan kelime anlama',
                'authorPurposeAndTone': 'Yazarın amacı ve tutumu',
              };
              final accuracy = skill.accuracy!;
              return Card(
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              labels[skill.topicId] ?? skill.topicId,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          Text(
                            '${(accuracy * 100).round()}%',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: accuracy,
                          minHeight: 7,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${skill.correct}/${skill.attempts} toplam doğru yanıt',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              );
            }),
          const SizedBox(height: 18),
          Text('Dinleme becerileri performansı', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (rankedListeningSkills.isEmpty)
            const Card(elevation: 0, child: Padding(padding: EdgeInsets.all(14), child: Text('Henüz beceri bazında dinleme kaydı yok. Beceri etiketli soruları tamamladığında sonuçların burada görünecek.')))
          else
            ...rankedListeningSkills.map((skill) {
              const labels = {'detail':'Detayları anlama','mainIdea':'Ana fikri anlama','inference':'Çıkarım yapma','vocabularyInContext':'Bağlamdan kelime anlama','speakerIntentAndTone':'Konuşmacının amacı ve tutumu'};
              final accuracy = skill.accuracy!;
              return Card(elevation: 0, margin: const EdgeInsets.only(bottom: 8), child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Expanded(child: Text(labels[skill.topicId] ?? skill.topicId, style: const TextStyle(fontWeight: FontWeight.w700))), Text('${(accuracy * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w800))]),
                const SizedBox(height: 8), LinearProgressIndicator(value: accuracy, minHeight: 7), const SizedBox(height: 6), Text('${skill.correct}/${skill.attempts} toplam doğru yanıt', style: theme.textTheme.bodySmall),
              ])));
            }),
          const SizedBox(height: 18),
          Text(
            'Konu bazında gramer performansı',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          if (rankedGrammarTopics.isEmpty)
            const Card(
              elevation: 0,
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Henüz konu bazında gramer kaydı yok. Bir gramer dersini tamamladığında burada sonuçlarını görebilirsin.',
                ),
              ),
            )
          else
            ...rankedGrammarTopics.take(8).map((topic) {
              final mastery = masteryByTopic[topic.topicId];
              final accuracy = mastery?.effectiveAccuracy ?? topic.accuracy!;
              final title = topic.topicId
                  .replaceAll(RegExp(r'[-_]'), ' ');
              return Card(
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          Text(
                            '${(accuracy * 100).round()}%',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: accuracy,
                          minHeight: 7,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${topic.correct}/${topic.attempts} toplam doğru yanıt',
                        style: theme.textTheme.bodySmall,
                      ),
                      if (mastery != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            'Ustalık aşaması: ${mastery.stage.label}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      if (mastery != null && mastery.recentAccuracy != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Son 14 gün: ${mastery.recentCorrect}/${mastery.recentAttempts} doğru • ${(mastery.recentAccuracy! * 100).round()}%',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),
          const SizedBox(height: 18),
          Text(
            'Kişisel gramer öğrenme rotan',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: masteryRoute.isEmpty
                  ? const Text(
                      'Konu bazında sonuçların kaydedildikçe öğrenme rotan burada oluşacak.',
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Önce gelişmekte olan konular, ardından bilgiyi koruma tekrarları.',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        ...masteryRoute.map((item) {
                          final topicTitle = item.topicId
                              .replaceAll(RegExp(r'[-_]'), ' ');
                          return Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        topicTitle,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      item.stage.label,
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: theme.colorScheme.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  item.action,
                                  style: theme.textTheme.bodySmall,
                                ),
                                if (onOpenGrammarTopic != null &&
                                    item.stage != GrammarMasteryStage.mastered)
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton.icon(
                                      onPressed: () =>
                                          onOpenGrammarTopic!(item.topicId),
                                      icon: const Icon(
                                        Icons.play_arrow_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Konuyu çalış'),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Akıllı gramer tekrar planı',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        dueGrammarTopics.isEmpty
                            ? Icons.event_available_outlined
                            : Icons.event_repeat_outlined,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          dueGrammarTopics.isEmpty
                              ? 'Şu anda zamanı gelen konu yok'
                              : '${dueGrammarTopics.length} konu tekrar zamanı geldi',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    grammarSchedule.isEmpty
                        ? 'En az 3 soru yanıtlanan gramer konuları burada tekrar takvimine alınır.'
                        : 'Plan, toplam başarıyı ve son 14 günlük performansı birlikte değerlendirir. Önerilen aralıklar 1, 3, 7 veya 14 gündür; bu kesin hafıza ölçümü değildir.',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (grammarSchedule.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ...grammarSchedule.map((item) {
                      final topicTitle =
                          item.topicId.replaceAll(RegExp(r'[-_]'), ' ');
                      final date = item.nextReviewAt;
                      final dateText = item.isDue
                          ? 'Tekrar zamanı geldi'
                          : 'Tekrar: ${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          children: [
                            Icon(
                              item.isDue
                                  ? Icons.priority_high_rounded
                                  : Icons.schedule_rounded,
                              size: 18,
                              color: item.isDue
                                  ? theme.colorScheme.error
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                topicTitle,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                            Text(
                              dateText,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: item.isDue
                                    ? theme.colorScheme.error
                                    : null,
                              ),
                            ),
                            if (item.isDue && onOpenGrammarTopic != null)
                              IconButton(
                                tooltip: 'Konuyu çalış',
                                visualDensity: VisualDensity.compact,
                                onPressed: () =>
                                    onOpenGrammarTopic!(item.topicId),
                                icon: const Icon(Icons.play_circle_outline),
                              ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Günlük çalışma dökümü',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          ...summary.days.map((day) {
            final ratio = day.studySeconds / maxSeconds;
            final weekday = const [
              'Pazartesi',
              'Salı',
              'Çarşamba',
              'Perşembe',
              'Cuma',
              'Cumartesi',
              'Pazar',
            ][day.date.weekday - 1];
            return Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '$weekday • ${_dateLabel(day.date)}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(_durationLabel(day.studySeconds)),
                      ],
                    ),
                    const SizedBox(height: 9),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: ratio.clamp(0.0, 1.0),
                        minHeight: 7,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Kelime: ${day.vocabularyWordsReviewed} tekrar • '
                      'Gramer: ${day.grammarCorrectAnswers}/'
                      '${day.grammarQuestionsAnswered} doğru\\n'
                      'Okuma: ${day.readingLessonsCompleted} • '
                      'Konuşma: ${day.speakingPracticesCompleted} • '
                      'Dinleme: ${day.listeningLessonsCompleted}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            );
          }),
          if (summary.activeDays == 0)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'Henüz bu haftaya ait çalışma kaydın yok. '
                'İlk dersini tamamladığında raporun burada oluşacak.',
                textAlign: TextAlign.center,
              ),
            ),
          const SizedBox(height: 16),
          Text(
            'Rapor yalnızca uygulamada kaydedilmiş çalışma verilerini gösterir. '
            'Boş günler sıfır etkinlik olarak listelenir.',
            style: theme.textTheme.bodySmall,
          ),
          ],
        ),
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 19),
          const SizedBox(width: 10),
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}
