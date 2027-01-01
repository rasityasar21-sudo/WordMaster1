import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/features/vocabulary/presentation/vocabulary_map_screen.dart';
import 'package:wordmaster/models/study_content.dart';

void main() {
  const words = [
    StudyWord(
      id: 'bright',
      word: 'bright',
      meaning: 'parlak, zeki',
      example: 'A bright light.',
      translation: 'Parlak bir ışık.',
      partOfSpeech: 'adjective',
      synonyms: ['intelligent', 'brilliant'],
      antonyms: ['dim'],
      wordFamily: ['brightly', 'brightness'],
      collocations: ['bright future'],
    ),
    StudyWord(
      id: 'decide',
      word: 'decide',
      meaning: 'karar vermek',
      example: 'I decide now.',
      translation: 'Şimdi karar veriyorum.',
      partOfSpeech: 'verb',
      synonyms: ['determine'],
      collocations: ['make a decision'],
    ),
    StudyWord(
      id: 'empty',
      word: 'empty',
      meaning: 'boş',
      example: 'The room is empty.',
      translation: 'Oda boş.',
      partOfSpeech: 'adjective',
    ),
  ];

  testWidgets('shows curated relationships grouped by type', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: VocabularyMapScreen(words: words),
    ));

    expect(find.text('Kelime haritası'), findsOneWidget);
    expect(find.text('2 kelime • 8 bağlantı'), findsOneWidget);
    expect(find.text('bright'), findsOneWidget);
    expect(find.text('decide'), findsOneWidget);
    expect(find.text('empty'), findsNothing);

    await tester.tap(find.text('bright'));
    await tester.pumpAndSettle();

    expect(find.text('Eş anlamlı'), findsNWidgets(2));
    expect(find.text('Zıt anlamlı'), findsNWidgets(2));
    expect(find.text('Kelime ailesi'), findsNWidgets(2));
    expect(find.text('Kelime birlikteliği'), findsNWidgets(2));
    expect(find.text('intelligent'), findsOneWidget);
    expect(find.text('brightness'), findsOneWidget);
  });

  testWidgets('filters the map by relationship type', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: VocabularyMapScreen(words: words),
    ));

    await tester.tap(find.text('Zıt anlamlı'));
    await tester.pumpAndSettle();

    expect(find.text('1 kelime • 1 bağlantı'), findsOneWidget);
    expect(find.text('bright'), findsOneWidget);
    expect(find.text('decide'), findsNothing);
  });

  testWidgets('searches headwords and relationship terms', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: VocabularyMapScreen(words: words),
    ));

    await tester.enterText(find.byType(TextField), 'determine');
    await tester.pumpAndSettle();

    expect(find.text('1 kelime • 1 bağlantı'), findsOneWidget);
    expect(find.text('decide'), findsOneWidget);
    expect(find.text('bright'), findsNothing);
  });

  testWidgets('searches Turkish translations and example sentences',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: VocabularyMapScreen(words: words),
    ));

    await tester.enterText(find.byType(TextField), 'Şimdi');
    await tester.pumpAndSettle();

    expect(find.text('decide'), findsOneWidget);
    expect(find.text('bright'), findsNothing);
  });

  testWidgets('shows an honest empty state when no relations match',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: VocabularyMapScreen(words: [
        StudyWord(
          id: 'plain',
          word: 'plain',
          meaning: 'sade',
          example: 'A plain shirt.',
          translation: 'Sade bir gömlek.',
          partOfSpeech: 'adjective',
        ),
      ]),
    ));

    expect(
      find.textContaining('eşleşen kelime bağlantısı bulunamadı'),
      findsOneWidget,
    );
  });
}
