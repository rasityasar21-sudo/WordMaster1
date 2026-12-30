import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wordmaster/data/event_recording_progress_repository.dart';
import 'package:wordmaster/data/progress_sync_event.dart';
import 'package:wordmaster/learning_engine.dart';
import 'package:wordmaster/progress_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('records successful learning results in local event outbox', () async {
    final preferences = await SharedPreferences.getInstance();
    final repository = await EventRecordingProgressRepository.create(
      InMemoryProgressRepository(), preferences,
    );
    await repository.recordLearningResult(
      sessionId: 'session-1',
      activity: LearningActivityType.vocabularyLesson,
      itemsCompleted: 5,
      correctAnswers: 3,
      completedAt: DateTime.utc(2026, 12, 30),
    );
    final events = await repository.loadEvents();
    expect(events, hasLength(1));
    expect(events.single.type, 'learning_result_recorded');
    expect(events.single.payload['correctAnswers'], 3);
  });

  test('uses a stable installation ID across repository recreation', () async {
    final preferences = await SharedPreferences.getInstance();
    final first = await EventRecordingProgressRepository.create(
      InMemoryProgressRepository(), preferences,
    );
    await first.recordLearningResult(
      sessionId: 'session-1', activity: LearningActivityType.grammarLesson,
      itemsCompleted: 2, correctAnswers: 2,
      completedAt: DateTime.utc(2026, 12, 30),
    );
    final firstDevice = (await first.loadEvents()).single.deviceId;
    final second = await EventRecordingProgressRepository.create(
      InMemoryProgressRepository(), preferences,
    );
    await second.recordLearningResult(
      sessionId: 'session-2', activity: LearningActivityType.grammarLesson,
      itemsCompleted: 1, correctAnswers: 1,
      completedAt: DateTime.utc(2026, 12, 30),
    );
    final deviceIds = (await second.loadEvents()).map((e) => e.deviceId).toSet();
    expect(deviceIds, {firstDevice});
  });

  test('does not create a duplicate learning event for repeated session ID', () async {
    final preferences = await SharedPreferences.getInstance();
    final repository = await EventRecordingProgressRepository.create(
      InMemoryProgressRepository(), preferences,
    );
    Future<void> record() => repository.recordLearningResult(
      sessionId: 'same-session',
      activity: LearningActivityType.vocabularyReview,
      itemsCompleted: 1, correctAnswers: 1,
      completedAt: DateTime.utc(2026, 12, 30),
    );
    await record();
    await record();
    final events = await repository.loadEvents();
    expect(events, hasLength(1));
    expect(events.single, isA<ProgressSyncEvent>());
  });
}