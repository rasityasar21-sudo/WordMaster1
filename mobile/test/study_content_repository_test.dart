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

    expect(allPacks, isNotEmpty);
    expect(a1Packs, hasLength(1));
    expect(a1Packs.single.contentId, 'en-tr-a1-starter-v1');
    expect(a1Packs.single.status, 'draft');
  });

  test('loads the language catalogue from bundled assets', () async {
    final languages = await repository.loadLanguages();

    expect(languages, isNotEmpty);
    expect(languages.any((language) => language.code == 'en'), isTrue);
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
  });

  test('blocks draft packs from publication', () async {
    final source = await rootBundle.loadString(
      'assets/data/content/en_tr_a1_starter.json',
    );
    final pack = jsonDecode(source) as Map<String, dynamic>;
    final audit = repository.auditContentPack(pack);

    expect(audit.wordCount, 60);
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
    expect(audit.issues.any((issue) => issue.contains('unsupported countability')), isTrue);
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
