import 'dart:convert';

import 'package:flutter/services.dart';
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

enum StudyContentOrigin { remote, bundled }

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

/// Uses published remote content when valid and falls back to bundled assets.
class StudyContentDeliveryService {
  const StudyContentDeliveryService({
    required StudyContentRepository bundledRepository,
    RemoteStudyContentSource? remoteSource,
  })  : _bundledRepository = bundledRepository,
        _remoteSource = remoteSource;

  final StudyContentRepository _bundledRepository;
  final RemoteStudyContentSource? _remoteSource;

  Future<DeliveredStudyContentPack> loadPack(
    StudyContentPackDescriptor descriptor,
  ) async {
    final remote = _remoteSource;
    if (remote != null) {
      try {
        final payload = await remote.loadPublishedPack(descriptor.contentId);
        if (payload != null) {
          final matchesDescriptor =
              payload['contentId'] == descriptor.contentId &&
              payload['learningLanguage'] == descriptor.learningLanguage &&
              payload['explanationLanguage'] == descriptor.explanationLanguage &&
              payload['level'] == descriptor.level;
          final audit = _bundledRepository.auditContentPack(payload);
          if (matchesDescriptor && audit.isPublishable) {
            final rawWords = payload['words'] as List<dynamic>;
            final words = rawWords
                .map((item) => StudyWord.fromJson(
                      Map<String, dynamic>.from(item as Map),
                    ))
                .toList(growable: false);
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

    final source = await rootBundle.loadString(descriptor.assetPath);
    final payload = Map<String, dynamic>.from(
      jsonDecode(source) as Map,
    );
    final rawWords = payload['words'] as List<dynamic>;
    final words = rawWords
        .map((item) => StudyWord.fromJson(
              Map<String, dynamic>.from(item as Map),
            ))
        .toList(growable: false);
    return DeliveredStudyContentPack(
      words: List.unmodifiable(words),
      origin: StudyContentOrigin.bundled,
      contentId: descriptor.contentId,
    );
  }
}
