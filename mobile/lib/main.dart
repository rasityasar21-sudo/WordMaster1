// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/supabase_config.dart';
import 'data/auth_repository.dart';
import 'data/profiled_progress_startup.dart';
import 'data/active_profile_session.dart';
import 'data/sqlite_progress_repository.dart';
import 'data/cloud_progress_event_repository.dart';
import 'data/progress_event_sync_service.dart';
import 'data/guest_progress_merge_preview.dart';
import 'data/guest_progress_merge_service.dart';
import 'features/account/presentation/account_screen.dart';
import 'features/settings/presentation/learning_settings_screen.dart';

import 'learning_engine.dart';
import 'progress_repository.dart';
import 'models/study_content.dart';
import 'models/grammar_lesson.dart';
import 'data/study_content_repository.dart';
import 'data/grammar_content_repository.dart';
import 'data/learning_content_catalog_repository.dart';
import 'data/user_settings_repository.dart';
import 'models/user_learning_settings.dart';
import 'features/grammar/presentation/grammar_lesson_screen.dart';
import 'features/grammar/presentation/grammar_curriculum_screen.dart';
import 'features/grammar/presentation/grammar_mixed_practice_screen.dart';
import 'models/reading_content.dart';
import 'features/reading/presentation/reading_lesson_screen.dart';
import 'models/speaking_content.dart';
import 'features/speaking/presentation/speaking_practice_screen.dart';
import 'models/writing_content.dart';
import 'models/listening_content.dart';
import 'features/listening/presentation/listening_practice_screen.dart';
import 'features/writing/presentation/writing_practice_screen.dart';
import 'shared/widgets/choice_card.dart';
import 'features/learning/presentation/vocabulary_session_screen.dart';
import 'features/vocabulary/presentation/vocabulary_library_screen.dart';
import 'features/ai/presentation/ai_tutor_screen.dart';
import 'features/progress/presentation/learning_statistics_screen.dart';
import 'features/achievements/achievements_screen.dart';
import 'features/assessment/placement_test_screen.dart';

export 'models/study_content.dart';
export 'features/learning/presentation/vocabulary_session_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AuthRepository? authRepository;
  final supabaseConfig = SupabaseConfig.fromEnvironment();
  if (supabaseConfig.isConfigured) {
    await Supabase.initialize(
      url: supabaseConfig.url,
      publishableKey: supabaseConfig.publishableKey,
    );
    authRepository = SupabaseAuthRepository(Supabase.instance.client);
  }
  final preferences = await SharedPreferences.getInstance();
  final localRepository =
      await SharedPreferencesProgressRepository.create(preferences);
  final startup = await ProfiledProgressStartup.open(
    authUserId: authRepository == null
        ? null
        : Supabase.instance.client.auth.currentUser?.id,
    accountDisplayName: 'WordMaster hesabı',
    legacyProgress: await localRepository.load(),
  );
  final profileSession = ActiveProfileSession(
    registry: startup.registry,
    activeProfile: startup.activeProfile,
    progressRepository: startup.progressRepository,
  );
  runApp(WordMasterApp(
    progressRepository: startup.progressRepository,
    profileSession: profileSession,
    settingsRepository: SharedPreferencesUserSettingsRepository(preferences),
    authRepository: authRepository,
  ));
}

class WordMasterApp extends StatelessWidget {
  const WordMasterApp({
    super.key,
    this.progressRepository,
    this.profileSession,
    this.settingsRepository,
    this.authRepository,
  });

