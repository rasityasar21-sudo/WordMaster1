import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const WordMasterApp());
}

class WordMasterApp extends StatelessWidget {
  const WordMasterApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF4568F5);
    return MaterialApp(
      title: 'WordMaster',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
        scaffoldBackgroundColor: const Color(0xFFF5F7FC),
      ),
      home: const OnboardingScreen(),
    );
  }
}

class LearningLanguage {
  const LearningLanguage({
    required this.code,
    required this.nativeName,
    required this.englishName,
    required this.textDirection,
  });

  final String code;
  final String nativeName;
  final String englishName;
  final TextDirection textDirection;

  factory LearningLanguage.fromJson(Map<String, dynamic> json) {
    return LearningLanguage(
      code: json['code'] as String,
      nativeName: json['nativeName'] as String,
      englishName: json['englishName'] as String,
      textDirection: json['textDirection'] == 'rtl'
          ? TextDirection.rtl
          : TextDirection.ltr,
    );
  }
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late final Future<List<LearningLanguage>> _languages = _loadLanguages();
  final List<String> _levels = const ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];
  final List<int> _dailyGoals = const [5, 10, 15, 20, 30];

  int _step = 0;
  String? _selectedCode;
  String? _selectedLevel;
  int _dailyGoal = 10;

  Future<List<LearningLanguage>> _loadLanguages() async {
    final source = await rootBundle.loadString('assets/data/languages.json');
    final decoded = jsonDecode(source) as List<dynamic>;
    return decoded
        .map((item) => LearningLanguage.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  void _continue(List<LearningLanguage> languages) {
    if (_step == 0 && _selectedCode != null) {
      setState(() => _step = 1);
    } else if (_step == 1 && _selectedLevel != null) {
      setState(() => _step = 2);
    } else if (_step == 2) {
      final language = languages.firstWhere(
        (item) => item.code == _selectedCode,
      );
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => LearningHomeScreen(
            language: language,
            level: _selectedLevel!,
            dailyGoal: _dailyGoal,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<LearningLanguage>>(
      future: _languages,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return const Scaffold(
            body: Center(child: Text('Dil kataloğu yüklenemedi.')),
          );
        }

        final languages = snapshot.data!;
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'WORDMASTER',
              style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.5),
            ),
            leading: _step == 0
                ? null
                : IconButton(
                    tooltip: 'Geri',
                    onPressed: () => setState(() => _step--),
                    icon: const Icon(Icons.arrow_back),
                  ),
          ),
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Row(
                    children: List.generate(
                      3,
                      (index) => Expanded(
                        child: Container(
                          height: 5,
                          margin: EdgeInsets.only(right: index == 2 ? 0 : 7),
                          decoration: BoxDecoration(
                            color: index <= _step
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      Text(
                        'ADIM ${_step + 1} / 3',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _step == 0
                            ? 'Hangi dili öğrenmek istiyorsun?'
                            : _step == 1
                                ? 'Mevcut seviyen nedir?'
                                : 'Günlük hedefini belirle.',
                        style: const TextStyle(
                          fontSize: 27,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _step == 0
                            ? 'Bir dil seçerek öğrenme yolculuğunu başlat.'
                            : _step == 1
                                ? 'Emin değilsen başlangıç seviyesiyle başlayabilirsin.'
                                : 'Her gün ayırabileceğin süreye uygun bir hedef seç.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 22),
                      if (_step == 0)
                        ...languages.map((language) {
                          final selected = _selectedCode == language.code;
                          return _ChoiceCard(
                            selected: selected,
                            title: language.nativeName,
                            subtitle: language.englishName,
                            direction: language.textDirection,
                            onTap: () => setState(
                              () => _selectedCode = language.code,
                            ),
                          );
                        }),
                      if (_step == 1)
                        ..._levels.map((level) {
                          final descriptions = {
                            'A1': 'Başlangıç',
                            'A2': 'Temel',
                            'B1': 'Orta',
                            'B2': 'Orta üstü',
                            'C1': 'İleri',
                            'C2': 'Yetkin',
                          };
                          return _ChoiceCard(
                            selected: _selectedLevel == level,
                            title: level,
                            subtitle: descriptions[level]!,
                            onTap: () => setState(
                              () => _selectedLevel = level,
                            ),
                          );
                        }),
                      if (_step == 2)
                        ..._dailyGoals.map((goal) {
                          return _ChoiceCard(
                            selected: _dailyGoal == goal,
                            title: '$goal dakika',
                            subtitle: goal == 5
                                ? 'Kısa ve kolay başlangıç'
                                : goal == 10
                                    ? 'Dengeli günlük çalışma'
                                    : goal == 15
                                        ? 'Düzenli pratik'
                                        : goal == 20
                                            ? 'Daha kapsamlı çalışma'
                                            : 'Uzun çalışma oturumu',
                            onTap: () => setState(() => _dailyGoal = goal),
                          );
                        }),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: (_step == 0 && _selectedCode == null) ||
                              (_step == 1 && _selectedLevel == null)
                          ? null
                          : () => _continue(languages),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Text(_step == 2 ? 'Öğrenmeye başla' : 'Devam et'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.direction = TextDirection.ltr,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final TextDirection direction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Card(
        elevation: 0,
        color: selected ? scheme.primaryContainer : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: ListTile(
          onTap: onTap,
          title: Text(
            title,
            textDirection: direction,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(subtitle),
          trailing: selected
              ? Icon(Icons.check_circle, color: scheme.primary)
              : const Icon(Icons.chevron_right),
        ),
      ),
    );
  }
}

class LearningHomeScreen extends StatelessWidget {
  const LearningHomeScreen({
    super.key,
    required this.language,
    required this.level,
    required this.dailyGoal,
  });

  final LearningLanguage language;
  final String level;
  final int dailyGoal;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('WordMaster'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(22),
        children: [
          const SizedBox(height: 18),
          const Icon(Icons.school_rounded, size: 54),
          const SizedBox(height: 18),
          const Text(
            'Öğrenme yolculuğun başladı!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Text(
            '${language.nativeName} • $level • Günde $dailyGoal dakika',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 28),
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Sıradaki adım',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Kelime öğrenme ve tekrar ekranlarını hazırlıyoruz. '
                    'Bu ekran şu an başlangıç özeti olarak çalışır.',
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.tune),
                    label: const Text('Tercihleri değiştir'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
