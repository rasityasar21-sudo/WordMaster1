import 'package:flutter/material.dart';

import '../../../progress_repository.dart';

class LearningStatisticsScreen extends StatelessWidget {
  const LearningStatisticsScreen({
    super.key,
    required this.summary,
    required this.level,
  });

  final WeeklyLearningSummary summary;
  final String level;

  String _dateLabel(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}';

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
    return Scaffold(
      appBar: AppBar(title: const Text('Öğrenme raporun')),
      body: ListView(
        padding: const EdgeInsets.all(20),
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
                      '${day.grammarQuestionsAnswered} doğru',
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
