import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wordmaster/progress_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('daily study duration survives repository recreation', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final firstRepository =
        await SharedPreferencesProgressRepository.create(preferences);

    await firstRepository.recordStudyDuration(
      sessionId: 'session-persistence-check',
      duration: const Duration(minutes: 7, seconds: 15),
      completedAt: DateTime(2026, 12, 30, 19),
    );

    final recreatedRepository =
        await SharedPreferencesProgressRepository.create(preferences);
    final restored = await recreatedRepository.load();

    expect(restored.studySecondsFor(DateTime(2026, 12, 30)), 435);
    expect(
      restored.recordedStudySessionIds,
      contains('session-persistence-check'),
    );
  });
}
