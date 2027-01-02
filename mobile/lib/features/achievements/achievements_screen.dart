import 'dart:math';

import 'package:flutter/material.dart';

import '../../progress_repository.dart';

class Achievement {
  const Achievement(this.title, this.description, this.value, this.target);

  final String title;
  final String description;
  final int value;
  final int target;

  bool get isEarned => value >= target;
  double get progress => min(1, value / target);
}

/// Achievements are derived from stored progress, so they need no extra data
/// and cannot drift out of sync.
List<Achievement> buildAchievements(LearnerProgress progress) {
  final studied = progress.reviewStates.length;
  final activities = progress.completedActivityKeys.length;
  final streak = max(progress.longestStreak, progress.currentStreak);
  return [
    Achievement('İlk adım', 'İlk etkinliğini tamamla', activities, 1),
    Achievement('Kararlı', '25 etkinlik tamamla', activities, 25),
    Achievement('Bir haftalık seri', '7 günlük seriye ulaş', streak, 7),
    Achievement('Bir aylık seri', '30 günlük seriye ulaş', streak, 30),
    Achievement('Kelime avcısı', '50 kelime veya anlam çalış', studied, 50),
    Achievement('Söz ustası', '500 kelime veya anlam çalış', studied, 500),
    Achievement('Yükseliş', '500 XP kazan', progress.totalXp, 500),
  ];
}

class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key, required this.repository});

  final ProgressRepository repository;

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  late final Future<LearnerProgress> _progress = widget.repository.load();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Başarılar')),
      body: FutureBuilder<LearnerProgress>(
        future: _progress,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Başarılar yüklenemedi.'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final item in buildAchievements(snapshot.data!))
                Card(
                  child: ListTile(
                    leading: Icon(item.isEarned
                        ? Icons.emoji_events
                        : Icons.lock_outline),
                    title: Text(item.title),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.description),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(value: item.progress),
                      ],
                    ),
                    trailing:
                        Text('${min(item.value, item.target)}/${item.target}'),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
