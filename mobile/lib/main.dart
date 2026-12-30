import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'learning_engine.dart';
import 'progress_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  final repository =
      await SharedPreferencesProgressRepository.create(preferences);
  runApp(WordMasterApp(progressRepository: repository));
}

class WordMasterApp extends StatelessWidget {
  const WordMasterApp({super.key, this.progressRepository});

  final ProgressRepository? progressRepository;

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
      home: OnboardingScreen(
        repository: progressRepository ?? InMemoryProgressRepository(),
      ),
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

class StudyWord {
  const StudyWord({
    required this.id,
    required this.word,
    required this.meaning,
    required this.example,
    required this.translation,
    required this.partOfSpeech,
  });

  final String id;
  final String word;
  final String meaning;
  final String example;
  final String translation;
  final String partOfSpeech;

  factory StudyWord.fromJson(Map<String, dynamic> json) {
    return StudyWord(
      id: json['id'] as String,
      word: json['word'] as String,
      meaning: json['meaning'] as String,
      example: json['example'] as String,
      translation: json['translation'] as String,
      partOfSpeech: json['partOfSpeech'] as String,
    );
  }
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.repository});

  final ProgressRepository repository;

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
      return;
    }
    if (_step == 1 && _selectedLevel != null) {
      setState(() => _step = 2);
      return;
    }
    if (_step == 2) {
      if (_selectedCode != 'en' || _selectedLevel != 'A1') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'İlk örnek ders şu an İngilizce A1 için hazır. '
              'Diğer dil ve seviyelerin içerikleri hazırlanıyor.',
            ),
          ),
        );
        return;
      }
      final language = languages.firstWhere(
        (item) => item.code == _selectedCode,
      );
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => LearningHomeScreen(
            language: language,
            level: _selectedLevel!,
            dailyGoal: _dailyGoal,
            repository: widget.repository,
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
                                : Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest,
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
                          const descriptions = {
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
                        child: Text(
                          _step == 2 ? 'Öğrenmeye başla' : 'Devam et',
                        ),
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

class LearningHomeScreen extends StatefulWidget {
  const LearningHomeScreen({
    super.key,
    required this.language,
    required this.level,
    required this.dailyGoal,
    required this.repository,
  });

  final LearningLanguage language;
  final String level;
  final int dailyGoal;
  final ProgressRepository repository;

  @override
  State<LearningHomeScreen> createState() => _LearningHomeScreenState();
}

class _LearningHomeScreenState extends State<LearningHomeScreen> {
  late Future<List<StudyWord>> _wordsFuture;
  late Future<LearnerProgress> _progressFuture;

  @override
  void initState() {
    super.initState();
    _wordsFuture = _loadWords();
    _progressFuture = widget.repository.load();
  }

  Future<List<StudyWord>> _loadWords() async {
    final source = await rootBundle
        .loadString('assets/data/content/en_tr_a1_starter.json');
    final decoded = jsonDecode(source) as Map<String, dynamic>;
    final items = decoded['words'] as List<dynamic>;
    return items
        .map((item) => StudyWord.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<void> _openVocabularySession(List<StudyWord> words) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VocabularySessionScreen(
          words: words,
          repository: widget.repository,
          activityId: 'en_tr_a1_starter',
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _progressFuture = widget.repository.load());
  }

  Future<void> _openReviewSession(
    List<StudyWord> words,
    LearnerProgress progress,
  ) async {
    final now = DateTime.now();
    final dueWords = words.where((word) {
      final state = progress.reviewStates[word.id];
      return state != null && state.isDueAt(now);
    }).toList()
      ..sort((a, b) {
        final aDue = progress.reviewStates[a.id]?.dueAt;
        final bDue = progress.reviewStates[b.id]?.dueAt;
        if (aDue == null && bDue == null) return 0;
        if (aDue == null) return -1;
        if (bDue == null) return 1;
        return aDue.compareTo(bDue);
      });

    if (dueWords.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Şu anda zamanı gelmiş kelime tekrarı yok.'),
        ),
      );
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VocabularySessionScreen(
          words: dueWords,
          repository: widget.repository,
          activityId: 'due_words_${now.year}_${now.month}_${now.day}',
          activityType: LearningActivityType.vocabularyReview,
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _progressFuture = widget.repository.load());
  }

  Widget _progressCard(AsyncSnapshot<LearnerProgress> snapshot, int dueCount) {
    if (snapshot.hasError) {
      return Card(
        elevation: 0,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('İlerleme bilgileri yüklenemedi.'),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    setState(() => _progressFuture = widget.repository.load());
                  },
                  child: const Text('Yeniden dene'),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (snapshot.connectionState != ConnectionState.done || !snapshot.hasData) {
      return const Card(
        elevation: 0,
        child: Padding(
          padding: EdgeInsets.all(18),
          child: LinearProgressIndicator(),
        ),
      );
    }

    final progress = snapshot.data!;
    final level = LearnerLevel.fromTotalXp(progress.totalXp);
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Seviye ${level.level}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${progress.totalXp} XP',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            LinearProgressIndicator(value: level.progress),
            const SizedBox(height: 7),
            Text(
              '${level.xpIntoLevel} / ${level.xpForNextLevel} XP • sonraki seviye',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const Divider(height: 24),
            Row(
              children: [
                const Icon(Icons.local_fire_department_outlined),
                const SizedBox(width: 7),
                Text('Çalışma serisi: ${progress.currentStreak} gün'),
                const Spacer(),
                const Icon(Icons.replay_circle_filled_outlined),
                const SizedBox(width: 6),
                Text('Tekrar: $dueCount'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('WordMaster')),
      body: FutureBuilder<List<StudyWord>>(
        future: _wordsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(child: Text('Ders içeriği yüklenemedi.'));
          }
          final words = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(22),
            children: [
              const SizedBox(height: 12),
              const Icon(Icons.school_rounded, size: 52),
              const SizedBox(height: 14),
              const Text(
                'Bugün öğrenmeye hazır mısın?',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Text(
                '${widget.language.nativeName} • ${widget.level} • Günde ${widget.dailyGoal} dakika',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              FutureBuilder<LearnerProgress>(
                future: _progressFuture,
                builder: (context, progressSnapshot) {
                  final progress = progressSnapshot.data;
                  final dueCount = progress == null
                      ? 0
                      : words.where((word) {
                          final state = progress.reviewStates[word.id];
                          return state != null &&
                              state.isDueAt(DateTime.now());
                        }).length;
                  return Column(
                    children: [
                      _progressCard(progressSnapshot, dueCount),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: progress == null || dueCount == 0
                              ? null
                              : () => _openReviewSession(words, progress),
                          icon: const Icon(Icons.replay_circle_filled_outlined),
                          label: Text('Zamanı gelen tekrarlar ($dueCount)'),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              Card(
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'A1 başlangıç kelimeleri',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text('${words.length} örnek kelime ve cümle'),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => _openVocabularySession(words),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Kelime çalışmasına başla'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Not: Bu ilk örnek içerik taslağıdır. Yayın öncesinde uzman kontrolünden geçmelidir.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12),
              ),
            ],
          );
        },
      ),
    );
  }
}

class VocabularySessionScreen extends StatefulWidget {
  const VocabularySessionScreen({
    super.key,
    required this.words,
    required this.repository,
    required this.activityId,
    this.activityType = LearningActivityType.vocabularyLesson,
  });

  final List<StudyWord> words;
  final ProgressRepository repository;
  final String activityId;
  final LearningActivityType activityType;

  @override
  State<VocabularySessionScreen> createState() =>
      _VocabularySessionScreenState();
}

class _VocabularySessionScreenState extends State<VocabularySessionScreen> {
  int _index = 0;
  int _knownCount = 0;
  int _againCount = 0;
  int _earnedXp = 0;
  bool _showMeaning = false;
  bool _finished = false;
  bool _isSaving = false;
  bool _isLoading = true;
  bool _alreadyRewarded = false;
  bool _currentReviewSaved = false;
  int _totalXp = 0;
  int _currentStreak = 0;
  final Map<String, WordReviewState> _reviewStates = {};

  @override
  void initState() {
    super.initState();
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    final progress = await widget.repository.load();
    if (!mounted) return;
    setState(() {
      _reviewStates.addAll(progress.reviewStates);
      _totalXp = progress.totalXp;
      _currentStreak = progress.currentStreak;
      _isLoading = false;
    });
  }

  Future<void> _answer(ReviewRating rating) async {
    if (_isSaving || _isLoading) return;
    setState(() => _isSaving = true);

    try {
      final word = widget.words[_index];

      // If saving the activity completion previously failed, do not apply
      // the same review rating twice when the learner retries.
      if (!_currentReviewSaved) {
        final previous = _reviewStates[word.id] ??
            WordReviewState(wordId: word.id);
        final nextReview = previous.review(rating, DateTime.now());
        await widget.repository.saveWordReview(nextReview);
        _reviewStates[word.id] = nextReview;
        _currentReviewSaved = true;

        if (rating == ReviewRating.again) {
          _againCount++;
        } else {
          _knownCount++;
        }
      }

      if (_index == widget.words.length - 1) {
        final completion = await widget.repository.completeActivity(
          activity: widget.activityType,
          activityId: widget.activityId,
          completedAt: DateTime.now(),
        );
        if (!mounted) return;
        setState(() {
          _earnedXp = completion.xpAwarded;
          _alreadyRewarded = completion.alreadyRewarded;
          _totalXp = completion.progress.totalXp;
          _currentStreak = completion.progress.currentStreak;
          _finished = true;
          _isSaving = false;
        });
      } else {
        if (!mounted) return;
        setState(() {
          _index++;
          _showMeaning = false;
          _currentReviewSaved = false;
          _isSaving = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'İlerleme kaydedilemedi. İnternet gerekmiyor; depolama alanını '
            'kontrol edip tekrar deneyebilirsin.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_finished) {
      return Scaffold(
        appBar: AppBar(title: const Text('Çalışma tamamlandı')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.emoji_events_rounded, size: 64),
                const SizedBox(height: 18),
                const Text(
                  'Harika, oturumu tamamladın!',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                Text(
                  '${widget.words.length} kelimeyi gözden geçirdin.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                Card(
                  elevation: 0,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _ResultMetric(
                          label: 'Bildim',
                          value: '$_knownCount',
                          icon: Icons.check_circle_outline,
                        ),
                        _ResultMetric(
                          label: 'Tekrar',
                          value: '$_againCount',
                          icon: Icons.replay_rounded,
                        ),
                        _ResultMetric(
                          label: 'Kazanılan XP',
                          value: '+$_earnedXp',
                          icon: Icons.bolt_rounded,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text('Toplam XP: $_totalXp  •  Günlük seri: $_currentStreak gün'),
                if (_alreadyRewarded)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Bu ders için bugünkü XP ödülünü daha önce aldın.',
                      textAlign: TextAlign.center,
                    ),
                  ),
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

    final word = widget.words[_index];
    final progress = (_index + 1) / widget.words.length;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.activityType == LearningActivityType.vocabularyReview
            ? 'Kelime tekrarı'
            : 'Kelime çalışması'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'KELİME ${_index + 1} / ${widget.words.length}',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(value: progress),
            const Spacer(),
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 34,
                ),
                child: Column(
                  children: [
                    Text(
                      word.partOfSpeech.toUpperCase(),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      word.word,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (_showMeaning) ...[
                      Text(
                        word.meaning,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        word.example,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 18),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        word.translation,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ] else
                      const Text(
                        'Anlamını hatırlamaya çalış.',
                        textAlign: TextAlign.center,
                      ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            if (!_showMeaning)
              FilledButton(
                onPressed: () => setState(() => _showMeaning = true),
                child: const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text('Anlamı göster'),
                ),
              )
            else ...[
              OutlinedButton.icon(
                onPressed: _isSaving ? null : () => _answer(ReviewRating.again),
                icon: const Icon(Icons.replay_rounded),
                label: const Padding(
                  padding: EdgeInsets.all(11),
                  child: Text('Tekrar etmeliyim'),
                ),
              ),
              const SizedBox(height: 7),
              OutlinedButton(
                onPressed: _isSaving ? null : () => _answer(ReviewRating.hard),
                child: const Padding(
                  padding: EdgeInsets.all(11),
                  child: Text('Zor hatırladım'),
                ),
              ),
              const SizedBox(height: 7),
              FilledButton(
                onPressed: _isSaving ? null : () => _answer(ReviewRating.good),
                child: const Padding(
                  padding: EdgeInsets.all(11),
                  child: Text('Hatırladım'),
                ),
              ),
              const SizedBox(height: 7),
              FilledButton.tonal(
                onPressed: _isSaving ? null : () => _answer(ReviewRating.easy),
                child: const Padding(
                  padding: EdgeInsets.all(11),
                  child: Text('Çok kolaydı'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}


class _ResultMetric extends StatelessWidget {
  const _ResultMetric({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
        ),
        Text(label, style: Theme.of(context).textTheme.labelMedium),
      ],
    );
  }
}
