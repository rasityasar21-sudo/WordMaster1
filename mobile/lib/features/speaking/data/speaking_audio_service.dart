import 'dart:io';
import 'dart:math';

import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

abstract interface class SpeakingAudioService {
  bool get isRecording;
  bool get hasRecording;

  Future<bool> start(String promptId);
  Future<void> stop();
  Future<void> play();
  Future<void> stopPlayback();
  Future<void> delete();
  Future<void> dispose();
}

/// Stores one temporary speaking take in app-private storage.
/// The take is deliberately deleted when this service is disposed.
class LocalSpeakingAudioService implements SpeakingAudioService {
  LocalSpeakingAudioService({
    AudioRecorder? recorder,
    AudioPlayer? player,
  })  : _recorder = recorder ?? AudioRecorder(),
        _player = player ?? AudioPlayer();

  final AudioRecorder _recorder;
  final AudioPlayer _player;
  String? _activePath;
  String? _savedPath;

  @override
  bool get isRecording => _activePath != null;

  @override
  bool get hasRecording => _savedPath != null && File(_savedPath!).existsSync();

  Future<Directory> _recordingsDirectory() async {
    final support = await getApplicationSupportDirectory();
    final directory = Directory(p.join(support.path, 'speaking_recordings'));
    await directory.create(recursive: true);
    return directory;
  }

  @override
  Future<bool> start(String promptId) async {
    if (promptId.trim().isEmpty) {
      throw ArgumentError.value(promptId, 'promptId', 'Must not be blank.');
    }
    if (isRecording) return false;

    // Permission is requested only from the explicit Record button flow.
    if (!await _recorder.hasPermission()) return false;

    final directory = await _recordingsDirectory();
    final nonce = Random.secure().nextInt(1 << 32);
    final path = p.join(
      directory.path,
      'take_${DateTime.now().microsecondsSinceEpoch}_$nonce.m4a',
    );

    try {
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 96000,
          sampleRate: 44100,
          numChannels: 1,
        ),
        path: path,
      );
      _activePath = path;
      return true;
    } catch (_) {
      final partial = File(path);
      if (await partial.exists()) await partial.delete();
      rethrow;
    }
  }

  @override
  Future<void> stop() async {
    final active = _activePath;
    if (active == null) return;
    try {
      final returnedPath = await _recorder.stop();
      final completedPath = returnedPath ?? active;
      final file = File(completedPath);
      if (await file.exists() && await file.length() > 0) {
        final previous = _savedPath;
        _savedPath = completedPath;
        if (previous != null && previous != completedPath) {
          final oldFile = File(previous);
          if (await oldFile.exists()) await oldFile.delete();
        }
      } else {
        if (await file.exists()) await file.delete();
        _savedPath = null;
        throw StateError('The recording file is empty or unavailable.');
      }
    } finally {
      _activePath = null;
    }
  }

  @override
  Future<void> play() async {
    final path = _savedPath;
    if (path == null || !await File(path).exists()) {
      throw StateError('No saved speaking take is available.');
    }
    await _player.setFilePath(path);
    await _player.play();
  }

  @override
  Future<void> stopPlayback() => _player.stop();

  @override
  Future<void> delete() async {
    await stopPlayback();
    final path = _savedPath;
    _savedPath = null;
    if (path != null) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
  }

  @override
  Future<void> dispose() async {
    final active = _activePath;
    if (active != null) {
      try {
        await _recorder.cancel();
      } catch (_) {
        // Continue cleanup even if the platform recorder has already stopped.
      }
      _activePath = null;
      final file = File(active);
      if (await file.exists()) await file.delete();
    }
    try {
      await _player.dispose();
    } finally {
      await _recorder.dispose();
      // A take is session-only in this first release; never leave an orphan file.
      final saved = _savedPath;
      _savedPath = null;
      if (saved != null) {
        final file = File(saved);
        if (await file.exists()) await file.delete();
      }
    }
  }
}
