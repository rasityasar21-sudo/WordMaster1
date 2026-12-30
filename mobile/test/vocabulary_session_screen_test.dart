import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/features/learning/presentation/vocabulary_session_screen.dart';
import 'package:wordmaster/models/study_content.dart';
import 'package:wordmaster/progress_repository.dart';

void main() {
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
    await tester.tap(find.text('Anlamı göster'));
    await tester.pumpAndSettle();

    expect(find.text('An organization that keeps money'), findsOneWidget);
    expect(find.text('The land beside a river'), findsNothing);
  });
}
