import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/data/study_content_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('B2 vocabulary pack contains rich, unique lexical entries', () async {
    const repository = StudyContentRepository();
    final descriptors = await repository.loadContentPacks(
      learningLanguage: 'en',
      explanationLanguage: 'tr',
      level: 'B2',
    );

    expect(descriptors, hasLength(1));
    final words = await repository.loadWordsForPack(descriptors.single);
    expect(words, hasLength(50));
    expect(words.map((word) => word.id).toSet(), hasLength(words.length));
    expect(
      words.map((word) => word.word.toLowerCase()).toSet(),
      hasLength(words.length),
    );

    expect(words.any((word) => word.partOfSpeech == 'verb'), isTrue);
    expect(words.any((word) => word.partOfSpeech == 'noun'), isTrue);
    expect(words.any((word) => word.partOfSpeech == 'adjective'), isTrue);

    final allDescriptors = await repository.loadContentPacks(
      learningLanguage: 'en',
      explanationLanguage: 'tr',
    );
    final otherHeadwords = <String>{};
    for (final descriptor in allDescriptors.where((item) => item.level != 'B2')) {
      final otherWords = await repository.loadWordsForPack(descriptor);
      otherHeadwords.addAll(otherWords.map((word) => word.word.toLowerCase()));
    }
    expect(
      words.where((word) => otherHeadwords.contains(word.word.toLowerCase())),
      isEmpty,
      reason: 'Headwords must be unique across CEFR packs.',
    );

    final emphasize = words.singleWhere((word) => word.word == 'emphasize');
    expect(
      emphasize.usageNote,
      contains('American English'),
    );
    expect(
      emphasize.usageNote,
      contains('British English variant'),
    );

    for (final word in words) {
      expect(word.cefrLevel, 'B2', reason: word.word);
      expect(word.ipa, isNotEmpty, reason: word.word);
      expect(word.example, isNotEmpty, reason: word.word);
      expect(word.translation, isNotEmpty, reason: word.word);
      expect(word.collocations, isNotEmpty, reason: word.word);
      expect(word.wordFamily, isNotEmpty, reason: word.word);
      expect(word.usageNote, isNotEmpty, reason: word.word);
    }
  });
}
