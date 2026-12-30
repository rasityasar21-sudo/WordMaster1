import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/study_content.dart';
import 'study_content_repository.dart';

/// Retrieves a published content pack by its stable content ID.
abstract interface class RemoteStudyContentSource {
  Future<Map<String, dynamic>?> loadPublishedPack(String contentId);
}

class SupabaseStudyContentSource implements RemoteStudyContentSource {
  SupabaseStudyContentSource(this._client);

  final SupabaseClient _client;

  @override
  Future<Map<String, dynamic>?> loadPublishedPack(String contentId) async {
    final row = await _client
        .from('public_learning_content_packs')
        .select('payload')
        .eq('content_id', contentId)
        .eq('status', 'published')
        .order('version', ascending: false)
        .limit(1)
        .maybeSingle();
    if (row == null) return null;
    final payload = row['payload'];
    if (payload is! Map) {
      throw const FormatException('Published content payload must be an object.');
    }
    return Map<String, dynamic>.from(payload);
  }
}

abstract interface class StudyContentPackCache {
  Future<Map<String, dynamic>?> read(String contentId);
  Future<void> write(String contentId, Map<String, dynamic> payload);
}

class SharedPreferencesStudyContentPackCache implements StudyContentPackCache {
  static const _prefix = 'wordmaster.content-pack-cache.';

  @override
  Future<Map<String, dynamic>?> read(String contentId) async {
    final preferences = await SharedPreferences.getInstance();
    final key = _prefix + contentId;
    final encoded = preferences.getString(key);
    if (encoded == null) return null;
    final decoded = jsonDecode(encoded);
    if (decoded is! Map) {
      await preferences.remove(key);
      return null;
    }
    return Map<String, dynamic>.from(decoded);
  }

  @override
  Future<void> write(String contentId, Map<String, dynamic> payload) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_prefix + contentId, jsonEncode(payload));
  }
}

enum StudyContentOrigin { remote, cache, bundled }

class DeliveredStudyContentPack {
  const DeliveredStudyContentPack({
    required this.words,
    required this.origin,
    required this.contentId,
  });

  final List<StudyWord> words;
  final StudyContentOrigin origin;
  final String contentId;
}

bool _matchesDescriptor(
  Map<String, dynamic> payload,
  StudyContentPackDescriptor descriptor,
) =>
    payload['contentId'] == descriptor.contentId &&
    payload['learningLanguage'] == descriptor.learningLanguage &&
    payload['explanationLanguage'] == descriptor.explanationLanguage &&
    payload['level'] == descriptor.level;

List<StudyWord> _decodeWords(Map<String, dynamic> payload) {
  final rawWords = payload['words'] as List<dynamic>;
  return rawWords
      .map((item) => StudyWord.fromJson(Map<String, dynamic>.from(item as Map)))
      .toList(growable: false);
}

/// Uses published remote content when valid and falls back to bundled assets.
class StudyContentDeliveryService {
  const StudyContentDeliveryService({
    required StudyContentRepository bundledRepository,
    RemoteStudyContentSource? remoteSource,
    StudyContentPackCache? cache,
  })  : _bundledRepository = bundledRepository,
        _remoteSource = remoteSource,
        _cache = cache ?? SharedPreferencesStudyContentPackCache();

  final StudyContentRepository _bundledRepository;
  final RemoteStudyContentSource? _remoteSource;
  final StudyContentPackCache _cache;

  Future<DeliveredStudyContentPack> loadPack(
    StudyContentPackDescriptor descriptor,
  ) async {
    final remote = _remoteSource;
    if (remote != null) {
      try {
        final payload = await remote.loadPublishedPack(descriptor.contentId);
        if (payload != null) {
          final matchesDescriptor = _matchesDescriptor(payload, descriptor);
          final audit = _bundledRepository.auditContentPack(payload);
          if (matchesDescriptor && audit.isPublishable) {
            try {
              await _cache.write(descriptor.contentId, payload);
            } catch (_) {
              // Cache failures must not block a valid remote lesson.
            }
            final words = _decodeWords(payload);
            return DeliveredStudyContentPack(
              words: List.unmodifiable(words),
              origin: StudyContentOrigin.remote,
              contentId: descriptor.contentId,
            );
          }
        }
      } catch (_) {
        // Remote errors must not block offline learning; use the bundled pack.
      }
    }

    try {
      final cached = await _cache.read(descriptor.contentId);
      if (cached != null &&
          _matchesDescriptor(cached, descriptor) &&
          _bundledRepository.auditContentPack(cached).isPublishable) {
        return DeliveredStudyContentPack(
          words: List.unmodifiable(_decodeWords(cached)),
          origin: StudyContentOrigin.cache,
          contentId: descriptor.contentId,
        );
      }
    } catch (_) {
      // A corrupt or unavailable cache must not block bundled content.
    }

    final source = await rootBundle.loadString(descriptor.assetPath);
    final payload = Map<String, dynamic>.from(jsonDecode(source) as Map);
    final words = _decodeWords(payload);
    return DeliveredStudyContentPack(
      words: List.unmodifiable(words),
      origin: StudyContentOrigin.bundled,
      contentId: descriptor.contentId,
    );
  }
}
