import 'package:flutter/material.dart';

import '../../../data/study_content_repository.dart';
import '../../../data/user_settings_repository.dart';
import '../../../models/user_learning_settings.dart';

class LearningSettingsScreen extends StatefulWidget {
  const LearningSettingsScreen({
    super.key,
    required this.repository,
    required this.currentSettings,
  });

  final UserSettingsRepository repository;
  final UserLearningSettings currentSettings;

  @override
  State<LearningSettingsScreen> createState() => _LearningSettingsScreenState();
}

class _LearningSettingsScreenState extends State<LearningSettingsScreen> {
  static const _contentRepository = StudyContentRepository();
  static const _dailyGoals = [5, 10, 15, 20, 30];
  static const _weeklyGoals = [35, 70, 105, 140, 175, 210, 280, 350];

  late String _level = widget.currentSettings.level;
  late int _dailyGoal = widget.currentSettings.dailyGoalMinutes;
  late int _weeklyGoal = widget.currentSettings.weeklyGoalMinutes;
  late Future<List<String>> _levels;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _levels = _contentRepository.loadAvailableLevels(
      learningLanguage: widget.currentSettings.learningLanguageCode,
      explanationLanguage: widget.currentSettings.explanationLanguageCode,
    );
  }

  Future<void> _save(List<String> availableLevels) async {
    if (!availableLevels.contains(_level)) return;
    setState(() => _saving = true);
    final updated = UserLearningSettings(
      interfaceLocale: widget.currentSettings.interfaceLocale,
      learningLanguageCode: widget.currentSettings.learningLanguageCode,
      explanationLanguageCode: widget.currentSettings.explanationLanguageCode,
      contentLocale: widget.currentSettings.contentLocale,
      level: _level,
      dailyGoalMinutes: _dailyGoal,
      weeklyGoalMinutes: _weeklyGoal,
    );
    try {
      await widget.repository.save(updated);
      if (!mounted) return;
      Navigator.of(context).pop(updated);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ayarlar kaydedilemedi. Tekrar dene.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Öğrenme ayarları')),
      body: FutureBuilder<List<String>>(
        future: _levels,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(
              child: Text('Bu dil çifti için kullanılabilir seviyeler yüklenemedi.'),
            );
          }
          final levels = snapshot.data!;
          if (!levels.contains(_level)) _level = levels.first;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text('Öğrenme dili',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.language),
                title: Text(widget.currentSettings.learningLanguageCode.toUpperCase()),
                subtitle: const Text('İçerik kataloğunda desteklenen dil'),
              ),
              const Divider(),
              const Text('Açıklama dili',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.translate),
                title: Text(widget.currentSettings.explanationLanguageCode.toUpperCase()),
                subtitle: const Text('Anlamlar ve açıklamalar bu dilde gösterilir'),
              ),
              const SizedBox(height: 18),
              const Text('Dil seviyesi',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: _level,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(), labelText: 'CEFR seviyesi'),
                items: levels.map((level) => DropdownMenuItem(
                  value: level, child: Text(level))).toList(growable: false),
                onChanged: _saving ? null : (value) {
                  if (value != null) setState(() => _level = value);
                },
              ),
              const SizedBox(height: 22),
              const Text('Günlük çalışma hedefi',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: _dailyGoal,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(), labelText: 'Dakika / gün'),
                items: _dailyGoals.map((goal) => DropdownMenuItem(
                  value: goal, child: Text('$goal dakika'))).toList(growable: false),
                onChanged: _saving ? null : (value) {
                  if (value != null) setState(() => _dailyGoal = value);
                },
              ),
              const SizedBox(height: 18),
              const Text('Haftalık çalışma hedefi',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: _weeklyGoal,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(), labelText: 'Dakika / hafta'),
                items: _weeklyGoals.map((goal) => DropdownMenuItem(
                  value: goal, child: Text('$goal dakika'))).toList(growable: false),
                onChanged: _saving ? null : (value) {
                  if (value != null) setState(() => _weeklyGoal = value);
                },
              ),
              const SizedBox(height: 12),
              const Text(
                'Dil seçenekleri yalnızca ilgili içerik paketi hazır olduğunda açılır. Desteklenmeyen dil çiftleri burada seçilemez.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _saving ? null : () => _save(levels),
                child: _saving
                    ? const SizedBox(height: 20, width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Ayarları kaydet'),
              ),
            ],
          );
        },
      ),
    );
  }
}