  final ProgressRepository? progressRepository;
  final ActiveProfileSession? profileSession;
  final UserSettingsRepository? settingsRepository;
  final AuthRepository? authRepository;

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
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ),
      ),
      home: OnboardingScreen(
        repository: progressRepository ?? InMemoryProgressRepository(),
        settingsRepository: settingsRepository ?? InMemoryUserSettingsRepository(),
        authRepository: authRepository,
        profileSession: profileSession,
      ),
    );
  }
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.repository,
    required this.settingsRepository,
    this.authRepository,
    this.profileSession,
  });

  final ProgressRepository repository;
  final UserSettingsRepository settingsRepository;
  final AuthRepository? authRepository;
  final ActiveProfileSession? profileSession;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _explanationLanguageCode = 'tr';
  static const _contentRepository = StudyContentRepository();

  late final Future<List<LearningLanguage>> _languages =
      _contentRepository.loadAvailableLearningLanguages(
    explanationLanguage: _explanationLanguageCode,
  );
  List<String> _levels = const ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];
  final List<int> _dailyGoals = const [5, 10, 15, 20, 30];

  int _step = 0;
  String? _selectedCode;
  String? _selectedLevel;
  int _dailyGoal = 10;
  bool _settingsReady = false;
  bool _isSavingSettings = false;

  @override
  void initState() {
    super.initState();
    _restoreSettings();
  }

  Future<void> _restoreSettings() async {
    UserLearningSettings? restored;
    try {
      final settings = await widget.settingsRepository.load();
      if (!mounted) return;
      if (settings != null) {
        restored = settings;
        setState(() {
          _selectedCode = settings.learningLanguageCode;
          _selectedLevel = settings.level;
          _dailyGoal = settings.dailyGoalMinutes;
        });
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kayıtlı ayarlar yüklenemedi. Varsayılan ayarlar kullanılacak.'),
        ),
      );
    }
    if (!mounted) return;
    setState(() => _settingsReady = true);
    if (restored != null) await _openSavedCourse(restored);
  }

  /// Returning learners go straight to their course. Onboarding stays below it
  /// so that the saved choices can still be changed.
  Future<void> _openSavedCourse(UserLearningSettings settings) async {
    try {
      final languages = await _languages;
      final packs = await _contentRepository.loadContentPacks(
        learningLanguage: settings.learningLanguageCode,
        explanationLanguage: _explanationLanguageCode,
        level: settings.level,
      );
      final matches = languages
          .where((item) => item.code == settings.learningLanguageCode);
      if (!mounted || packs.isEmpty || matches.isEmpty) return;
      _openHome(matches.first);
    } catch (_) {
      // The onboarding screen reports catalogue errors itself.
    }
  }

  void _openHome(LearningLanguage language) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LearningHomeScreen(
          language: language,
          explanationLanguageCode: _explanationLanguageCode,
          level: _selectedLevel!,
          dailyGoal: _dailyGoal,
          repository: widget.repository,
          settingsRepository: widget.settingsRepository,
          authRepository: widget.authRepository,
          profileSession: widget.profileSession,
        ),
      ),
    );
  }

  Future<void> _takePlacementTest() async {
    final level = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const PlacementTestScreen()),
    );
    if (!mounted || level == null || !_levels.contains(level)) return;
    setState(() => _selectedLevel = level);
  }

  Future<void> _continue(List<LearningLanguage> languages) async {
    if (_step == 0 && _selectedCode != null) {
      final availableLevels = await _contentRepository.loadAvailableLevels(
        learningLanguage: _selectedCode!,
        explanationLanguage: _explanationLanguageCode,
      );
      if (availableLevels.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bu dil için henüz yayımlanabilir bir içerik paketi yok.'),
          ),
        );
        return;
      }
      if (!mounted) return;
      setState(() {
        _levels = availableLevels;
        _step = 1;
      });
      return;
    }
    if (_step == 1 && _selectedLevel != null) {
      setState(() => _step = 2);
      return;
    }
    if (_step == 2) {
      final availablePacks = await _contentRepository.loadContentPacks(
        learningLanguage: _selectedCode,
        explanationLanguage: _explanationLanguageCode,
        level: _selectedLevel,
      );
      if (availablePacks.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Seçilen dil ve seviye için içerik paketi bulunamadı.'),
          ),
        );
        return;
      }
      final language = languages.firstWhere(
        (item) => item.code == _selectedCode,
      );
      setState(() => _isSavingSettings = true);
      try {
        await widget.settingsRepository.save(
          UserLearningSettings(
            learningLanguageCode: _selectedCode!,
            explanationLanguageCode: _explanationLanguageCode,
            contentLocale: language.locale,
            level: _selectedLevel!,
            dailyGoalMinutes: _dailyGoal,
          ),
        );
      } catch (_) {
        if (!mounted) return;
        setState(() => _isSavingSettings = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ayarlar kaydedilemedi. Tekrar dene.')),
        );
        return;
      }
      if (!mounted) return;
      setState(() => _isSavingSettings = false);
      _openHome(language);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_settingsReady) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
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
                          return ChoiceCard(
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
                          return ChoiceCard(
                            selected: _selectedLevel == level,
                            title: level,
                            subtitle: descriptions[level]!,
                            onTap: () => setState(
                              () => _selectedLevel = level,
                            ),
                          );
                        }),
                      if (_step == 1)
                        TextButton.icon(
                          onPressed: _takePlacementTest,
                          icon: const Icon(Icons.quiz_outlined),
                          label: const Text('Seviyemi belirle'),
                        ),
                      if (_step == 2)
                        ..._dailyGoals.map((goal) {
                          return ChoiceCard(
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
                      onPressed: _isSavingSettings ||
                              (_step == 0 && _selectedCode == null) ||
                              (_step == 1 && _selectedLevel == null)
                          ? null
                          : () => _continue(languages),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Text(
                          _isSavingSettings
                              ? 'Kaydediliyor...'
                              : _step == 2
                                  ? 'Öğrenmeye başla'
                                  : 'Devam et',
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


class _AnalyticsMetric extends StatelessWidget {
  const _AnalyticsMetric({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest
            .withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}

class LearningHomeScreen extends StatefulWidget {
  const LearningHomeScreen({
    super.key,
    required this.language,
    this.explanationLanguageCode = 'tr',
    required this.level,
    required this.dailyGoal,
    required this.repository,
    this.settingsRepository,
    this.authRepository,
    this.profileSession,
  });

  final LearningLanguage language;
  final String explanationLanguageCode;
  final String level;
  final int dailyGoal;
  final ProgressRepository repository;
  final UserSettingsRepository? settingsRepository;
  final AuthRepository? authRepository;
  final ActiveProfileSession? profileSession;

  @override
  State<LearningHomeScreen> createState() => _LearningHomeScreenState();
}

class _LearningHomeScreenState extends State<LearningHomeScreen>
    with WidgetsBindingObserver {
  StreamSubscription<AuthState>? _authSubscription;
  Timer? _syncRetryTimer;
  bool _automaticSyncInProgress = false;
  late ProgressRepository _activeRepository;
  int _profileSwitchesInProgress = 0;
  Future<T> _withGuestMergeService<T>(
    Future<T> Function(GuestProgressMergeService service) operation,
  ) async {
    final session = widget.profileSession;
    if (session == null) {
      throw StateError('Profil yönetimi kullanılamıyor.');
    }
    return session.runExclusive((accountRepository) async {
      final accountUserId = session.activeProfile.authUserId;
      if (session.activeProfile.isGuest || accountUserId == null) {
        throw StateError('Misafir ilerlemesini aktarmak için önce hesabına giriş yap.');
      }
      final profiles = await session.registry.listProfiles();
      final guestProfiles = profiles.where((profile) => profile.isGuest).toList();
      if (guestProfiles.isEmpty) {
        throw StateError('Bu cihazda aktarılabilecek misafir profili bulunamadı.');
      }
      final guestProfile = guestProfiles.first;
      final guestRepository = await SqliteProgressRepository.open(
        databasePath: session.registry.progressDatabasePathFor(guestProfile),
      );
      try {
        final service = GuestProgressMergeService(
          guestRepository: guestRepository,
          accountRepository: accountRepository,
          accountUserId: accountUserId,
        );
        return await operation(service);
      } finally {
        await guestRepository.close();
      }
    });
  }

  Future<GuestProgressMergePreview> _previewGuestProgress() =>
      _withGuestMergeService((service) => service.preview());

  Future<int> _importGuestProgress() =>
      _withGuestMergeService(
        (service) => service.confirmAndImport(userConfirmed: true),
      );

  Future<void> _openLearningSettings() async {
    final settingsRepository = widget.settingsRepository;
    if (settingsRepository == null) return;
    final current = await settingsRepository.load();
    if (!mounted || current == null) return;
    final updated = await Navigator.of(context).push<UserLearningSettings>(
      MaterialPageRoute(
        builder: (_) => LearningSettingsScreen(
          repository: settingsRepository,
          currentSettings: current,
        ),
      ),
    );
    if (!mounted || updated == null) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => LearningHomeScreen(
          language: widget.language,
          explanationLanguageCode: updated.explanationLanguageCode,
          level: updated.level,
          dailyGoal: updated.dailyGoalMinutes,
          repository: _activeRepository,
          settingsRepository: settingsRepository,
          authRepository: widget.authRepository,
          profileSession: widget.profileSession,
        ),
      ),
    );
  }

  Future<int> _syncPendingEvents() async {
    final session = widget.profileSession;
    if (session != null) {
      return session.runExclusive(_syncWithRepository);
    }
    final local = _activeRepository;
    if (local is! SqliteProgressRepository) {
      throw StateError('SQLite progress storage is not available.');
    }
    return _syncWithRepository(local);
  }

  Future<int> _syncWithRepository(SqliteProgressRepository local) async {
    final cloud = SupabaseCloudProgressEventRepository(
      Supabase.instance.client,
    );
    final service = ProgressEventSyncService(
      localRepository: local,
      cloudRepository: cloud,
    );
    final result = await service.syncPendingEvents();
    return result.uploadedCount + result.downloadedCount;
  }

  late Future<List<StudyWord>> _wordsFuture;
  late Future<LearnerProgress> _progressFuture;
  late Future<LearningContentCatalog> _catalogFuture;
  Set<String> _availableModuleIds = const {};

  Future<List<StudyWord>> _loadSelectedVocabularyPack() async {
    final contentRepository = const StudyContentRepository();
    final packs = await contentRepository.loadContentPacks(
      learningLanguage: widget.language.code,
      explanationLanguage: widget.explanationLanguageCode,
      level: widget.level,
    );
    if (packs.isEmpty) {
      throw StateError('Seçilen seviye için içerik paketi bulunamadı.');
    }
    return contentRepository.loadWordsForPack(packs.first);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _activeRepository = widget.profileSession?.progressRepository ?? widget.repository;
    _wordsFuture = _loadSelectedVocabularyPack();
    _progressFuture = _activeRepository.load();
    _catalogFuture = LearningContentCatalogRepository()
        .load(
          learningLanguage: widget.language.code,
          explanationLanguage: widget.explanationLanguageCode,
          level: widget.level,
        )
        .then((catalog) {
          if (mounted) {
            setState(() {
              _availableModuleIds = catalog.availableModuleIds;
            });
          }
          return catalog;
        })
        .catchError((Object _) {
          if (mounted) {
            setState(() => _availableModuleIds = const {});
          }
          return LearningContentCatalog(const []);
        });
    unawaited(_catalogFuture);

    final auth = widget.authRepository;
    if (auth != null) {
      _authSubscription = auth.authStateChanges.listen((state) {
        unawaited(_handleAuthStateChanged(state));
      });
      _syncRetryTimer = Timer.periodic(
        const Duration(minutes: 2),
        (_) => unawaited(_runAutomaticSync()),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_runAutomaticSync());
      });
    }
  }

  Future<void> _handleAuthStateChanged(AuthState state) async {
    final session = widget.profileSession;
    if (session == null || !mounted) {
      if (state.session != null) unawaited(_runAutomaticSync());
      return;
    }
    final userId = state.session?.user.id;
    if (session.activeProfile.authUserId == userId &&
        session.activeProfile.isGuest == (userId == null)) {
      if (userId != null) unawaited(_runAutomaticSync());
      return;
    }
    _profileSwitchesInProgress++;
    var switchedSuccessfully = false;
    try {
      final repository = await session.switchToUser(
        authUserId: userId,
        accountDisplayName: state.session?.user.email ?? 'WordMaster hesabı',
      );
      if (!mounted) return;
      setState(() {
        _activeRepository = repository;
        _progressFuture = repository.load();
      });
      switchedSuccessfully = true;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profil değiştirilemedi. Mevcut öğrenme verilerin korundu.'),
          ),
        );
      }
    } finally {
      _profileSwitchesInProgress--;
    }
    if (switchedSuccessfully && userId != null) {
      await _runAutomaticSync();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_runAutomaticSync());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_authSubscription?.cancel());
    _syncRetryTimer?.cancel();
    super.dispose();
  }

  Future<void> _runAutomaticSync() async {
    if (!mounted ||
        _automaticSyncInProgress ||
        _profileSwitchesInProgress > 0 ||
        widget.authRepository?.currentUser == null) {
      return;
    }
    _automaticSyncInProgress = true;
    try {
      await _syncPendingEvents();
    } catch (_) {
      // Keep the local outbox pending. A later resume or sign-in retries it.
    } finally {
      _automaticSyncInProgress = false;
    }
  }

  Future<void> _openVocabularySession(List<StudyWord> words) async {
    final progress = await _activeRepository.load();
    if (!mounted) return;
    final now = DateTime.now();
    final unseenWords = <StudyWord>[];
    var dueCount = 0;
    for (final word in words) {
      // Keep daily planning aligned with the per-meaning IDs used by review
      // sessions; multi-sense entries must not be counted as wholly unseen
      // merely because their parent word ID has no review state.
      final reviewIds = word.senses.isEmpty
          ? <String>[word.id]
          : word.senses.map((sense) => sense.id).toList(growable: false);
      final states = reviewIds
          .map((id) => progress.reviewStates[id])
          .whereType<WordReviewState>()
          .toList(growable: false);
      if (states.isEmpty) unseenWords.add(word);
      dueCount += states.where((state) => state.isDueAt(now)).length;
    }
    final plan = DailyStudyPlan.build(
      dailyGoalMinutes: widget.dailyGoal,
      studiedSeconds: progress.studySecondsFor(DateTime.now()),
      dueReviewCount: dueCount,
      unseenWordCount: unseenWords.length,
      recallRate: WordRecallAnalytics.fromStates(
        progress.reviewStates.values,
      ).recallRate,
    );
    if (plan.newWords == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            unseenWords.isEmpty
                ? 'Bu listedeki tüm kelimeleri daha önce çalıştın. Tekrar bölümünü kullanabilirsin.'
                : 'Günlük çalışma hedefin tamamlandı. Yeni kelimeler yarınki planında.',
          ),
        ),
      );
      return;
    }
    final selectedWords = unseenWords.take(plan.newWords).toList();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VocabularySessionScreen(
          words: selectedWords,
          repository: _activeRepository,
          activityId: 'en_tr_${widget.level.toLowerCase()}_new_${DateTime.now().year}_${DateTime.now().month}_${DateTime.now().day}',
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _progressFuture = _activeRepository.load());
    await _runAutomaticSync();
  }

  Future<void> _openReviewSession(
    List<StudyWord> words,
    LearnerProgress progress,
  ) async {
    final now = DateTime.now();
    // A vocabulary entry may contain several meanings, each tracked with
    // its own review ID. Build the queue from the same IDs used by the
    // vocabulary session so multi-sense words are never silently skipped.
    final reviewIdsByWord = <String, Set<String>>{
      for (final word in words)
        word.id: word.senses.isEmpty
            ? {word.id}
            : word.senses.map((sense) => sense.id).toSet(),
    };
    final availableStates = reviewIdsByWord.values
        .expand((ids) => ids)
        .map((id) => progress.reviewStates[id])
        .whereType<WordReviewState>()
        .toList(growable: false);
    final totalDueInCatalogue =
        availableStates.where((state) => state.isDueAt(now)).length;
    final plannedStates = ReviewQueuePlanner.selectDue(
      states: availableStates,
      now: now,
      limit: 20,
    );
    final dueIds = plannedStates.map((state) => state.wordId).toSet();
    final dueWords = words
        .where((word) =>
            reviewIdsByWord[word.id]!.any(dueIds.contains))
        .toList(growable: false);

    if (dueWords.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Şu anda zamanı gelmiş kelime tekrarı yok.'),
        ),
      );
      return;
    }

    final remainingDue = totalDueInCatalogue - plannedStates.length;
    if (remainingDue > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Bugünkü oturum 20 kelimeyle sınırlandı. $remainingDue kelime sonraki oturumlara kalacak.',
          ),
        ),
      );
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VocabularySessionScreen(
          words: dueWords,
          repository: _activeRepository,
          activityId: 'due_words_${now.year}_${now.month}_${now.day}',
          activityType: LearningActivityType.vocabularyReview,
          reviewIds: dueIds,
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _progressFuture = _activeRepository.load());
  }

  Future<void> _openDifficultWordsSession(List<StudyWord> words) async {
    if (words.isEmpty) return;
    final now = DateTime.now();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VocabularySessionScreen(
          words: words,
          repository: _activeRepository,
          activityId: 'difficult_words_${now.year}_${now.month}_${now.day}',
          activityType: LearningActivityType.vocabularyReview,
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _progressFuture = _activeRepository.load());
    await _runAutomaticSync();
  }

  Future<void> _openVocabularyLibrary(List<StudyWord> words) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VocabularyLibraryScreen(
          words: words,
          repository: _activeRepository,
        ),
      ),
    );
  }

  Future<void> _openGrammarLesson() async {
    try {
      final allLessons = await const GrammarContentRepository().loadLessons();
      final lessons = allLessons
          .where((lesson) => lesson.level == widget.level)
          .toList(growable: false);
      final progress = await _activeRepository.load();
      final completedLessonIds =
          GrammarCurriculumPlanner.completedLessonIdsFromActivityKeys(
        progress.completedActivityKeys,
      );
      final mastery = progress.grammarTopicMasteryAt(DateTime.now());
      final masteryByTopic = {for (final item in mastery) item.topicId: item};
      final levelTopics = GrammarTopicLevelFilter.filter(
        topics: progress.grammarTopicPerformance.values,
        level: widget.level,
      );
      final reviewSchedule = GrammarTopicSchedulePlanner.build(
        topics: levelTopics,
        lastPracticedAt: progress.grammarTopicLastPracticedAt,
        masteryByTopic: masteryByTopic,
        now: DateTime.now(),
        minimumAttempts: 3,
        limit: 8,
      );
      if (!mounted) return;
      if (lessons.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Henüz gramer dersi bulunmuyor.')),
        );
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => GrammarCurriculumScreen(
            level: widget.level,
            lessons: lessons,
            allLessons: allLessons,
            completedLessonIds: completedLessonIds,
            reviewSchedule: reviewSchedule,
            onStartTopicReview: (topicId) {
              final items = GrammarMixedPracticePlanner.buildForTopic(
                lessons: allLessons,
                topicId: topicId,
                level: widget.level,
                limit: 10,
              );
              if (items.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Bu konu için tekrar sorusu bulunamadı.')),
                );
                return;
              }
              Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => GrammarMixedPracticeScreen(
                  level: widget.level,
                  items: items,
                  repository: _activeRepository,
                ),
              ));
            },
            onStartMixedPractice: () {
              final items = GrammarMixedPracticePlanner.build(
                lessons: allLessons,
                completedLessonIds: completedLessonIds,
                level: widget.level,
                limit: 20,
              );
              Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => GrammarMixedPracticeScreen(
                  level: widget.level,
                  items: items,
                  repository: _activeRepository,
                ),
              ));
            },
            onOpenLesson: (lesson) async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => GrammarLessonScreen(
                    lesson: lesson,
                    repository: _activeRepository,
                  ),
                ),
              );
              final latestProgress = await _activeRepository.load();
              return GrammarCurriculumPlanner.completedLessonIdsFromActivityKeys(
                latestProgress.completedActivityKeys,
              );
            },
          ),
        ),
      );
      if (!mounted) return;
      setState(() => _progressFuture = _activeRepository.load());
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gramer müfredatı yüklenemedi.')),
      );
    }
  }

  Future<void> _openReadingLesson() async {
    try {
      final lessons = await const ReadingContentRepository().loadLessons(level: widget.level);
      if (!mounted) return;
      if (lessons.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Henüz okuma dersi bulunmuyor.')),
        );
        return;
      }
      final selected = await showModalBottomSheet<ReadingLesson>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheetContext) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * 0.65,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: Text(
                    'Okuma kütüphanesi',
                    style: Theme.of(sheetContext).textTheme.headlineSmall,
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: lessons.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final lesson = lessons[index];
                      return Card(
                        elevation: 0,
                        child: ListTile(
                          leading: CircleAvatar(child: Text(lesson.level)),
                          title: Text(lesson.title),
                          subtitle: Text('${lesson.questions.length} anlama sorusu'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(sheetContext).pop(lesson),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (selected == null || !mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ReadingLessonScreen(
            lesson: selected,
            repository: _activeRepository,
          ),
        ),
      );
      if (!mounted) return;
      setState(() => _progressFuture = _activeRepository.load());
      await _runAutomaticSync();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Okuma dersi yüklenemedi.')),
      );
    }
  }


  Future<void> _openListeningPractice() async {
    try {
      final exercises = await ListeningContentRepository().loadExercises(level: widget.level);
      if (!mounted) return;
      if (exercises.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bu seviyede doğrulanmış dinleme içeriği bulunmuyor.')),
        );
        return;
      }
      final selected = await showModalBottomSheet<ListeningExercise>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheetContext) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * 0.65,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: Text('Dinleme kütüphanesi',
                      style: Theme.of(sheetContext).textTheme.headlineSmall),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: exercises.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final exercise = exercises[index];
                      return Card(
                        elevation: 0,
                        child: ListTile(
                          leading: CircleAvatar(child: Text(exercise.level)),
                          title: Text(exercise.title),
                          subtitle: Text('${exercise.questions.length} anlama sorusu • ${exercise.durationSeconds} sn'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(sheetContext).pop(exercise),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (selected == null || !mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ListeningPracticeScreen(
            exercise: selected,
            repository: _activeRepository,
          ),
        ),
      );
      if (!mounted) return;
      setState(() => _progressFuture = _activeRepository.load());
      await _runAutomaticSync();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dinleme içeriği yüklenemedi.')),
      );
    }
  }

  Future<void> _openWritingPractice() async {
    try {
      final tasks = await const WritingContentRepository().loadTasks(level: widget.level);
      if (!mounted) return;
      if (tasks.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bu seviyede yazma görevi bulunmuyor.')),
        );
        return;
      }
      final selected = await showModalBottomSheet<WritingTask>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheetContext) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * 0.65,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: Text('Yazma görevleri', style: Theme.of(sheetContext).textTheme.headlineSmall),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: tasks.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final task = tasks[index];
                      return Card(
                        elevation: 0,
                        child: ListTile(
                          leading: CircleAvatar(child: Text(task.level)),
                          title: Text(task.title),
                          subtitle: Text('Hedef: ${task.minimumWords}–${task.maximumWords} kelime'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(sheetContext).pop(task),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (selected == null || !mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => WritingPracticeScreen(task: selected, repository: _activeRepository),
        ),
      );
      if (!mounted) return;
      setState(() => _progressFuture = _activeRepository.load());
      await _runAutomaticSync();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Yazma görevleri yüklenemedi.')),
      );
    }
  }

  Future<void> _openSpeakingPractice() async {
    try {
      final prompts = await const SpeakingContentRepository().loadPrompts(level: widget.level);
      if (!mounted) return;
      if (prompts.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Henüz konuşma konusu bulunmuyor.')),
        );
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SpeakingPracticeScreen(
            prompts: prompts,
            repository: _activeRepository,
          ),
        ),
      );
      if (!mounted) return;
      setState(() => _progressFuture = _activeRepository.load());
      await _runAutomaticSync();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Konuşma konuları yüklenemedi.')),
      );
    }
  }

  Widget _progressCard(AsyncSnapshot<LearnerProgress> snapshot, int dueCount, List<StudyWord> words) {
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
                    setState(() => _progressFuture = _activeRepository.load());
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
    final todayStudySeconds = progress.studySecondsFor(DateTime.now());
    final dailyTargetSeconds = widget.dailyGoal * 60;
    final dailyGoalProgress = dailyTargetSeconds == 0
        ? 0.0
        : (todayStudySeconds / dailyTargetSeconds).clamp(0.0, 1.0).toDouble();
    final studiedMinutes = todayStudySeconds ~/ 60;
    final remainingMinutes = ((dailyTargetSeconds - todayStudySeconds).clamp(0, dailyTargetSeconds) / 60).ceil();
    final todayStats = progress.statsFor(DateTime.now());
    final weekDays = List.generate(
      7,
      (index) => DateTime.now().subtract(Duration(days: 6 - index)),
    );
    final weekSeconds = weekDays
        .map(progress.studySecondsFor)
        .fold<int>(60, (maximum, seconds) => seconds > maximum ? seconds : maximum);
    final weekMinutes = weekDays
        .map(progress.studySecondsFor)
        .fold<int>(0, (total, seconds) => total + seconds) ~/ 60;
    final weeklyReport = WeeklyLearningReport.fromDailyTotals(
      studySeconds: weekDays.map(progress.studySecondsFor),
      wordsReviewed: weekDays.map(
        (day) => progress.statsFor(day).vocabularyWordsReviewed,
      ),
    );
    final weeklySummary = WeeklyLearningSummary.fromProgress(
      progress,
      endDate: DateTime.now(),
    );
    final grammarAccuracy = todayStats.grammarAccuracy;
    final recallAnalytics =
        WordRecallAnalytics.fromStates(progress.reviewStates.values);
    final lifetimeGrammarAttempts = progress.dailyLearningStats.values
        .fold<int>(0, (total, stats) => total + stats.grammarQuestionsAnswered);
    final lifetimeGrammarCorrect = progress.dailyLearningStats.values
        .fold<int>(0, (total, stats) => total + stats.grammarCorrectAnswers);
    final learningProfile = LearningProfileReport.build(
      vocabularyAttempts: recallAnalytics.totalRatings,
      vocabularyCorrect: recallAnalytics.correctRatings,
      grammarAttempts: lifetimeGrammarAttempts,
      grammarCorrect: lifetimeGrammarCorrect,
    );
    final grammarTopicTotals = <String, GrammarTopicPerformance>{};
    for (final dailyStats in progress.dailyLearningStats.values) {
      for (final entry in dailyStats.grammarTopicStats.entries) {
        final previous = grammarTopicTotals[entry.key];
        grammarTopicTotals[entry.key] = GrammarTopicPerformance(
          topicId: entry.key,
          attempts: (previous?.attempts ?? 0) + entry.value.attempts,
          correct: (previous?.correct ?? 0) + entry.value.correct,
        );
      }
    }
    final grammarMasteries =
        progress.grammarTopicMasteryAt(DateTime.now());
    final levelGrammarTopics = GrammarTopicLevelFilter.filter(
      topics: grammarTopicTotals.values,
      level: widget.level,
    );
    final levelGrammarTopicIds = levelGrammarTopics
        .map((topic) => topic.topicId)
        .toSet();
    final levelGrammarMasteries = grammarMasteries
        .where((mastery) => levelGrammarTopicIds.contains(mastery.topicId))
        .toList(growable: false);
    final grammarMasteryRoute = GrammarMasteryRoutePlanner.build(
      topics: levelGrammarTopics,
      masteries: levelGrammarMasteries,
      limit: 5,
    );
    final grammarRecommendations = grammarMasteryRoute
        .map((item) => GrammarPracticeRecommendation(
              topicId: item.topicId,
              accuracy: item.accuracy,
              attempts: item.attempts,
              priority: ((1 - item.accuracy) * 100).round(),
            ))
        .toList(growable: false);
    final grammarLastPracticed = <String, DateTime>{};
    for (final entry in progress.dailyLearningStats.entries) {
      final date = DateTime.tryParse(entry.key);
      if (date == null) continue;
      for (final topicId in entry.value.grammarTopicStats.keys) {
        final previous = grammarLastPracticed[topicId];
        if (previous == null || date.isAfter(previous)) {
          grammarLastPracticed[topicId] = date;
        }
      }
    }
    final grammarMasteryByTopic = {
      for (final mastery in grammarMasteries) mastery.topicId: mastery,
    };
    final grammarSchedules = GrammarTopicSchedulePlanner.build(
      topics: levelGrammarTopics,
      lastPracticedAt: grammarLastPracticed,
      masteryByTopic: grammarMasteryByTopic,
      now: DateTime.now(),
      limit: 5,
    );
    final reviewedWordIds = progress.reviewStates.keys.toSet();
    final unseenWordCount = words.where((word) {
      return !reviewedWordIds.contains(word.id) &&
          !word.senses.any((sense) => reviewedWordIds.contains(sense.id));
    }).length;
    final dailyStudyRoute = AdaptiveStudyRoutePlanner.build(
      remainingMinutes: remainingMinutes,
      dueReviewCount: dueCount,
      unseenWordCount: unseenWordCount,
      grammarRecommendations: grammarRecommendations,
    );
    final priorityStates = WordPracticePlanner.select(
      states: progress.reviewStates.values,
      limit: 5,
    );
    final wordsById = {for (final word in words) word.id: word};
    final priorityWords = priorityStates
        .map((state) => wordsById[state.wordId])
        .whereType<StudyWord>()
        .toList(growable: false);
    final recentHistory = WordLearningHistoryPlanner.latest(
      states: progress.reviewStates.values,
      limit: 5,
    );
    final historyWords = recentHistory
        .map((state) => wordsById[state.wordId])
        .whereType<StudyWord>()
        .toList(growable: false);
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
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Günlük çalışma hedefi',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  '$studiedMinutes / ${widget.dailyGoal} dk',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: dailyGoalProgress,
                minHeight: 9,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              dailyGoalProgress >= 1
                  ? 'Günlük hedef tamamlandı!'
                  : 'Hedefe ulaşmak için $remainingMinutes dakika daha çalış.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const Divider(height: 28),
            const Text(
              'Bugünkü öğrenme istatistikleri',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _AnalyticsMetric(
                    label: 'Tekrar edilen kelime',
                    value: '${todayStats.vocabularyWordsReviewed}',
                    icon: Icons.menu_book_outlined,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _AnalyticsMetric(
                    label: 'Gramer doğruluğu',
                    value: todayStats.grammarQuestionsAnswered == 0
                        ? '—'
                        : '${(grammarAccuracy * 100).round()}%',
                    icon: Icons.fact_check_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Text(
              'Kelime hatırlama analizi',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _AnalyticsMetric(
                    label: 'Öz değerlendirme',
                    value: recallAnalytics.recallRate == null
                        ? '—'
                        : '${(recallAnalytics.recallRate! * 100).round()}%',
                    icon: Icons.psychology_outlined,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _AnalyticsMetric(
                    label: 'Ek tekrar gereken',
                    value: '${recallAnalytics.wordsNeedingPractice}',
                    icon: Icons.replay_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              recallAnalytics.totalRatings == 0
                  ? 'Kelime tekrarlarını tamamladıkça hatırlama verilerin burada oluşacak.'
                  : '${recallAnalytics.wordsTracked} kelimede ${recallAnalytics.totalRatings} değerlendirme. Bu oran kendi cevaplarına dayanır; bilimsel bir hafıza testi değildir.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 18),
            const Text(
              'Öğrenme alanların',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            ...learningProfile.metrics
                .where((metric) =>
                    metric.domain == LearningDomain.vocabulary ||
                    metric.domain == LearningDomain.grammar)
                .map((metric) {
              final label = metric.domain == LearningDomain.vocabulary
                  ? 'Kelime'
                  : 'Gramer';
              final accuracy = metric.accuracy;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      accuracy == null
                          ? 'Henüz yeterli veri yok'
                          : '${(accuracy * 100).round()}%  •  ${metric.attempts} soru',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              );
            }),
            Text(
              learningProfile.recommendedFocus == null
                  ? 'Öncelik önerisi için en az 5 değerlendirme gereken alanlarda veri birikmeli.'
                  : 'Şu an daha fazla pratik önerilen alan: ${learningProfile.recommendedFocus!.domain == LearningDomain.vocabulary ? 'Kelime' : 'Gramer'}.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (dailyStudyRoute.steps.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Text(
                'Bugünkü kişisel çalışma rotan',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                dailyStudyRoute.focus,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              ...dailyStudyRoute.steps.map((step) {
                final grammarStep =
                    step.activity == StudyRouteActivity.grammarPractice;
                final topicId = grammarRecommendations.isEmpty
                    ? null
                    : grammarRecommendations.first.topicId;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        grammarStep
                            ? Icons.menu_book_outlined
                            : step.activity == StudyRouteActivity.vocabularyReview
                                ? Icons.replay_rounded
                                : Icons.auto_stories_outlined,
                        size: 19,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${step.title} • ${step.minutes} dk',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${step.targetCount > 0 ? step.targetCount : 'Serbest'} görev • ${step.reason}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            if (grammarStep && topicId != null)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton(
                                  onPressed: () => _openGrammarTopic(topicId),
                                  child: const Text('Bu gramer konusunu çalış'),
                                ),
                              ),
                            if (step.activity ==
                                StudyRouteActivity.vocabularyReview)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton(
                                  onPressed: () =>
                                      _openReviewSession(words, progress),
                                  child: const Text('Zamanı gelen kelimeleri tekrarla'),
                                ),
                              ),
                            if (step.activity ==
                                StudyRouteActivity.vocabularyNew)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton(
                                  onPressed: () => _openVocabularySession(words),
                                  child: const Text('Yeni kelime oturumunu başlat'),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
            if (grammarTopicTotals.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text(
                'Gramer konu analizi',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              if (grammarRecommendations.isEmpty)
                Text(
                  'Konu önerisi için her başlıkta en az 5 cevap gerekiyor.',
                  style: Theme.of(context).textTheme.bodySmall,
                )
              else
                ...grammarRecommendations.map((item) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Expanded(child: Text(item.topicId)),
                          Text(
                            '${(item.accuracy * 100).round()}%  •  ${item.attempts} soru',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    )),
              const SizedBox(height: 12),
              const Text(
                'Tekrar takvimi',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              ...grammarSchedules.map((item) {
                final reviewDate = item.nextReviewAt;
                final dateLabel =
                    '${reviewDate.day.toString().padLeft(2, '0')}/${reviewDate.month.toString().padLeft(2, '0')}/${reviewDate.year}';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(item.topicId.replaceAll('-', ' ')),
                      ),
                      Text(
                        item.isDue ? 'Tekrar zamanı' : dateLabel,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontWeight: item.isDue
                                  ? FontWeight.w700
                                  : FontWeight.normal,
                              color: item.isDue
                                  ? Theme.of(context).colorScheme.primary
                                  : null,
                            ),
                      ),
                    ],
                  ),
                );
              }),
              Text(
                'Aralıklar cevap başarısına göre belirlenen basit bir planlama kuralıdır; bilimsel olarak kalibre edilmiş bir hafıza modeli değildir.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (historyWords.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Text(
                'Son çalışılan kelimeler',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              ...recentHistory.map((state) {
                final word = wordsById[state.wordId];
                if (word == null) return const SizedBox.shrink();
                final assessment =
                    WordDifficultyAssessment.fromState(state);
                final reviewedAt = state.lastReviewedAt!.toLocal();
                final dateLabel =
                    '${reviewedAt.day.toString().padLeft(2, '0')}.${reviewedAt.month.toString().padLeft(2, '0')}.${reviewedAt.year}';
                final difficultyLabel = switch (assessment.level) {
                  WordDifficultyLevel.newWord => 'Yeni',
                  WordDifficultyLevel.easy => 'Kolay',
                  WordDifficultyLevel.medium => 'Orta',
                  WordDifficultyLevel.hard => 'Zor',
                };
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Icons.history),
                  title: Text(word.word),
                  subtitle: Text('${word.translation} • Son çalışma: $dateLabel'),
                  trailing: Text(
                    difficultyLabel,
                    style: TextStyle(
                      color: assessment.level == WordDifficultyLevel.hard
                          ? Theme.of(context).colorScheme.error
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              }),
              Text(
                'Bu liste son değerlendirmelerine göre sıralanır; tüm geçmiş oturumların ayrıntılı dökümü değildir.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (priorityWords.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text(
                'Özel tekrar listen',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              ...priorityWords.map((word) {
                final state = progress.reviewStates[word.id]!;
                final assessment =
                    WordDifficultyAssessment.fromState(state);
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Icons.flag_outlined),
                  title: Text(word.word),
                  subtitle: Text(
                    '${word.translation} • ${state.againCount} tekrar hatası',
                  ),
                  trailing: Text(
                    '${assessment.score}/100',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              }),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () =>
                      _openDifficultWordsSession(priorityWords),
                  icon: const Icon(Icons.center_focus_strong),
                  label: const Text('Zor kelimeleri çalış'),
                ),
              ),
              Text(
                'Liste, en az 3 değerlendirmesi ve en az 2 tekrar hatası olan kelimelerden oluşturulur.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Son 7 gün',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  '$weekMinutes dk toplam',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _AnalyticsMetric(
                    label: 'Aktif gün',
                    value: '${weeklyReport.activeDays}/7',
                    icon: Icons.calendar_today_outlined,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _AnalyticsMetric(
                    label: 'Tekrar edilen kelime',
                    value: '${weeklyReport.totalWordsReviewed}',
                    icon: Icons.menu_book_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _AnalyticsMetric(
                    label: 'Doğru kelime yanıtı',
                    value: '${weeklySummary.vocabularyKnown}',
                    icon: Icons.check_circle_outline,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _AnalyticsMetric(
                    label: 'Gramer doğruluğu',
                    value: weeklySummary.grammarQuestionsAnswered == 0
                        ? '—'
                        : '${(weeklySummary.grammarAccuracy * 100).round()}%',
                    icon: Icons.fact_check_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Aktif gün başına ortalama ${weeklyReport.averageSecondsPerActiveDay ~/ 60} dakika çalışma.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 104,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: weekDays.map((day) {
                  final seconds = progress.studySecondsFor(day);
                  final barHeight = seconds == 0
                      ? 4.0
                      : (72 * seconds / weekSeconds).clamp(4.0, 72.0).toDouble();
                  const dayLabels = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
                  return Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          seconds == 0 ? '' : '${(seconds / 60).ceil()}',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        const SizedBox(height: 4),
                        // Shrinks when large text leaves less room.
                        Flexible(
                          child: Container(
                            height: barHeight,
                            width: 17,
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          dayLabels[day.weekday - 1],
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openGrammarTopic(String topicId) async {
    try {
      final lessons = await const GrammarContentRepository().loadLessons(level: widget.level);
      final progress = await _activeRepository.load();
      final completedLessonIds =
          GrammarCurriculumPlanner.completedLessonIdsFromActivityKeys(
        progress.completedActivityKeys,
      );
      if (!mounted) return;
      final matches = lessons.where((lesson) => lesson.id == topicId);
      if (matches.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bu gramer konusu şu anda ders kataloğunda bulunamadı.'),
          ),
        );
        return;
      }
      if (!GrammarCurriculumPlanner.isUnlocked(
        lesson: matches.first,
        completedLessonIds: completedLessonIds,
      )) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bu konuya geçmeden önce ön koşul derslerini tamamla.')),
        );
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => GrammarLessonScreen(
            lesson: matches.first,
            repository: _activeRepository,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gramer dersi yüklenemedi. Daha sonra tekrar dene.'),
        ),
      );
    }
  }

  Future<void> _openLearningStatistics() async {
    final progress = await _activeRepository.load();
    final availableGrammarLessons =
        await const GrammarContentRepository().loadLessons(level: widget.level);
    if (!mounted) return;
    final availableGrammarTopicIds =
        availableGrammarLessons.map((lesson) => lesson.id).toSet();
    final grammarMasteries = progress.grammarTopicMasteryAt(DateTime.now());
    final reportDate = DateTime.now();
    final summary = WeeklyLearningSummary.fromProgress(
      progress,
      endDate: reportDate,
    );
    final previousWeekSummary = WeeklyLearningSummary.fromProgress(
      progress,
      endDate: reportDate.subtract(const Duration(days: 7)),
    );
    final savedSettings = await widget.settingsRepository?.load();
    final weeklyGoalMinutes =
        savedSettings?.weeklyGoalMinutes ?? widget.dailyGoal * 7;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LearningStatisticsScreen(
          summary: summary,
          previousWeekSummary: previousWeekSummary,
          level: widget.level,
          readingSkills: progress.readingSkillPerformance.values
              .toList(growable: false),
          listeningSkills: progress.listeningSkillPerformance.values
              .toList(growable: false),
          dailyLearningStats: progress.dailyLearningStats,
          weeklyGoalMinutes: weeklyGoalMinutes,
          grammarTopics: progress.grammarTopicPerformance.values
              .where((topic) => availableGrammarTopicIds.contains(topic.topicId))
              .toList(growable: false),
          grammarMasteries: grammarMasteries,
          grammarLastPracticedAt: Map.fromEntries(
            progress.grammarTopicLastPracticedAt.entries.where(
              (entry) => availableGrammarTopicIds.contains(entry.key),
            ),
          ),
          onOpenGrammarTopic: (topicId) {
            Navigator.of(context).pop();
            unawaited(_openGrammarTopic(topicId));
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('WordMaster'),
        actions: [
          IconButton(
            tooltip: 'Başarılar',
            icon: const Icon(Icons.emoji_events_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    AchievementsScreen(repository: _activeRepository),
              ),
            ),
          ),
        ],
      ),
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
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _openLearningStatistics,
                icon: const Icon(Icons.insights_outlined),
                label: const Text('Detaylı öğrenme raporu'),
              ),
              const SizedBox(height: 12),
              const SizedBox(height: 20),
              FutureBuilder<LearnerProgress>(
                future: _progressFuture,
                builder: (context, progressSnapshot) {
                  final progress = progressSnapshot.data;
                  final now = DateTime.now();
                  var dueCount = 0;
                  var unseenCount = 0;
                  if (progress != null) {
                    for (final word in words) {
                      // Match the meaning-level IDs used by the review queue.
                      final reviewIds = word.senses.isEmpty
                          ? <String>[word.id]
                          : word.senses
                              .map((sense) => sense.id)
                              .toList(growable: false);
                      final states = reviewIds
                          .map((id) => progress.reviewStates[id])
                          .whereType<WordReviewState>()
                          .toList(growable: false);
                      if (states.isEmpty) unseenCount++;
                      dueCount +=
                          states.where((state) => state.isDueAt(now)).length;
                    }
                  }
                  final plan = progress == null
                      ? null
                      : DailyStudyPlan.build(
                          dailyGoalMinutes: widget.dailyGoal,
                          studiedSeconds:
                              progress.studySecondsFor(DateTime.now()),
                          dueReviewCount: dueCount,
                          unseenWordCount: unseenCount,
                          recallRate: WordRecallAnalytics.fromStates(
                            progress.reviewStates.values,
                          ).recallRate,
                        );
                  return Column(
                    children: [
                      _progressCard(progressSnapshot, dueCount, words),
                      if (plan != null) ...[
                        const SizedBox(height: 10),
                        Card(
                          elevation: 0,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  children: [
                                    Icon(Icons.auto_awesome_outlined),
                                    SizedBox(width: 8),
                                    Text(
                                      'Bugünkü çalışma önerin',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  plan.remainingMinutes == 0
                                      ? 'Günlük hedefini tamamladın. İstersen serbest tekrar yapabilirsin.'
                                      : 'Kalan ${plan.remainingMinutes} dakika için önerilen plan:',
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    const Icon(Icons.replay_rounded, size: 19),
                                    const SizedBox(width: 8),
                                    Expanded(child: Text('Tekrar: ${plan.reviewWords} anlam')),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(Icons.fiber_new_outlined, size: 19),
                                    const SizedBox(width: 8),
                                    Expanded(child: Text('Yeni kelime: ${plan.newWords}')),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Öneri günlük hedefin ve son kelime cevaplarına göre ayarlanır. Hatırlama oranı düşükse yeni kelime sayısı azaltılır; bu bir öğrenme tahminidir, istediğin zaman farklı çalışabilirsin.',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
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
                      Text(
                        '${widget.level} kelime havuzu',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text('Günlük planına göre önerilen yeni kelimeler.'),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => _openVocabularySession(words),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Günlük plana göre yeni kelimeleri öğren'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.search_rounded),
                          SizedBox(width: 9),
                          Text(
                            'Kelime kütüphanesi',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text('Kelimeleri ara, kategorilere göre filtrele ve farklı anlamlarını incele.'),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => _openVocabularyLibrary(words),
                          icon: const Icon(Icons.manage_search),
                          label: const Text('Kelimeleri keşfet'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.auto_awesome_rounded),
                          SizedBox(width: 9),
                          Text(
                            'AI İngilizce koçu',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(widget.authRepository == null
                          ? 'AI koçu bölümü hazır; güvenli sunucu bağlantısı tamamlandığında gerçek yanıtlar açılacak.'
                          : 'Kelime açıklaması, doğal örnekler ve seviyene uygun mini alıştırmalar.'),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.tonalIcon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => widget.authRepository == null
                                  ? const AiTutorSetupScreen()
                                  : AiTutorScreen(
                                      client: Supabase.instance.client,
                                    ),
                            ),
                          ),
                          icon: const Icon(Icons.auto_awesome),
                          label: const Text('AI koçunu aç'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (_availableModuleIds.contains('grammar')) Card(
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.menu_book_rounded),
                          SizedBox(width: 9),
                          Text(
                            'Gramer çalışması',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('${widget.level} • Seviyene uygun konu anlatımı ve alıştırmalar'),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _openGrammarLesson,
                          icon: const Icon(Icons.play_circle_outline),
                          label: const Text('Gramer dersine başla'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              if (_availableModuleIds.contains('listening')) ...[
                const SizedBox(height: 12),
                Card(
                  elevation: 0,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.headphones_outlined),
                            SizedBox(width: 9),
                            Text('Dinleme çalışması',
                                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text('Doğal konuşmaları dinle, anlama sorularını çöz ve yanlışlarını tekrar et.'),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _openListeningPractice,
                            icon: const Icon(Icons.play_circle_outline),
                            label: const Text('Dinleme dersini aç'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (_availableModuleIds.contains('reading')) ...[
                const SizedBox(height: 12),
                Card(
                  elevation: 0,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.chrome_reader_mode_outlined),
                          SizedBox(width: 9),
                          Text(
                            'Okuma çalışması',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                        const SizedBox(height: 6),
                        const Text(
                          'Kısa metinleri oku, anlama sorularını çöz ve ilerlemeni kaydet.',
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _openReadingLesson,
                            icon: const Icon(Icons.menu_book_outlined),
                            label: const Text('Okuma dersini aç'),
                          ),
                        ),
                        Text(
                          '${widget.level} pilot içeriği • Yayın öncesi editoryal inceleme gerekli',
                          style: TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (_availableModuleIds.contains('speaking')) ...[
                Card(
                  elevation: 0,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.record_voice_over_outlined),
                          SizedBox(width: 9),
                          Text(
                            'Konuşma pratiği',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'İngilizce soruları sesli cevapla, günlük konularda akıcılığını geliştir.',
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _openSpeakingPractice,
                          icon: const Icon(Icons.mic_none_outlined),
                          label: const Text('Konuşma çalışmasını başlat'),
                        ),
                      ),
                      Text(
                        '${widget.level} pilot içeriği • Ses kaydı ve otomatik telaffuz puanı yok',
                        style: TextStyle(fontSize: 11),
                      ),
                      ],
                    ),
                  ),
                ),
              ],
              if (_availableModuleIds.contains('writing')) ...[
                Card(
                  elevation: 0,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.edit_note_outlined),
                            SizedBox(width: 9),
                            Text('Yazma çalışması', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text('Rehberli görevlerle İngilizce metin yaz, kelime hedefini takip et ve kendi metnini kontrol et.'),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _openWritingPractice,
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Yazma görevlerini aç'),
                          ),
                        ),
                        Text('${widget.level} • Otomatik puanlama yok; öz değerlendirme kontrol listesi var',
                            style: const TextStyle(fontSize: 11)),
                      ],
                    ),
                  ),
                ),
              ],
              if (widget.settingsRepository != null) ...[
                const SizedBox(height: 12),
                Card(
                  elevation: 0,
                  child: ListTile(
                    leading: const Icon(Icons.tune_rounded),
                    title: const Text('Öğrenme ayarları'),
                    subtitle: const Text('Seviye, günlük ve haftalık çalışma hedefleri'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openLearningSettings,
                  ),
                ),
              ],
              if (widget.authRepository != null) ...[
                const SizedBox(height: 12),
                Card(
                  elevation: 0,
                  child: ListTile(
                    leading: const Icon(Icons.cloud_sync_outlined),
                    title: const Text('Hesap ve bulut'),
                    subtitle: const Text('Hesap oluştur veya giriş yap'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => AccountScreen(
                            repository: widget.authRepository!,
                            syncPendingEvents: _syncPendingEvents,
                            previewGuestProgress: _previewGuestProgress,
                            importGuestProgress: _importGuestProgress,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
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

