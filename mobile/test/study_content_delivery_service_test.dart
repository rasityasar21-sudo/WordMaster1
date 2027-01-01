import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wordmaster/data/study_content_delivery_service.dart';
import 'package:wordmaster/data/study_content_repository.dart';
import 'package:wordmaster/models/study_content.dart';

class _MemoryPackCache implements StudyContentPackCache {
  final values = <String, Map<String, dynamic>>{};

  @override
  Future<Map<String, dynamic>?> read(String contentId) async => values[contentId];

  @override
  Future<void> write(String contentId, Map<String, dynamic> payload) async {
    values[contentId] = Map<String, dynamic>.from(payload);
  }
}

class _FakeRemoteSource implements RemoteStudyContentSource {
  _FakeRemoteSource(this.response);

  final Future<Map<String, dynamic>?> Function(String contentId) response;

  @override
  Future<Map<String, dynamic>?> loadPublishedPack(String contentId) =>
      response(contentId);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const repository = StudyContentRepository();
  const descriptor = StudyContentPackDescriptor(
    contentId: 'en-tr-a1-starter-v1',
    learningLanguage: 'en',
    explanationLanguage: 'tr',
    level: 'A1',
    assetPath: 'assets/data/content/en_tr_a1_starter.json',
    status: 'draft',
  );


  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });
  test('persistent cache evicts least recently used packs at its limit', () async {
    final cache = SharedPreferencesStudyContentPackCache(maxEntries: 2);
    await cache.write('pack-a', {'value': 'A'});
    await cache.write('pack-b', {'value': 'B'});
    expect(await cache.read('pack-a'), {'value': 'A'});
    await cache.write('pack-c', {'value': 'C'});

    expect(await cache.read('pack-a'), {'value': 'A'});
    expect(await cache.read('pack-b'), isNull);
    expect(await cache.read('pack-c'), {'value': 'C'});
  });

  test('uses a valid approved remote pack', () async {
    final remote = _FakeRemoteSource((id) async => {
      'contentId': id,
      'learningLanguage': 'en',
      'explanationLanguage': 'tr',
      'level': 'A1',
      'status': 'approved',
      'reviewRequiredBeforePublication': false,
      'words': [
        {
          'id': 'remote-1',
          'word': 'journey',
          'meaning': 'yolculuk',
          'category': 'places',
          'example': 'The journey was long.',
          'translation': 'Yolculuk uzundu.',
          'partOfSpeech': 'noun',
          'countability': 'countable',
          'pluralForm': 'journeys',
        },
      ],
    });
    final delivery = StudyContentDeliveryService(
      bundledRepository: repository,
      remoteSource: remote,
    );

    final result = await delivery.loadPack(descriptor);
    expect(result.origin, StudyContentOrigin.remote);
    expect(result.words.single.word, 'journey');
  });

  test('uses a previously validated cached pack when offline', () async {
    final cache = _MemoryPackCache();
    final validPayload = <String, dynamic>{
      'contentId': descriptor.contentId,
      'learningLanguage': 'en',
      'explanationLanguage': 'tr',
      'level': 'A1',
      'status': 'approved',
      'reviewRequiredBeforePublication': false,
      'words': [
        {
          'id': 'cached-1',
          'word': 'journey',
          'meaning': 'yolculuk',
          'category': 'places',
          'example': 'The journey was long.',
          'translation': 'Yolculuk uzundu.',
          'partOfSpeech': 'noun',
          'countability': 'countable',
          'pluralForm': 'journeys',
        },
      ],
    };
    final online = StudyContentDeliveryService(
      bundledRepository: repository,
      remoteSource: _FakeRemoteSource((_) async => validPayload),
      cache: cache,
    );
    final first = await online.loadPack(descriptor);
    expect(first.origin, StudyContentOrigin.remote);
    expect(cache.values, contains(descriptor.contentId));

    final offline = StudyContentDeliveryService(
      bundledRepository: repository,
      remoteSource: _FakeRemoteSource((_) async => throw Exception('offline')),
      cache: cache,
    );
    final second = await offline.loadPack(descriptor);
    expect(second.origin, StudyContentOrigin.cache);
    expect(second.words.single.word, 'journey');
  });

  test('rejects a remote pack with mismatched descriptor metadata', () async {
    final mismatches = [
      {'contentId': 'different-pack'},
      {'learningLanguage': 'de'},
      {'explanationLanguage': 'en'},
      {'level': 'B2'},
    ];

    for (final mismatch in mismatches) {
      final remote = _FakeRemoteSource((id) async => {
        'contentId': id,
        'learningLanguage': 'en',
        'explanationLanguage': 'tr',
        'level': 'A1',
        ...mismatch,
        'status': 'approved',
        'reviewRequiredBeforePublication': false,
        'words': [
          {
            'id': 'remote-1',
            'word': 'journey',
            'meaning': 'yolculuk',
            'example': 'The journey was long.',
            'translation': 'Yolculuk uzundu.',
            'partOfSpeech': 'noun',
            'countability': 'countable',
            'pluralForm': 'journeys',
          },
        ],
      });
      final delivery = StudyContentDeliveryService(
        bundledRepository: repository,
        remoteSource: remote,
      );

      final result = await delivery.loadPack(descriptor);
      expect(
        result.origin,
        StudyContentOrigin.bundled,
        reason: 'Mismatched metadata must not cross language or level boundaries.',
      );
    }
  });

  test('falls back to bundled pack when remote is unavailable', () async {
    final remote = _FakeRemoteSource((_) async => throw Exception('offline'));
    final delivery = StudyContentDeliveryService(
      bundledRepository: repository,
      remoteSource: remote,
    );

    final result = await delivery.loadPack(descriptor);
    expect(result.origin, StudyContentOrigin.bundled);
    expect(result.words.length, greaterThan(100));
  });

  test('rejects unapproved remote content and falls back', () async {
    final remote = _FakeRemoteSource((id) async => {
      'contentId': id,
      'status': 'draft',
      'reviewRequiredBeforePublication': true,
      'words': [
        {
          'id': 'draft-1',
          'word': 'unsafe',
          'meaning': 'taslak',
          'example': 'A draft.',
          'translation': 'Bir taslak.',
          'partOfSpeech': 'noun',
          'countability': 'countable',
          'pluralForm': 'journeys',
        },
      ],
    });
    final delivery = StudyContentDeliveryService(
      bundledRepository: repository,
      remoteSource: remote,
    );

    final result = await delivery.loadPack(descriptor);
    expect(result.origin, StudyContentOrigin.bundled);
  });
}
