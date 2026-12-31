import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/data/learning_content_catalog_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const repository = LearningContentCatalogRepository();

  test('central catalogue reports only modules backed by selected-level content', () async {
    final catalog = await repository.load(
      learningLanguage: 'en',
      explanationLanguage: 'tr',
      level: 'A1',
    );

    expect(catalog.isAvailable('vocabulary'), isTrue);
    expect(catalog['vocabulary']!.itemCount, 169);
    expect(catalog.isAvailable('grammar'), isTrue);
    expect(catalog['grammar']!.itemCount, greaterThan(0));
    expect(catalog.isAvailable('reading'), isTrue);
    expect(catalog['reading']!.itemCount, 5);
    expect(catalog.isAvailable('speaking'), isTrue);
    expect(catalog['speaking']!.itemCount, 5);
    expect(catalog.isAvailable('writing'), isTrue);
    expect(catalog['writing']!.itemCount, 2);
    expect(catalog.isAvailable('writing'), isTrue);
    expect(catalog['writing']!.itemCount, 2);
    expect(catalog.isAvailable('listening'), isFalse);
    expect(catalog['listening']!.unavailableReason, contains('audio'));
  });

  test('exposes the dedicated A2 reading and speaking packs', () async {
    final catalog = await repository.load(
      learningLanguage: 'en',
      explanationLanguage: 'tr',
      level: 'A2',
    );

    expect(catalog.isAvailable('vocabulary'), isTrue);
    expect(catalog.isAvailable('grammar'), isTrue);
    expect(catalog.isAvailable('reading'), isTrue);
    expect(catalog['reading']!.itemCount, 3);
    expect(catalog.isAvailable('speaking'), isTrue);
    expect(catalog['speaking']!.itemCount, 3);
    expect(catalog['writing']!.itemCount, 2);
    expect(catalog.isAvailable('listening'), isFalse);
  });

  test('exposes dedicated B1 reading and speaking packs', () async {
    final catalog = await repository.load(
      learningLanguage: 'en',
      explanationLanguage: 'tr',
      level: 'B1',
    );
    expect(catalog.isAvailable('reading'), isTrue);
    expect(catalog['reading']!.itemCount, 3);
    expect(catalog.isAvailable('speaking'), isTrue);
    expect(catalog['speaking']!.itemCount, 3);
    expect(catalog['writing']!.itemCount, 2);
  });

  test('catalogue exposes B2 reading and speaking', () async {
    final catalog = await repository.load(learningLanguage: 'en', explanationLanguage: 'tr', level: 'B2');
    expect(catalog['reading']!.itemCount, 2);
    expect(catalog['speaking']!.itemCount, 2);
    expect(catalog['writing']!.itemCount, 2);
    expect(catalog['writing']!.itemCount, 2);
    expect(catalog['writing']!.itemCount, 2);
  });

  test('catalogue exposes C1 reading and speaking', () async {
    final catalog = await repository.load(learningLanguage: 'en', explanationLanguage: 'tr', level: 'C1');
    expect(catalog['reading']!.itemCount, 2);
    expect(catalog['speaking']!.itemCount, 2);
  });

  test('catalogue exposes C2 reading and speaking', () async {
    final catalog = await repository.load(learningLanguage: 'en', explanationLanguage: 'tr', level: 'C2');
    expect(catalog['reading']!.itemCount, 2);
    expect(catalog['speaking']!.itemCount, 2);
  });

  test('unknown language pair produces no falsely available modules', () async {
    final catalog = await repository.load(
      learningLanguage: 'de',
      explanationLanguage: 'tr',
      level: 'A1',
    );

    expect(catalog.availableModuleIds, isEmpty);
    expect(catalog['vocabulary']!.unavailableReason, isNotNull);
  });

  test('catalogue availability set is immutable', () async {
    final catalog = await repository.load(
      learningLanguage: 'en',
      explanationLanguage: 'tr',
      level: 'A1',
    );

    expect(
      () => catalog.availableModuleIds.add('imaginary'),
      throwsUnsupportedError,
    );
  });
}
