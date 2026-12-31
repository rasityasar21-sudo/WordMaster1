import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../learning_engine.dart';
import '../progress_repository.dart';
import 'progress_sync_event.dart';

/// Decorates the local progress store with a durable append-only event outbox.
class EventRecordingProgressRepository implements ProgressRepository {
  EventRecordingProgressRepository._(this._delegate, this._preferences, this._deviceId);

  static const _eventsKey = 'wordmaster.progress_events.v1';
  static const _deviceKey = 'wordmaster.installation_id.v1';
  final ProgressRepository _delegate;
  final SharedPreferences _preferences;
  final String _deviceId;

  static Future<EventRecordingProgressRepository> create(
    ProgressRepository delegate, SharedPreferences preferences,
  ) async {
    var deviceId = preferences.getString(_deviceKey);
    if (deviceId == null || deviceId.isEmpty) {
      deviceId = _randomId();
      await preferences.setString(_deviceKey, deviceId);
    }
    return EventRecordingProgressRepository._(delegate, preferences, deviceId);
  }

  static String _randomId() {
    final random = Random.secure();
    return List<int>.generate(16, (_) => random.nextInt(256))
        .map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  }

  Future<void> _append(String type, Map<String, Object?> payload) async {
    final raw = _preferences.getString(_eventsKey);
    final events = raw == null ? <Map<String, dynamic>>[] :
        (jsonDecode(raw) as List<dynamic>).cast<Map<String, dynamic>>();
    events.add(ProgressSyncEvent(
      id: _randomId(),
      deviceId: _deviceId,
      type: type,
      occurredAt: DateTime.now().toUtc(),
      payload: payload,
    ).toJson());
    final saved = await _preferences.setString(_eventsKey, jsonEncode(events));
    if (!saved) throw StateError('Progress event could not be saved locally.');
  }

  Future<List<ProgressSyncEvent>> loadEvents() async {
    final raw = _preferences.getString(_eventsKey);
    if (raw == null) return const [];
    final values = jsonDecode(raw) as List<dynamic>;
    return List.unmodifiable(values.map((value) =>
      ProgressSyncEvent.fromJson(Map<String, dynamic>.from(value as Map))));
  }

  @override
  Future<LearnerProgress> load() => _delegate.load();

  @override
  Future<void> saveWordReview(WordReviewState state) async {
    await _delegate.saveWordReview(state);
    await _append('word_review_saved', {
      'wordId': state.wordId,
      'repetitions': state.repetitions,
      'intervalDays': state.intervalDays,
      'easeFactor': state.easeFactor,
      'dueAt': state.dueAt?.toUtc().toIso8601String(),
      'lastReviewedAt': state.lastReviewedAt?.toUtc().toIso8601String(),
      'correctCount': state.correctCount,
      'againCount': state.againCount,
    });
  }

  @override
  Future<LearnerProgress> recordStudyDuration({
    required String sessionId, required Duration duration, required DateTime completedAt,
  }) async {
    final before = await _delegate.load();
    final result = await _delegate.recordStudyDuration(
      sessionId: sessionId, duration: duration, completedAt: completedAt,
    );
    if (!before.recordedStudySessionIds.contains(sessionId) && duration.inSeconds > 0) {
      await _append('study_duration_recorded', {
        'sessionId': sessionId,
        'seconds': duration.inSeconds.clamp(0, 86400),
        'completedAt': completedAt.toUtc().toIso8601String(),
      });
    }
    return result;
  }

  @override
  Future<LearnerProgress> recordLearningResult({
    required String sessionId, required LearningActivityType activity,
    required int itemsCompleted, required int correctAnswers, required DateTime completedAt,
    String? grammarTopicId,
    Map<String, GrammarTopicPerformance> readingSkillResults = const {},
    Map<String, GrammarTopicPerformance> listeningSkillResults = const {},
  }) async {
    final before = await _delegate.load();
    final result = await _delegate.recordLearningResult(
      sessionId: sessionId, activity: activity, itemsCompleted: itemsCompleted,
      correctAnswers: correctAnswers, completedAt: completedAt,
      grammarTopicId: grammarTopicId,
      readingSkillResults: readingSkillResults,
      listeningSkillResults: listeningSkillResults,
    );
    if (!before.recordedLearningSessionIds.contains(sessionId)) {
      await _append('learning_result_recorded', {
        'sessionId': sessionId, 'activity': activity.name,
        'itemsCompleted': itemsCompleted, 'correctAnswers': correctAnswers,
        if (grammarTopicId != null && grammarTopicId.trim().isNotEmpty)
          'grammarTopicId': grammarTopicId.trim(),
        if (readingSkillResults.isNotEmpty)
          'readingSkillResults': readingSkillResults.map((key, value) => MapEntry(
            key,
            {'attempts': value.attempts, 'correct': value.correct},
          )),
        if (listeningSkillResults.isNotEmpty)
          'listeningSkillResults': listeningSkillResults.map((key, value) => MapEntry(
            key,
            {'attempts': value.attempts, 'correct': value.correct},
          )),
        'completedAt': completedAt.toUtc().toIso8601String(),
      });
    }
    return result;
  }

  @override
  Future<ActivityCompletion> completeActivity({
    required LearningActivityType activity, required String activityId,
    required DateTime completedAt,
  }) async {
    final result = await _delegate.completeActivity(
      activity: activity, activityId: activityId, completedAt: completedAt,
    );
    if (result.xpAwarded > 0) {
      await _append('activity_completed', {
        'activity': activity.name, 'activityId': activityId,
        'xpAwarded': result.xpAwarded,
        'completedAt': completedAt.toUtc().toIso8601String(),
      });
    }
    return result;
  }
}