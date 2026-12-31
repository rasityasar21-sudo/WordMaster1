import 'dart:convert';
import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/data/study_content_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const repository = StudyContentRepository();


  test('loads content pack catalogue and filters by CEFR level', () async {
    final allPacks = await repository.loadContentPacks();
    final a1Packs = await repository.loadContentPacks(
      learningLanguage: 'en',
      explanationLanguage: 'tr',
      level: 'A1',
    );

    expect(allPacks, hasLength(6));
    expect(a1Packs, hasLength(1));
    expect(a1Packs.single.contentId, 'en-tr-a1-starter-v1');
    expect(a1Packs.single.status, 'draft');
  });

  test('keeps all six CEFR vocabulary packs globally unique', () async {
    final packs = await repository.loadContentPacks(
      learningLanguage: 'en',
      explanationLanguage: 'tr',
    );
    final headwords = <String>{};
    var totalWords = 0;

    for (final pack in packs) {
      final words = await repository.loadWordsForPack(pack);
      totalWords += words.length;
      for (final word in words) {
        expect(
          headwords.add(word.word.trim().toLowerCase()),
          isTrue,
          reason: 'Duplicate CEFR headword found in the content catalogue.',
        );
      }
    }

    expect(packs.map((pack) => pack.level).toSet(),
        {'A1', 'A2', 'B1', 'B2', 'C1', 'C2'});
    expect(totalWords, 508);
  });

  test('loads the A2 pack through its manifest descriptor', () async {
    final packs = await repository.loadContentPacks(
      learningLanguage: 'en', explanationLanguage: 'tr', level: 'A2',
    );
    expect(packs, hasLength(1));
    expect(packs.single.contentId, 'en-tr-a2-core-v1');
    final words = await repository.loadWordsForPack(packs.single);
    expect(words, hasLength(100));
    expect(words.map((word) => word.id).toSet(), hasLength(100));
    expect(words.map((word) => word.word.toLowerCase()).toSet(), hasLength(100));
    final a1Words = await repository.loadStarterWords();
    final a1Headwords = a1Words.map((word) => word.word.toLowerCase()).toSet();
    expect(
      words.any((word) => a1Headwords.contains(word.word.toLowerCase())),
      isFalse,
      reason: 'A2 must not duplicate A1 headwords.',
    );
    expect(words.firstWhere((word) => word.word == 'choose').verbForms['pastParticiple'], 'chosen');
    expect(words.firstWhere((word) => word.word == 'advice').countability, 'uncountable');
    expect(words.firstWhere((word) => word.word == 'become').verbForms['pastSimple'], 'became');
    expect(words.firstWhere((word) => word.word == 'bottle').pluralForm, 'bottles');
    expect(words.any((word) => word.word == 'especially'), isTrue);
    expect(words.every((word) => word.meaning.isNotEmpty && word.example.isNotEmpty && word.translation.isNotEmpty), isTrue);
  });

  test('loads the B1 pack with unique complete vocabulary and correct CEFR metadata', () async {
    final packs = await repository.loadContentPacks(
      learningLanguage: 'en',
      explanationLanguage: 'tr',
      level: 'B1',
    );
    expect(packs, hasLength(1));
    expect(packs.single.contentId, 'en-tr-b1-core-v1');
    expect(packs.single.status, 'draft');

    final words = await repository.loadWordsForPack(packs.single);
    expect(words, hasLength(100));
    expect(words.map((word) => word.id).toSet(), hasLength(100));
    expect(words.map((word) => word.word.toLowerCase()).toSet(), hasLength(100));
    expect(words.every((word) =>
      word.meaning.trim().isNotEmpty &&
      word.example.trim().isNotEmpty &&
      word.translation.trim().isNotEmpty), isTrue);

    final lowerLevels = <String>{};
    for (final level in ['A1', 'A2']) {
      final lowerPack = (await repository.loadContentPacks(
        learningLanguage: 'en',
        explanationLanguage: 'tr',
        level: level,
      )).single;
      final lowerWords = await repository.loadWordsForPack(lowerPack);
      lowerLevels.addAll(lowerWords.map((word) => word.word.toLowerCase()));
    }
    expect(
      words.any((word) => lowerLevels.contains(word.word.toLowerCase())),
      isFalse,
      reason: 'B1 must not repeat A1 or A2 headwords.',
    );
    expect(words.firstWhere((word) => word.word == 'achieve').verbForms['pastSimple'], 'achieved');
    expect(words.firstWhere((word) => word.word == 'approach').pluralForm, 'approaches');
    expect(words.firstWhere((word) => word.word == 'research').countability, 'uncountable');
    expect(words.firstWhere((word) => word.word == 'warn').verbForms['pastSimple'], 'warned');
    expect(words.firstWhere((word) => word.word == 'accurate').partOfSpeech, 'adjective');
  });

  test('B1 vocabulary passes structural audit and remains unpublished pending review', () async {
    final source = await rootBundle.loadString(
      'assets/data/content/en_tr_b1_core.json',
    );
    final pack = jsonDecode(source) as Map<String, dynamic>;
    final audit = repository.auditContentPack(pack);

    expect(audit.wordCount, 100);
    expect(audit.issues, hasLength(2));
    expect(audit.issues, contains('Content pack must have approved status.'));
    expect(
      audit.issues,
      contains('Expert review must be completed before publication.'),
    );
    expect(audit.isPublishable, isFalse);
  });

  test('A2 vocabulary passes structural audit and remains unpublished pending review', () async {
    final source = await rootBundle.loadString(
      'assets/data/content/en_tr_a2_core.json',
    );
    final pack = jsonDecode(source) as Map<String, dynamic>;
    final audit = repository.auditContentPack(pack);

    expect(audit.wordCount, 100);
    expect(audit.issues, hasLength(2));
    expect(audit.issues, contains('Content pack must have approved status.'));
    expect(
      audit.issues,
      contains('Expert review must be completed before publication.'),
    );
    expect(audit.isPublishable, isFalse);
  });

  test('reports vocabulary enrichment coverage without confusing it with approval', () {
    final audit = repository.auditContentPack({
      'contentId': 'test-pack',
      'status': 'prototype_draft',
      'reviewRequiredBeforePublication': true,
      'words': [
        {
          'id': 'one',
          'word': 'learn',
          'meaning': 'öğrenmek',
          'example': 'I learn English.',
          'translation': 'İngilizce öğrenirim.',
          'partOfSpeech': 'verb',
          'category': 'education',
          'ipa': '/lɜːn/',
          'senses': [
            {
              'id': 'learn-verb',
              'meaning': 'öğrenmek',
              'partOfSpeech': 'verb',
              'example': 'I learn English.',
              'translation': 'İngilizce öğrenirim.',
            }
          ],
          'synonyms': ['study'],
          'collocations': ['learn a language'],
          'wordFamily': ['learner'],
          'usageNote': 'Often used with a skill or subject.',
          'verbForms': {
            'thirdPersonSingular': 'learns',
            'pastSimple': 'learned',
            'pastParticiple': 'learned',
          },
        },
        {
          'id': 'two',
          'word': 'book',
          'meaning': 'kitap',
          'example': 'This is a book.',
          'translation': 'Bu bir kitaptır.',
          'partOfSpeech': 'noun',
          'category': 'education',
          'countability': 'countable',
          'pluralForm': 'books',
        },
      ],
    });

    expect(audit.wordCount, 2);
    expect(audit.enrichment.ipa, 1);
    expect(audit.enrichment.senses, 1);
    expect(audit.enrichment.synonyms, 1);
    expect(audit.enrichment.antonyms, 0);
    expect(audit.enrichment.collocations, 1);
    expect(audit.enrichment.wordFamily, 1);
    expect(audit.enrichment.usageNotes, 1);
    expect(audit.enrichment.ipaRate, 0.5);
    expect(audit.enrichment.overallRate, closeTo(3 / 7, 0.0001));
    expect(audit.isPublishable, isFalse);
  });

  test('audits enrichment coverage across every CEFR vocabulary pack', () async {
    final packs = await repository.loadContentPacks(
      learningLanguage: 'en',
      explanationLanguage: 'tr',
    );
    var totalWords = 0;
    final coverageByLevel = <String, VocabularyEnrichmentCoverage>{};

    for (final descriptor in packs) {
      final source = await rootBundle.loadString(descriptor.assetPath);
      final pack = jsonDecode(source) as Map<String, dynamic>;
      final audit = repository.auditContentPack(pack);
      totalWords += audit.wordCount;
      coverageByLevel[descriptor.level] = audit.enrichment;
      expect(audit.wordCount, greaterThan(0));
      expect(audit.enrichment.totalWords, audit.wordCount);
      expect(audit.enrichment.dimensionsBelowTarget, isNotEmpty);
      expect(audit.isPublishable, isFalse,
          reason: 'Draft content must not become publishable from metadata coverage alone.');
    }

    expect(totalWords, 508);
    expect(coverageByLevel.keys.toSet(), {'A1', 'A2', 'B1', 'B2', 'C1', 'C2'});
    expect(coverageByLevel['A1']!.ipaRate, 0);
    expect(coverageByLevel['A2']!.ipaRate, 0);
    expect(coverageByLevel['B1']!.ipaRate, 0);
    expect(coverageByLevel['B2']!.ipaRate, 1);
    expect(coverageByLevel['C1']!.ipaRate, 1);
    expect(coverageByLevel['C2']!.ipaRate, 1);
  });

  test('loads the language catalogue from bundled assets', () async {
    final languages = await repository.loadLanguages();

    expect(languages, isNotEmpty);
    expect(languages.any((language) => language.code == 'en'), isTrue);
  });

  test('filters available learning languages from the content manifest', () async {
    final available = await repository.loadAvailableLearningLanguages(
      explanationLanguage: 'tr',
    );

    expect(available.map((language) => language.code), ['en']);
    expect(
      await repository.loadAvailableLearningLanguages(
        explanationLanguage: 'de',
      ),
      isEmpty,
    );
  });

  test('derives all available CEFR levels from the content manifest', () async {
    final levels = await repository.loadAvailableLevels(
      learningLanguage: 'en',
      explanationLanguage: 'tr',
    );

    expect(levels, ['A1', 'A2', 'B1', 'B2', 'C1', 'C2']);
    expect(
      await repository.loadAvailableLevels(
        learningLanguage: 'de',
        explanationLanguage: 'tr',
      ),
      isEmpty,
    );
  });

  test('loads the reviewed-shape starter vocabulary data', () async {
    final words = await repository.loadStarterWords();

    expect(words, isNotEmpty);
    expect(words.any((word) => word.id == 'en-a1-001'), isTrue);
    expect(words.first.category, 'food_drink');
    expect(words.map((word) => word.category).toSet(), contains('home'));
    expect(words.first.countability, 'countable');
    expect(words.first.pluralForm, 'apples');
    final go = words.firstWhere((word) => word.word == 'go');
    expect(go.verbForms['pastSimple'], 'went');
    expect(go.verbForms['pastParticiple'], 'gone');
    final book = words.firstWhere((word) => word.word == 'book');
    expect(book.senses, hasLength(2));
    expect(book.senses.map((sense) => sense.partOfSpeech), ['noun', 'verb']);
    expect(book.senses.last.meaning, 'rezervasyon yapmak');
  });


  test('expanded A1 pack includes practical categories and complete entries', () async {
    final words = await repository.loadStarterWords();
    final categories = words.map((word) => word.category).toSet();

    expect(words.length, 169);
    expect(categories, containsAll([
      'transport',
      'places',
      'weather',
      'body_health',
      'clothing',
      'shopping',
      'work',
      'technology',
      'nature',
    ]));
    expect(words.any((word) => word.word == 'airport'), isTrue);
    expect(words.any((word) => word.word == 'customer'), isTrue);
    expect(words.any((word) => word.word == 'computer'), isTrue);
    expect(words.every((word) =>
        word.word.trim().isNotEmpty &&
        word.meaning.trim().isNotEmpty &&
        word.example.trim().isNotEmpty &&
        word.translation.trim().isNotEmpty), isTrue);
  });

  test('normalizes Turkish dotted and dotless I consistently', () {
    expect(
      StudyContentRepository.normalizeSearchText('İSTANBUL IŞIK'),
      'istanbul işik',
    );
    expect(
      StudyContentRepository.normalizeSearchText('ışık'),
      'işik',
    );
  });

  test('filters vocabulary by category without changing source order', () async {
    final words = await repository.loadStarterWords();
    final foodWords = repository.filterWords(words, category: 'food_drink');

    expect(foodWords, isNotEmpty);
    expect(foodWords.every((word) => word.category == 'food_drink'), isTrue);
    expect(words.length, 169);
    expect(words.first.category, 'food_drink');
  });

  test('searches headwords, Turkish meanings, and structured senses', () async {
    final words = await repository.loadStarterWords();

    final headwordMatches = repository.filterWords(words, query: ' BOOK ');
    final meaningMatches = repository.filterWords(words, query: 'rezervasyon');
    final senseMatches = repository.filterWords(words, query: 'room');

    expect(headwordMatches.map((word) => word.word), contains('book'));
    expect(meaningMatches.map((word) => word.word), contains('book'));
    expect(senseMatches.map((word) => word.word), contains('book'));
  });

  test('combines category and text filters and returns immutable results', () async {
    final words = await repository.loadStarterWords();
    final matches = repository.filterWords(
      words,
      query: 'book',
      category: 'education',
    );
    final noMatches = repository.filterWords(
      words,
      query: 'book',
      category: 'food_drink',
    );

    expect(matches.map((word) => word.word), contains('book'));
    expect(noMatches, isEmpty);
    expect(() => matches.add(words.first), throwsUnsupportedError);
  });

  test('blocks draft packs from publication', () async {
    final source = await rootBundle.loadString(
      'assets/data/content/en_tr_a1_starter.json',
    );
    final pack = jsonDecode(source) as Map<String, dynamic>;
    final audit = repository.auditContentPack(pack);

    expect(audit.wordCount, 169);
    expect(audit.issues, hasLength(2), reason: 'The vocabulary entries should pass the schema audit; only editorial approval is pending.');
    expect(audit.isPublishable, isFalse);
    expect(audit.issues, contains('Content pack must have approved status.'));
    expect(
      audit.issues,
      contains('Expert review must be completed before publication.'),
    );
  });

  test('accepts a complete approved pack with unique vocabulary', () {
    final audit = repository.auditContentPack({
      'contentId': 'sample-v1',
      'status': 'approved',
      'reviewRequiredBeforePublication': false,
      'words': [
        {
          'id': 'en-a1-001',
          'word': 'apple',
          'meaning': 'elma',
          'example': 'I eat an apple.',
          'translation': 'Bir elma yerim.',
          'partOfSpeech': 'noun',
          'category': 'food_drink',
          'countability': 'countable',
          'pluralForm': 'apples',
        },
      ],
    });

    expect(audit.wordCount, 1);
    expect(audit.isPublishable, isTrue);
    expect(audit.issues, isEmpty);
  });

  test('reports duplicate IDs, words, and missing translations', () {
    final audit = repository.auditContentPack({
      'contentId': 'sample-v1',
      'status': 'approved',
      'reviewRequiredBeforePublication': false,
      'words': [
        {
          'id': 'same',
          'word': 'apple',
          'meaning': 'elma',
          'example': 'I eat an apple.',
          'translation': 'Bir elma yerim.',
          'partOfSpeech': 'noun',
          'category': 'food_drink',
        },
        {
          'id': 'same',
          'word': 'Apple',
          'meaning': '',
          'example': 'This is an apple.',
          'translation': 'Bu bir elmadır.',
          'partOfSpeech': 'noun',
          'category': 'food_drink',
        },
      ],
    });

    expect(audit.isPublishable, isFalse);
    expect(audit.issues.any((issue) => issue.contains('Duplicate word id')), isTrue);
    expect(audit.issues.any((issue) => issue.contains('Duplicate vocabulary item')), isTrue);
    expect(audit.issues.any((issue) => issue.contains('missing meaning')), isTrue);
  });

  test('rejects incomplete verb forms and invalid countability', () {
    final audit = repository.auditContentPack({
      'contentId': 'sample-v1',
      'status': 'approved',
      'reviewRequiredBeforePublication': false,
      'words': [
        {
          'id': 'en-a1-006',
          'word': 'go',
          'meaning': 'gitmek',
          'example': 'I go home.',
          'translation': 'Eve giderim.',
          'partOfSpeech': 'verb',
          'category': 'daily_actions',
          'verbForms': {'pastSimple': 'went'},
          'countability': 'sometimes',
        },
      ],
    });

    expect(audit.isPublishable, isFalse);
    expect(audit.issues.any((issue) => issue.contains('incomplete verbForms')), isTrue);
    expect(audit.issues.any((issue) => issue.contains('countability but is not a noun')), isTrue);
  });

  test('rejects unsupported parts of speech and noun metadata on non-nouns', () {
    final audit = repository.auditContentPack({
      'contentId': 'sample-v1',
      'status': 'approved',
      'reviewRequiredBeforePublication': false,
      'words': [
        {
          'id': 'word-1',
          'word': 'quickly',
          'meaning': 'hızlıca',
          'example': 'She walked quickly.',
          'translation': 'Hızlıca yürüdü.',
          'partOfSpeech': 'made_up',
          'category': 'daily_actions',
          'countability': 'countable',
        },
      ],
    });

    expect(audit.isPublishable, isFalse);
    expect(
      audit.issues.any((issue) => issue.contains('unsupported partOfSpeech')),
      isTrue,
    );
    expect(
      audit.issues.any((issue) => issue.contains('countability but is not a noun')),
      isTrue,
    );
  });

  test('rejects invalid noun countability even when a plural is present', () {
    final audit = repository.auditContentPack({
      'contentId': 'sample-v1',
      'status': 'approved',
      'reviewRequiredBeforePublication': false,
      'words': [
        {
          'id': 'word-1',
          'word': 'water',
          'meaning': 'su',
          'example': 'Water is important.',
          'translation': 'Su önemlidir.',
          'partOfSpeech': 'noun',
          'category': 'nature',
          'countability': 'maybe',
          'pluralForm': 'waters',
        },
      ],
    });

    expect(audit.isPublishable, isFalse);
    expect(
      audit.issues.any((issue) => issue.contains('invalid noun countability')),
      isTrue,
    );
  });

  test('rejects duplicate or incomplete word senses', () {
    final audit = repository.auditContentPack({
      'contentId': 'sample-v1',
      'status': 'approved',
      'reviewRequiredBeforePublication': false,
      'words': [{
        'id': 'en-a1-002', 'word': 'book', 'meaning': 'kitap',
        'example': 'This is my book.', 'translation': 'Bu benim kitabım.',
        'partOfSpeech': 'noun', 'category': 'education',
        'countability': 'countable', 'pluralForm': 'books',
        'senses': [
          {'id': 'book-noun', 'meaning': 'kitap', 'partOfSpeech': 'noun',
           'example': 'This is my book.', 'translation': 'Bu benim kitabım.'},
          {'id': 'book-noun', 'meaning': '', 'partOfSpeech': 'verb',
           'example': 'I book a room.', 'translation': 'Oda ayırtırım.'}
        ]
      }]
    });
    expect(audit.isPublishable, isFalse);
    expect(audit.issues.any((issue) => issue.contains('duplicate sense id')), isTrue);
    expect(audit.issues.any((issue) => issue.contains('missing meaning')), isTrue);
  });

  test('rejects unknown vocabulary topic categories', () {
    final audit = repository.auditContentPack({
      'contentId': 'sample-v1',
      'status': 'approved',
      'reviewRequiredBeforePublication': false,
      'words': [
        {
          'id': 'en-a1-001',
          'word': 'apple',
          'meaning': 'elma',
          'example': 'I eat an apple.',
          'translation': 'Bir elma yerim.',
          'partOfSpeech': 'noun',
          'category': 'random_topic',
        },
      ],
    });

    expect(audit.isPublishable, isFalse);
    expect(
      audit.issues.any((issue) => issue.contains('unsupported category')),
      isTrue,
    );
  });
}
