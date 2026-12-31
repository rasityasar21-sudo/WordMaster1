import 'package:flutter/material.dart';

import '../../../models/grammar_lesson.dart';
import '../../../learning_engine.dart';

/// A level-scoped curriculum overview with prerequisite-aware lesson states.
class GrammarCurriculumScreen extends StatefulWidget {
  const GrammarCurriculumScreen({
    super.key,
    required this.level,
    required this.lessons,
    required this.allLessons,
    required this.completedLessonIds,
    required this.onOpenLesson,
    required this.onStartMixedPractice,
    this.reviewSchedule = const [],
    this.onStartTopicReview,
  });

  final String level;
  final List<GrammarLesson> lessons;
  final List<GrammarLesson> allLessons;
  final Set<String> completedLessonIds;
  final Future<Set<String>> Function(GrammarLesson lesson) onOpenLesson;
  final VoidCallback onStartMixedPractice;
  final List<GrammarTopicSchedule> reviewSchedule;
  final ValueChanged<String>? onStartTopicReview;

  @override
  State<GrammarCurriculumScreen> createState() => _GrammarCurriculumScreenState();
}

class _GrammarCurriculumScreenState extends State<GrammarCurriculumScreen> {
  late Set<String> _completedLessonIds;

  @override
  void initState() {
    super.initState();
    _completedLessonIds = Set.of(widget.completedLessonIds);
  }

  Future<void> _openLesson(GrammarLesson lesson) async {
    final updated = await widget.onOpenLesson(lesson);
    if (!mounted) return;
    setState(() => _completedLessonIds = Set.of(updated));
  }

