import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/data/study_content_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const repository = StudyContentRepository();

  test('C2 pack loads 59 unique advanced entries with complete metadata', () async {
    final packs = await repository.loadContentPacks(
      learningLanguage: 'en',
      explanationLanguage: 'tr',
      level: 'C2',
    );
    expect(packs, hasLength(1));
    expect(packs.single.contentId, 'en-tr-c2-core-v1');

    final words = await repository.loadWordsForPack(packs.single);
    expect(words, hasLength(59));
    expect(words.map((word) => word.id).toSet(), hasLength(59));
    expect(words.map((word) => word.word.toLowerCase()).toSet(), hasLength(59));
    expect(words.every((word) =>
      word.cefrLevel == 'C2' &&
      word.ipa?.isNotEmpty == true &&
      word.meaning.isNotEmpty &&
      word.example.isNotEmpty &&
      word.translation.isNotEmpty &&
      word.usageNote?.isNotEmpty == true), isTrue);
    expect(words.any((word) => word.partOfSpeech == 'verb'), isTrue);
    expect(words.any((word) => word.partOfSpeech == 'adjective'), isTrue);
    expect(words.any((word) => word.partOfSpeech == 'noun'), isTrue);

    final apocryphal = words.singleWhere((word) => word.word == 'apocryphal');
    expect(apocryphal.example, contains('attribution'));
    expect(apocryphal.translation, contains('atfedilmesi'));

    final lowerHeadwords = <String>{};
    for (final level in ['A1', 'A2', 'B1', 'B2', 'C1']) {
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
      reason: 'C2 headwords must not duplicate A1-C1 packs.',
    );
  });

  test('C2 pack passes structural audit and remains unpublished for expert review', () async {
    final source = await rootBundle.loadString(
      'assets/data/content/en_tr_c2_core.json',
    );
    final pack = jsonDecode(source) as Map<String, dynamic>;
    final audit = repository.auditContentPack(pack);

    expect(audit.wordCount, 59);
    expect(audit.issues, hasLength(2));
    expect(audit.issues, contains('Content pack must have approved status.'));
    expect(
      audit.issues,
      contains('Expert review must be completed before publication.'),
    );
    expect(audit.isPublishable, isFalse);

    final anachronism = (pack['words'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .singleWhere((word) => word['word'] == 'anachronism');
    expect(anachronism['pluralForm'], 'anachronisms');

    final equivocal = (pack['words'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .singleWhere((word) => word['word'] == 'equivocal');
    expect(equivocal['wordFamily'], ['equivocate', 'equivocation']);
  });
}
