import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/features/listening/application/listening_audio_controller.dart';

void main() {
  test('offers accessible listening playback speeds', () {
    expect(
      ListeningAudioController.supportedPlaybackSpeeds,
      equals([0.75, 1.0, 1.25]),
    );
  });

  group('ListeningAudioController audio path validation', () {
    test('accepts a bundled audio file for its matching CEFR level', () {
      expect(
        ListeningAudioController.isSafeBundledAudioPath(
          'assets/audio/en/a1/greetings.mp3',
          level: 'A1',
        ),
        isTrue,
      );
      expect(
        ListeningAudioController.isSafeBundledAudioPath(
          'assets/audio/en/c2/lecture.m4a',
          level: ' c2 ',
        ),
        isTrue,
      );
    });

    test('rejects traversal, wrong levels and unsupported extensions', () {
      for (final path in [
        'assets/audio/en/a1/../../private.mp3',
        'assets/audio/en/a2/wrong-level.mp3',
        'assets/audio/en/a1/recording.exe',
        'assets/audio/en/a1/subfolder/hidden.mp3',
        'assets/audio/en/a1/../private.mp3',
        'assets/audio/en/a1/.mp3',
        'assets/audio/en/a1/UPPERCASE.MP3',
        r'assets\audio\en\a1\recording.mp3',
      ]) {
        expect(
          ListeningAudioController.isSafeBundledAudioPath(path, level: 'A1'),
          isFalse,
          reason: path,
        );
      }
      expect(
        ListeningAudioController.isSafeBundledAudioPath(
          'assets/audio/en/a1/audio.mp3',
          level: 'C3',
        ),
        isFalse,
      );
    });
  });
}
