import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/features/speaking/presentation/speaking_audio_controls.dart';
import 'package:wordmaster/features/speaking/data/speaking_audio_service.dart';

class FakeSpeakingAudioService implements SpeakingAudioService {
  bool permissionGranted = true;
  bool recording = false;
  bool saved = false;
  int permissionRequests = 0;
  int playCalls = 0;
  int deleteCalls = 0;
  int disposeCalls = 0;

  @override
  bool get isRecording => recording;

  @override
  bool get hasRecording => saved;

  @override
  Future<bool> start(String promptId) async {
    permissionRequests++;
    if (!permissionGranted) return false;
    recording = true;
    return true;
  }

  @override
  Future<void> stop() async {
    recording = false;
    saved = true;
  }

  @override
  Future<void> play() async {
    playCalls++;
  }

  @override
  Future<void> stopPlayback() async {}

  @override
  Future<void> delete() async {
    saved = false;
    deleteCalls++;
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    recording = false;
    saved = false;
  }
}

void main() {
  testWidgets('does not request microphone permission until explicit consent',
      (tester) async {
    final service = FakeSpeakingAudioService();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SpeakingAudioControls(
          promptId: 'a1-introduction',
          audioService: service,
        ),
      ),
    ));

    expect(service.permissionRequests, 0);
    await tester.tap(find.text('Ses kaydını başlat'));
    await tester.pumpAndSettle();
    expect(service.permissionRequests, 0);
    expect(find.text('Ses kaydı hakkında'), findsOneWidget);

    await tester.tap(find.text('Devam et'));
    await tester.pumpAndSettle();
    expect(service.permissionRequests, 1);
    expect(find.text('Kaydı durdur'), findsOneWidget);

    await tester.tap(find.text('Kaydı durdur'));
    await tester.pumpAndSettle();
    expect(find.text('Kaydı dinle'), findsOneWidget);

    await tester.tap(find.text('Kaydı sil'));
    await tester.pumpAndSettle();
    expect(service.deleteCalls, 1);
    expect(find.text('Kaydı dinle'), findsNothing);
  });

  testWidgets('permission denial leaves the lesson usable', (tester) async {
    final service = FakeSpeakingAudioService()..permissionGranted = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SpeakingAudioControls(
          promptId: 'a1-introduction',
          audioService: service,
        ),
      ),
    ));

    await tester.tap(find.text('Ses kaydını başlat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Devam et'));
    await tester.pumpAndSettle();

    expect(find.text('Ses kaydını başlat'), findsOneWidget);
    expect(find.textContaining('Mikrofon izni verilmedi'), findsOneWidget);
  });
}
