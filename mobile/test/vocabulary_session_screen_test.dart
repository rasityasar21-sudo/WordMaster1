import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wordmaster/features/learning/presentation/vocabulary_session_screen.dart';
import 'package:wordmaster/models/study_content.dart';
import 'package:wordmaster/progress_repository.dart';
import 'support/tall_view.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('shows a safe empty state when no words are supplied',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: VocabularySessionScreen(
          words: const [],
          repository: InMemoryProgressRepository(),
          activityId: 'empty-session',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bu oturumda gösterilecek kelime yok.'), findsOneWidget);
    expect(find.text('Geri dön'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('review session includes only the due meaning of a word',
      (tester) async {
    const word = StudyWord(
      id: 'bank',
      word: 'bank',
      meaning: 'A place beside a river',
      example: 'We sat on the bank.',
      translation: 'nehir kıyısı',
      partOfSpeech: 'noun',
      senses: [
        StudyWordSense(
          id: 'bank-river',
          meaning: 'The land beside a river',
          partOfSpeech: 'noun',
          example: 'They walked along the bank.',
          translation: 'nehir kıyısı',
        ),
        StudyWordSense(
          id: 'bank-finance',
          meaning: 'An organization that keeps money',
          partOfSpeech: 'noun',
          example: 'I went to the bank.',
          translation: 'banka',
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: VocabularySessionScreen(
          words: const [word],
          reviewIds: const {'bank-finance'},
          repository: InMemoryProgressRepository(),
          activityId: 'single-sense-review',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('bank'), findsOneWidget);
    await tester.tap(find.text('Anlamını göster'));
    await tester.pumpAndSettle();

    expect(find.textContaining('An organization that keeps money'), findsOneWidget);
    expect(find.textContaining('The land beside a river'), findsNothing);
  });

  testWidgets('completion summary reports reviewed items and answer rate',
      (tester) async {
    useTallView(tester);
    const word = StudyWord(
      id: 'hello',
      word: 'hello',
      meaning: 'A greeting',
      example: 'Hello, how are you?',
      translation: 'merhaba',
      partOfSpeech: 'interjection',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: VocabularySessionScreen(
          words: const [word],
          repository: InMemoryProgressRepository(),
          activityId: 'completion-summary-test',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Anlamını göster'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hatırladım'));
    await tester.pumpAndSettle();

    expect(find.text('Harika, oturumu tamamladın!'), findsOneWidget);
    expect(find.text('1 kelime ve 1 anlamı gözden geçirdin.'), findsOneWidget);
    expect(find.text('Doğru yanıt oranı: 100%'), findsOneWidget);
    expect(find.textContaining('Çalışma süresi:'), findsOneWidget);
    expect(find.text('Ana ekrana dön'), findsOneWidget);
  });

  testWidgets('can retry only meanings marked for another review',
      (tester) async {
    useTallView(tester);
    const word = StudyWord(
      id: 'bank',
      word: 'bank',
      meaning: 'A financial institution',
      example: 'I went to the bank.',
      translation: 'banka',
      partOfSpeech: 'noun',
      senses: [
        StudyWordSense(
          id: 'bank-finance',
          meaning: 'An organization that keeps money',
          partOfSpeech: 'noun',
          example: 'I went to the bank.',
          translation: 'banka',
        ),
        StudyWordSense(
          id: 'bank-river',
          meaning: 'The land beside a river',
          partOfSpeech: 'noun',
          example: 'They sat on the river bank.',
          translation: 'nehir kıyısı',
        ),
      ],
    );
    final repository = InMemoryProgressRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: VocabularySessionScreen(
          words: const [word],
          repository: repository,
          activityId: 'focused-retry-test',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Anlamını göster'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tekrar etmeliyim'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Anlamını göster'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hatırladım'));
    await tester.pumpAndSettle();

    expect(find.text('Yeniden çalışılacak anlamlar'), findsOneWidget);
    expect(find.textContaining('An organization that keeps money'), findsOneWidget);
    expect(find.textContaining('The land beside a river'), findsNothing);
    expect(find.text('Yanlışları yeniden çalış'), findsOneWidget);

    await tester.tap(find.text('Yanlışları yeniden çalış'));
    await tester.pumpAndSettle();
    expect(find.text('bank'), findsOneWidget);

    await tester.tap(find.text('Anlamını göster'));
    await tester.pumpAndSettle();
    expect(find.textContaining('An organization that keeps money'), findsOneWidget);
    expect(find.textContaining('The land beside a river'), findsNothing);

    await tester.tap(find.text('Hatırladım'));
    await tester.pumpAndSettle();
    expect(
      find.text('Bu ders için bugünkü XP ödülünü daha önce aldın.'),
      findsOneWidget,
    );
    expect((await repository.load()).totalXp, 20);
  });


  testWidgets('restores the next word after reopening a session',
      (tester) async {
    useTallView(tester);
    const words = [
      StudyWord(
        id: 'first',
        word: 'first',
        meaning: 'number one',
        example: 'The first day.',
        translation: 'birinci',
        partOfSpeech: 'adjective',
      ),
      StudyWord(
        id: 'second',
        word: 'second',
        meaning: 'number two',
        example: 'The second day.',
        translation: 'ikinci',
        partOfSpeech: 'adjective',
      ),
    ];
    final repository = InMemoryProgressRepository();

    await tester.pumpWidget(MaterialApp(
      home: VocabularySessionScreen(
        words: words,
        repository: repository,
        activityId: 'restore-vocabulary-session',
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Anlamını göster'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hatırladım'));
    await tester.pumpAndSettle();
    expect(find.text('second'), findsOneWidget);

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pumpAndSettle();
    await tester.pumpWidget(MaterialApp(
      home: VocabularySessionScreen(
        words: words,
        repository: repository,
        activityId: 'restore-vocabulary-session',
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('İÇERİK 2 / 2'), findsOneWidget);
    expect(find.text('second'), findsOneWidget);
  });

}
