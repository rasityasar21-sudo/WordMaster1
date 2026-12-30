import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/data/study_content_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const repository = StudyContentRepository();

  test('loads the language catalogue from bundled assets', () async {
    final languages = await repository.loadLanguages();

    expect(languages, isNotEmpty);
    expect(languages.any((language) => language.code == 'en'), isTrue);
  });

  test('loads the reviewed-shape starter vocabulary data', () async {
    final words = await repository.loadStarterWords();

    expect(words, isNotEmpty);
    expect(words.any((word) => word.id == 'en-a1-001'), isTrue);
  });
}
