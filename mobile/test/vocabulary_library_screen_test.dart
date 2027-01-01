import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wordmaster/features/vocabulary/presentation/vocabulary_library_screen.dart';
import 'package:wordmaster/learning_engine.dart';
import 'package:wordmaster/models/study_content.dart';
import 'package:wordmaster/progress_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const words = [
    StudyWord(
      id: 'apple',
      word: 'apple',
      meaning: 'elma',
      example: 'I eat an apple.',
      translation: 'Bir elma yerim.',
      partOfSpeech: 'noun',
      category: 'food_drink',
      countability: 'countable',
      pluralForm: 'apples',
    ),
    StudyWord(
      id: 'house',
      word: 'house',
      meaning: 'ev',
      example: 'This is my house.',
      translation: 'Bu benim evim.',
      partOfSpeech: 'noun',
      category: 'home',
    ),
    StudyWord(
      id: 'run',
      word: 'run',
      meaning: 'koşmak',
      example: 'I run every morning.',
      translation: 'Her sabah koşarım.',
      partOfSpeech: 'verb',
      category: 'daily_actions',
      verbForms: {
        'thirdPersonSingular': 'runs',
        'pastSimple': 'ran',
        'pastParticiple': 'run',
      },
    ),
  ];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('word details display noun and verb forms', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: VocabularyLibraryScreen(
          words: words,
          repository: InMemoryProgressRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('apple').first);
    await tester.pumpAndSettle();
    expect(find.text('Sayılabilen isim'), findsOneWidget);
    expect(find.text('Çoğul: apples'), findsOneWidget);
    Navigator.of(tester.element(find.text('apple').first)).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('run').first);
    await tester.pumpAndSettle();
    expect(find.text('He / She / It: runs'), findsOneWidget);
    expect(find.text('Past Simple: ran'), findsOneWidget);
    expect(find.text('Past Participle: run'), findsOneWidget);
  });

  testWidgets('learner can filter vocabulary by part of speech',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: VocabularyLibraryScreen(
          words: words,
          repository: InMemoryProgressRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('apple'), findsOneWidget);
    expect(find.text('run'), findsOneWidget);
    await tester.tap(find.text('Fiil'));
    await tester.pumpAndSettle();

    expect(find.text('run'), findsOneWidget);
    expect(find.text('apple'), findsNothing);
    expect(find.text('house'), findsNothing);
    expect(find.text('1 kelime'), findsOneWidget);
  });

  testWidgets('search matches plural nouns and verb forms', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: VocabularyLibraryScreen(
          words: words,
          repository: InMemoryProgressRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'apples');
    await tester.pumpAndSettle();
    expect(find.text('apple'), findsOneWidget);
    expect(find.text('house'), findsNothing);
    expect(find.text('run'), findsNothing);

    await tester.enterText(find.byType(TextField), 'ran');
    await tester.pumpAndSettle();
    expect(find.text('run'), findsOneWidget);
    expect(find.text('apple'), findsNothing);
    expect(find.text('house'), findsNothing);
  });

  testWidgets('learning summary shows mastery distribution', (tester) async {
    final repository = InMemoryProgressRepository();
    await repository.saveWordReview(
      const WordReviewState(
        wordId: 'apple',
        correctCount: 8,
        repetitions: 8,
      ),
    );
    await repository.saveWordReview(
      const WordReviewState(
        wordId: 'house',
        correctCount: 1,
        againCount: 3,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: VocabularyLibraryScreen(
          words: words,
          repository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Ustalık dağılımı'),
      280,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Ustalık dağılımı'), findsOneWidget);
    // These assertions target the summary card. The filter chips live in a
    // lazily built horizontal list and are not guaranteed to be mounted yet.
    expect(find.text('Öğrenildi'), findsOneWidget);
    expect(find.text('Pratik gerekli'), findsOneWidget);
    expect(find.text('Tanıdık'), findsOneWidget);
    expect(find.text('Gelişiyor'), findsOneWidget);
  });

  testWidgets('learner can filter by mastery level', (tester) async {
    final repository = InMemoryProgressRepository();
    await repository.saveWordReview(
      WordReviewState(
        wordId: 'apple',
        correctCount: 8,
        repetitions: 8,
        dueAt: DateTime.now().add(const Duration(days: 5)),
      ),
    );
    await repository.saveWordReview(
      WordReviewState(
        wordId: 'house',
        correctCount: 1,
        againCount: 3,
        dueAt: DateTime.now().add(const Duration(minutes: 10)),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: VocabularyLibraryScreen(
          words: words,
          repository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final progressFilterList = find.descendant(
      of: find.byType(ListView).last,
      matching: find.byType(Scrollable),
    );
    final masteredChip = find.widgetWithText(ChoiceChip, 'Öğrenildi');
    await tester.dragUntilVisible(
      masteredChip,
      progressFilterList,
      const Offset(-300, 0),
    );
    await tester.tap(masteredChip);
    await tester.pumpAndSettle();
    expect(find.text('apple'), findsOneWidget);
    expect(find.text('house'), findsNothing);
    expect(find.text('1 kelime'), findsOneWidget);

    await tester.tap(find.text('Filtreleri temizle'));
    await tester.pumpAndSettle();
    final practiceChip = find.widgetWithText(ChoiceChip, 'Ek pratik gerekli');
    await tester.dragUntilVisible(
      practiceChip,
      progressFilterList,
      const Offset(-300, 0),
    );
    await tester.tap(practiceChip);
    await tester.pumpAndSettle();
    expect(find.text('house'), findsOneWidget);
    expect(find.text('apple'), findsNothing);
  });

  testWidgets('learner can filter new words separately from reviewed words',
      (tester) async {
    final repository = InMemoryProgressRepository();
    await repository.saveWordReview(
      WordReviewState(
        wordId: 'apple',
        correctCount: 1,
        dueAt: DateTime.now().add(const Duration(days: 1)),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: VocabularyLibraryScreen(
          words: words,
          repository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Yeni'));
    await tester.pumpAndSettle();

    expect(find.text('apple'), findsNothing);
    expect(find.text('house'), findsOneWidget);
    expect(find.text('run'), findsOneWidget);
    expect(find.text('2 kelime'), findsOneWidget);
  });

  testWidgets('learner can favorite a word and filter to favorites',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: VocabularyLibraryScreen(
          words: words,
          repository: InMemoryProgressRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('apple'), findsOneWidget);
    expect(find.text('house'), findsOneWidget);

    await tester.tap(find.byTooltip('Favorilere ekle').first);
    await tester.pumpAndSettle();

    expect(find.byTooltip('Favorilerden çıkar'), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getStringList('wordmaster_vocabulary_favorites_v1'),
        contains('apple'));

    await tester.tap(find.byTooltip('Favorileri göster'));
    await tester.pumpAndSettle();

    expect(find.text('apple'), findsOneWidget);
    expect(find.text('house'), findsNothing);
    expect(find.text('1 kelime'), findsOneWidget);
  });

  testWidgets('favorite study action opens the existing review session',
      (tester) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(
      'wordmaster_vocabulary_favorites_v1',
      ['apple'],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: VocabularyLibraryScreen(
          words: words,
          repository: InMemoryProgressRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Favorilerimle çalış (1)'));
    await tester.pumpAndSettle();

    expect(find.text('Kelime tekrarı'), findsOneWidget);
    expect(find.text('apple'), findsOneWidget);
    expect(find.text('Anlamını göster'), findsOneWidget);
  });

  testWidgets('favorite selection is restored when the library is reopened',
      (tester) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(
      'wordmaster_vocabulary_favorites_v1',
      ['house'],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: VocabularyLibraryScreen(
          words: words,
          repository: InMemoryProgressRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Favorilerden çıkar'), findsOneWidget);
    await tester.tap(find.byTooltip('Favorileri göster'));
    await tester.pumpAndSettle();

    expect(find.text('house'), findsOneWidget);
    expect(find.text('apple'), findsNothing);
  });

  testWidgets('library shows saved review history for a word', (tester) async {
    final repository = InMemoryProgressRepository();
    await repository.saveWordReview(
      WordReviewState(
        wordId: 'apple',
        correctCount: 3,
        againCount: 1,
        lastReviewedAt: DateTime(2026, 12, 29),
        dueAt: DateTime(2026, 12, 30),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: VocabularyLibraryScreen(
          words: words,
          repository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('4 değerlendirme'), findsOneWidget);
    expect(find.textContaining('1 tekrar yanıtı'), findsOneWidget);
    expect(find.textContaining('1 anlam tekrar bekliyor'), findsOneWidget);
    final libraryScrollView = find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Henüz çalışılmadı'),
      280,
      scrollable: libraryScrollView,
    );
    expect(find.text('Henüz çalışılmadı'), findsOneWidget);
  });


  testWidgets('due vocabulary review starts a focused review session',
      (tester) async {
    final repository = InMemoryProgressRepository();
    await repository.saveWordReview(
      WordReviewState(
        wordId: 'apple',
        correctCount: 2,
        againCount: 1,
        lastReviewedAt: DateTime.now().subtract(const Duration(days: 2)),
        dueAt: DateTime.now().subtract(const Duration(minutes: 1)),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: VocabularyLibraryScreen(
          words: words,
          repository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tekrar zamanı gelenleri çalış (1)'), findsOneWidget);
    await tester.tap(find.text('Tekrar zamanı gelenleri çalış (1)'));
    await tester.pumpAndSettle();

    expect(find.text('Kelime tekrarı'), findsOneWidget);
    expect(find.text('apple'), findsOneWidget);
    expect(find.text('house'), findsNothing);
  });


  testWidgets('learning summary reports catalogue recall metrics',
      (tester) async {
    final repository = InMemoryProgressRepository();
    await repository.saveWordReview(
      WordReviewState(
        wordId: 'apple',
        correctCount: 3,
        againCount: 1,
        lastReviewedAt: DateTime.now(),
        dueAt: DateTime.now().add(const Duration(days: 1)),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: VocabularyLibraryScreen(
          words: words,
          repository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Öğrenme özeti'),
      280,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Öğrenme özeti'), findsOneWidget);
    expect(find.text('Bugünkü önerilen rota'), findsOneWidget);
    expect(find.textContaining('Yeni kelimeler'), findsOneWidget);
    expect(find.text('1/3'), findsOneWidget);
    expect(find.text('75%'), findsOneWidget);
    expect(find.text('4 öz değerlendirmeye dayanır; ölçüm, uygulamadaki tekrar yanıtlarından hesaplanır.'), findsOneWidget);
  });


  testWidgets('word details show individual learning performance',
      (tester) async {
    final repository = InMemoryProgressRepository();
    await repository.saveWordReview(
      WordReviewState(
        wordId: 'apple',
        correctCount: 4,
        againCount: 1,
        lastReviewedAt: DateTime(2026, 12, 29),
        dueAt: DateTime(2027, 1, 2),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: VocabularyLibraryScreen(
          words: words,
          repository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('apple').first);
    await tester.pumpAndSettle();

    expect(find.text('Öğrenme performansı'), findsOneWidget);
    expect(find.text('Değerlendirme'), findsOneWidget);
    expect(find.text('Tekrar yanıtı'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.textContaining('Son çalışma: 29.12.2026').last, findsOneWidget);
    expect(find.textContaining('Sonraki tekrar: 02.01.2027'), findsOneWidget);
    expect(find.text('Planlandı'), findsOneWidget);
  });


  testWidgets('library reports mastery independently for each meaning',
      (tester) async {
    final repository = InMemoryProgressRepository();
    const multiSenseWord = StudyWord(
      id: 'break',
      word: 'break',
      meaning: 'kırmak',
      example: 'Do not break it.',
      translation: 'Onu kırma.',
      partOfSpeech: 'verb',
      senses: [
        StudyWordSense(
          id: 'break_verb',
          meaning: 'kırmak',
          partOfSpeech: 'verb',
          example: 'Do not break it.',
          translation: 'Onu kırma.',
        ),
        StudyWordSense(
          id: 'break_pause',
          meaning: 'ara vermek',
          partOfSpeech: 'verb',
          example: 'Let us take a break.',
          translation: 'Bir ara verelim.',
        ),
      ],
    );
    await repository.saveWordReview(
      WordReviewState(
        wordId: 'break_verb',
        correctCount: 8,
        repetitions: 8,
        dueAt: DateTime.now().add(const Duration(days: 5)),
      ),
    );
    await repository.saveWordReview(
      WordReviewState(
        wordId: 'break_pause',
        correctCount: 1,
        againCount: 3,
        dueAt: DateTime.now().add(const Duration(minutes: 10)),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: VocabularyLibraryScreen(
          words: const [multiSenseWord],
          repository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('break').first);
    await tester.pumpAndSettle();

    expect(find.textContaining('Öğrenildi • 100/100'), findsOneWidget);
    expect(find.textContaining('Ek pratik gerekli • 25/100'), findsOneWidget);
    expect(find.text('kırmak'), findsOneWidget);
    expect(find.text('ara vermek'), findsOneWidget);
  });

  testWidgets('due review button ignores saved words outside this catalogue',
      (tester) async {
    final repository = InMemoryProgressRepository();
    await repository.saveWordReview(
      WordReviewState(
        wordId: 'not-in-this-pack',
        correctCount: 1,
        dueAt: DateTime.now().subtract(const Duration(minutes: 1)),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: VocabularyLibraryScreen(
          words: words,
          repository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Tekrar zamanı gelenleri çalış'), findsNothing);
  });

  testWidgets('opens the lexical map from the compact vocabulary tools menu',
      (tester) async {
    const relatedWords = [
      StudyWord(
        id: 'bright',
        word: 'bright',
        meaning: 'parlak',
        example: 'A bright light.',
        translation: 'Parlak bir ışık.',
        partOfSpeech: 'adjective',
        synonyms: ['brilliant'],
      ),
    ];
    await tester.pumpWidget(MaterialApp(
      home: VocabularyLibraryScreen(
        words: relatedWords,
        repository: InMemoryProgressRepository(),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Kelime araçları'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kelime haritası'));
    await tester.pumpAndSettle();

    expect(find.text('Kelime haritası'), findsOneWidget);
    expect(find.text('bright'), findsOneWidget);
  });

  testWidgets('starts adaptive vocabulary review from the tools menu',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: VocabularyLibraryScreen(
        words: words,
        repository: InMemoryProgressRepository(),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Kelime araçları'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Akıllı tekrar oturumu'));
    await tester.pumpAndSettle();

    expect(find.text('Kelime tekrarı'), findsOneWidget);
    expect(find.text('apple'), findsOneWidget);
  });

}
