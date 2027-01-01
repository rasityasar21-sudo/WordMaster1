import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/data/study_content_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const repository = StudyContentRepository();

  test('C1 pack loads 30 unique advanced entries with complete lexical metadata', () async {
    final packs = await repository.loadContentPacks(
      learningLanguage: 'en',
      explanationLanguage: 'tr',
      level: 'C1',
    );
    expect(packs, hasLength(1));
    expect(packs.single.contentId, 'en-tr-c1-core-v1');

    final words = await repository.loadWordsForPack(packs.single);
    expect(words, hasLength(30));
    expect(words.map((word) => word.id).toSet(), hasLength(30));
    expect(words.map((word) => word.word.toLowerCase()).toSet(), hasLength(30));
    expect(words.every((word) => word.cefrLevel == 'C1'), isTrue);
    expect(words.every((word) =>
      word.ipa?.isNotEmpty == true &&
      word.meaning.isNotEmpty &&
      word.example.isNotEmpty &&
      word.translation.isNotEmpty &&
      word.usageNote?.isNotEmpty == true), isTrue);
    expect(words.any((word) => word.partOfSpeech == 'verb'), isTrue);
    expect(words.any((word) => word.partOfSpeech == 'adjective'), isTrue);
    expect(words.any((word) => word.partOfSpeech == 'noun'), isTrue);

    final notwithstanding =
        words.singleWhere((word) => word.word == 'notwithstanding');
    expect(
      notwithstanding.collocations,
      containsAll([
        'notwithstanding the delay',
        'notwithstanding these concerns',
        'notwithstanding the fact that',
      ]),
    );
    expect(
      words.map((word) => word.usageNote).toSet(),
      hasLength(words.length),
      reason: 'C1 usage notes must provide word-specific guidance.',
    );
    expect(
      words.any((word) => word.usageNote!.startsWith('C1 vocabulary:')),
      isFalse,
      reason: 'Generic level-only notes do not teach word usage.',
    );

    final lowerHeadwords = <String>{};
    for (final level in ['A1', 'A2', 'B1', 'B2']) {
      final lowerPack = (await repository.loadContentPacks(
        learningLanguage: 'en',
        explanationLanguage: 'tr',
        level: level,
      )).single;
      final lowerWords = await repository.loadWordsForPack(lowerPack);
      lowerHeadwords.addAll(lowerWords.map((word) => word.word.toLowerCase()));
    }
    expect(
      words.any((word) => lowerHeadwords.contains(word.word.toLowerCase())),
      isFalse,
      reason: 'C1 headwords must not duplicate lower-level packs.',
    );
  });

  test('C1 pack passes structural audit and remains unpublished for editorial review', () async {
    final source = await rootBundle.loadString(
      'assets/data/content/en_tr_c1_core.json',
    );
    final pack = jsonDecode(source) as Map<String, dynamic>;
    final audit = repository.auditContentPack(pack);

    expect(audit.wordCount, 30);
    expect(audit.issues, hasLength(2));
    expect(audit.issues, contains('Content pack must have approved status.'));
    expect(
      audit.issues,
      contains('Expert review must be completed before publication.'),
    );
    expect(audit.isPublishable, isFalse);

    final compelling = (pack['words'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .singleWhere((word) => word['word'] == 'compelling');
    expect(compelling['wordFamily'], ['compel', 'compulsion']);
  });
}
