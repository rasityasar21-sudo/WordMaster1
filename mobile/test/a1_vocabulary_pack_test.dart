import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/data/study_content_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const repository = StudyContentRepository();

  test('A1 starter pack preserves valid multi-sense lexical entries', () async {
    final packs = await repository.loadContentPacks(
      learningLanguage: 'en',
      explanationLanguage: 'tr',
      level: 'A1',
    );
    expect(packs, hasLength(1));
    expect(packs.single.contentId, 'en-tr-a1-starter-v1');

    final words = await repository.loadWordsForPack(packs.single);
    expect(words, hasLength(169));
    expect(words.map((word) => word.id).toSet(), hasLength(words.length));
    expect(words.map((word) => word.word.toLowerCase()).toSet(),
        hasLength(words.length));

    final nounMetadata = (pack['words'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .where((entry) => ['rain', 'snow', 'money', 'internet']
            .contains(entry['word']))
        .toList();
    expect(nounMetadata, hasLength(4));
    for (final entry in nounMetadata) {
      expect(entry['countability'], 'uncountable',
          reason: entry['word'] as String);
      expect(entry.containsKey('pluralForm'), isFalse,
          reason: entry['word'] as String);
    }

    final source = await rootBundle.loadString(
      'assets/data/content/en_tr_a1_starter.json',
    );
    final pack = jsonDecode(source) as Map<String, dynamic>;
    final entries = (pack['words'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final sensesByWord = <String, List<Map<String, dynamic>>>{};

    for (final entry in entries) {
      final senses = entry['senses'];
      if (senses == null) continue;
      expect(senses, isA<List<dynamic>>(), reason: entry['word'] as String);
      final typedSenses = (senses as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(typedSenses, isNotEmpty, reason: entry['word'] as String);
      expect(
        typedSenses.map((sense) => sense['id']).toSet(),
        hasLength(typedSenses.length),
        reason: 'Sense IDs must be unique for ${entry['word']}.',
      );
      for (final sense in typedSenses) {
        expect(sense['id'], isA<String>());
        expect((sense['id'] as String).trim(), isNotEmpty);
        expect(sense['meaning'], isA<String>());
        expect((sense['meaning'] as String).trim(), isNotEmpty);
        expect(sense['partOfSpeech'], isA<String>());
        expect(sense['example'], isA<String>());
        expect((sense['example'] as String).trim(), isNotEmpty);
        expect(sense['translation'], isA<String>());
        expect((sense['translation'] as String).trim(), isNotEmpty);
      }
      sensesByWord[entry['word'] as String] = typedSenses;
    }

    expect(sensesByWord.keys, containsAll([
      'book',
      'chicken',
      'orange',
      'drink',
      'work',
      'play',
      'old',
    ]));
    expect(sensesByWord['book']!.map((sense) => sense['partOfSpeech']).toSet(),
        containsAll(['noun', 'verb']));
    expect(sensesByWord['orange']!.map((sense) => sense['partOfSpeech']).toSet(),
        containsAll(['noun', 'adjective']));
  });
}