  @override
  Widget build(BuildContext context) {
    final level = widget.level;
    final lessons = widget.lessons;
    final allLessons = widget.allLessons;
    final completedLessonIds = _completedLessonIds;
    final completed = lessons
        .where((lesson) => completedLessonIds.contains(lesson.id))
        .length;
    final unlocked = lessons
        .where((lesson) => GrammarCurriculumPlanner.isUnlocked(
              lesson: lesson,
              completedLessonIds: completedLessonIds,
            ))
        .length;
    final locked = lessons.length - unlocked;
    final nextLessons = lessons.where((lesson) =>
        !completedLessonIds.contains(lesson.id) &&
        GrammarCurriculumPlanner.isUnlocked(
          lesson: lesson,
          completedLessonIds: completedLessonIds,
        )).toList(growable: false);
    final nextLesson = nextLessons.isEmpty ? null : nextLessons.first;
    final available = nextLessons.length;
    final progress = lessons.isEmpty ? 0.0 : completed / lessons.length;

    return Scaffold(
      appBar: AppBar(title: Text('$level gramer müfredatı')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$level öğrenme yolculuğu',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          )),
                  const SizedBox(height: 6),
                  Text('$completed / ${lessons.length} ders tamamlandı'),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(value: progress, minHeight: 8),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(child: _CurriculumMetric(value: '$completed', label: 'Tamamlandı')),
                      Expanded(child: _CurriculumMetric(value: '$available', label: 'Açık')),
                      Expanded(child: _CurriculumMetric(value: '$locked', label: 'Kilitli')),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (nextLesson != null)
            Card(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('SIRADAKİ ÖNERİ',
                        style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.7)),
                    const SizedBox(height: 6),
                    Text(nextLesson.title,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            )),
                    const SizedBox(height: 4),
                    Text('${nextLesson.questions.length} alıştırma • Açıklama ve örnekler'),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: () => _openLesson(nextLesson),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Derse başla'),
                    ),
                  ],
                ),
              ),
            )
          else if (completed == lessons.length)
            const Card(
              child: ListTile(
                leading: Icon(Icons.emoji_events_outlined),
                title: Text('Bu seviyedeki gramer derslerini tamamladın.'),
                subtitle: Text('Bir sonraki seviyeye geçmeye hazırsın.'),
              ),
            ),
          if (lessons.any((lesson) => GrammarCurriculumPlanner.isUnlocked(
                lesson: lesson,
                completedLessonIds: completedLessonIds,
              ))) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: widget.onStartMixedPractice,
              icon: const Icon(Icons.quiz_outlined),
              label: const Text('Karma gramer sınavı'),
            ),
          ],
          if (widget.reviewSchedule.isNotEmpty) ...[
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Kişisel tekrar planın',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            )),
                    const SizedBox(height: 4),
                    const Text('Önce daha düşük başarı gösterdiğin ve tekrar zamanı gelen konular.'),
                    const SizedBox(height: 8),
                    ...widget.reviewSchedule.map((schedule) {
                      final lesson = allLessons.where((item) => item.id == schedule.topicId).firstOrNull;
                      final title = lesson?.title ?? schedule.topicId;
                      final dueLabel = schedule.isDue
                          ? 'Tekrar zamanı geldi'
                          : 'Sonraki tekrar: ${schedule.nextReviewAt.day.toString().padLeft(2, '0')}.${schedule.nextReviewAt.month.toString().padLeft(2, '0')}.${schedule.nextReviewAt.year}';
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
                              Text('${(schedule.accuracy * 100).round()}%'),
                            ]),
                            const SizedBox(height: 4),
                            LinearProgressIndicator(value: schedule.accuracy.clamp(0.0, 1.0)),
                            const SizedBox(height: 3),
                            Text('$dueLabel • ${schedule.attempts} soru', style: Theme.of(context).textTheme.bodySmall),
                            if (widget.onStartTopicReview != null)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  onPressed: () => widget.onStartTopicReview!(schedule.topicId),
                                  icon: const Icon(Icons.replay_rounded, size: 18),
                                  label: const Text('Bu konuyu tekrar et'),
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
          ],
          const SizedBox(height: 8),
          Text('Ders sırası',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  )),
          const SizedBox(height: 8),
          ...lessons.asMap().entries.map((entry) {
            final index = entry.key;
            final lesson = entry.value;
            final isCompleted = completedLessonIds.contains(lesson.id);
            final isUnlocked = GrammarCurriculumPlanner.isUnlocked(
              lesson: lesson,
              completedLessonIds: completedLessonIds,
            );
            final missing = lesson.prerequisiteIds
                .where((id) => !completedLessonIds.contains(id))
                .map((id) => allLessons.where((item) => item.id == id).isEmpty
                    ? id
                    : allLessons.firstWhere((item) => item.id == id).title)
                .toList(growable: false);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                elevation: 0,
                child: ListTile(
                  enabled: isUnlocked,
                  leading: CircleAvatar(
                    backgroundColor: isCompleted
                        ? Theme.of(context).colorScheme.tertiaryContainer
                        : null,
                    child: isCompleted
                        ? const Icon(Icons.check_rounded)
                        : isUnlocked
                            ? Text('${index + 1}')
                            : const Icon(Icons.lock_outline),
                  ),
                  title: Text(lesson.title,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(isCompleted
                      ? 'Tamamlandı • ${lesson.questions.length} alıştırma'
                      : isUnlocked
                          ? '${lesson.questions.length} alıştırma • Başlamaya hazır'
                          : 'Önce tamamla: ${missing.join(', ')}'),
                  trailing: Icon(isCompleted
                      ? Icons.check_circle_outline
                      : isUnlocked
                          ? Icons.chevron_right
                          : Icons.lock_outline),
                  onTap: isUnlocked ? () => _openLesson(lesson) : null,
                ),
              ),
            );
          }),
          const SizedBox(height: 8),
          Text(
            'Not: Bazı gramer içerikleri hâlen editoryal inceleme gerektiren taslak durumundadır.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _CurriculumMetric extends StatelessWidget {
  const _CurriculumMetric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  )),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      );
}
