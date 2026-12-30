import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/learning_session_clock.dart';

void main() {
  test('clock excludes time while paused', () async {
    final clock = StudySessionClock()..start();
    await Future<void>.delayed(const Duration(milliseconds: 40));
    clock.pause();
    final pausedAt = clock.elapsed;

    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(clock.elapsed, pausedAt);

    clock.resume();
    await Future<void>.delayed(const Duration(milliseconds: 40));
    clock.pause();

    expect(clock.elapsed.inMilliseconds, greaterThanOrEqualTo(60));
    expect(clock.elapsed.inMilliseconds, lessThan(200));
  });
}
