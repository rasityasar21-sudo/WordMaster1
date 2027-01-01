import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

/// Owns one listening audio source and exposes playback state to the UI.
class ListeningAudioController extends ChangeNotifier {
  ListeningAudioController({AudioPlayer? player})
      : _player = player ?? AudioPlayer() {
    _playerStateSubscription = _player.playerStateStream.listen((state) {
      if (_disposed) return;
      _isPlaying = state.playing;
      _isCompleted = state.processingState == ProcessingState.completed;
      notifyListeners();
    });
    _errorSubscription = _player.errorStream.listen((error) {
      if (_disposed) return;
      _errorMessage = error.message;
      notifyListeners();
    });
  }

  final AudioPlayer _player;
  late final StreamSubscription<PlayerState> _playerStateSubscription;
  late final StreamSubscription<PlayerException> _errorSubscription;

  bool _isLoading = false;
  bool _isLoaded = false;
  bool _isPlaying = false;
  bool _isCompleted = false;
  String? _errorMessage;
  int _playCount = 0;
  int _replayCount = 0;
  double _playbackSpeed = 1.0;
  int _loadRequestId = 0;
  Future<void> _loadQueue = Future<void>.value();
  bool _disposed = false;

  static const supportedPlaybackSpeeds = <double>[0.75, 1.0, 1.25];

  bool get isLoading => _isLoading;
  bool get isLoaded => _isLoaded;
  bool get isPlaying => _isPlaying;
  bool get isCompleted => _isCompleted;
  String? get errorMessage => _errorMessage;
  int get playCount => _playCount;
  int get replayCount => _replayCount;
  double get playbackSpeed => _playbackSpeed;
  Duration get position => _player.position;
  Duration? get duration => _player.duration;
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;

  static bool isSafeBundledAudioPath(String path, {required String level}) {
    final normalizedLevel = level.trim().toLowerCase();
    if (!RegExp(r'^[a-c][1-2]$').hasMatch(normalizedLevel)) return false;
    final safePath = RegExp(
      r'^assets/audio/en/' +
          normalizedLevel +
          r'/[a-z0-9][a-z0-9_-]*\.(mp3|m4a|wav)$',
    );
    return safePath.hasMatch(path);
  }

  Future<void> load(String assetPath, {required String level}) async {
    // Every request supersedes the previous one, including rejected paths.
    // Otherwise an older in-flight load could mark itself ready after an
    // invalid newer request has already been received.
    final requestId = ++_loadRequestId;
    if (!isSafeBundledAudioPath(assetPath, level: level)) {
      _isLoading = false;
      _isLoaded = false;
      _isPlaying = false;
      _isCompleted = false;
      _errorMessage = 'Ses dosyası yolu geçersiz.';
      notifyListeners();

      // Stop any previously loaded exercise as part of the same serialized
      // queue. An invalid replacement must never leave old audio playing.
      final stopOperation = _loadQueue.then((_) async {
        if (_disposed || requestId != _loadRequestId) return;
        await _player.stop();
      });
      _loadQueue = stopOperation.then<void>(
        (_) {},
        onError: (Object _) {},
      );
      try {
        await stopOperation;
      } catch (_) {
        // The invalid-path error remains the most useful message to display.
      }
      return;
    }

    _isLoading = true;
    _isLoaded = false;
    _isPlaying = false;
    _isCompleted = false;
    _playbackSpeed = 1.0;
    _errorMessage = null;
    notifyListeners();

    // Serialize source changes: just_audio must not receive overlapping
    // setAsset calls when a widget switches exercises during an active load.
    final operation = _loadQueue.then((_) async {
      if (_disposed || requestId != _loadRequestId) return;
      await _player.setSpeed(1.0);
      if (_disposed || requestId != _loadRequestId) return;
      await _player.setAsset(assetPath);
      if (_disposed || requestId != _loadRequestId) return;
      _isLoaded = true;
    });

    _loadQueue = operation.then<void>(
      (_) {},
      onError: (Object _) {},
    );

    try {
      await operation;
    } catch (_) {
      if (_disposed || requestId != _loadRequestId) return;
      _isLoaded = false;
      _errorMessage = 'Ses dosyası yüklenemedi. Lütfen daha sonra tekrar dene.';
    } finally {
      if (!_disposed && requestId == _loadRequestId) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> togglePlayback() async {
    if (!_isLoaded || _isLoading) return;
    if (_isPlaying) {
      await _player.pause();
      return;
    }
    if (_isCompleted) await _player.seek(Duration.zero);
    _playCount++;
    unawaited(_startPlayback());
  }

  /// Stops playback when the app is no longer in the foreground.
  Future<void> pausePlayback() async {
    if (_disposed || !_player.playing) return;
    try {
      await _player.pause();
    } catch (_) {
      if (_disposed) return;
      _errorMessage = 'Ses duraklatılamadı.';
      notifyListeners();
    }
  }

  Future<void> replay() async {
    if (!_isLoaded || _isLoading) return;
    if (_playCount > 0) _replayCount++;
    await _player.seek(Duration.zero);
    _playCount++;
    unawaited(_startPlayback());
  }


  Future<void> _startPlayback() async {
    try {
      await _player.play();
    } catch (_) {
      // Playback can fail after the owning screen has already been disposed.
      if (_disposed) return;
      _isPlaying = false;
      _errorMessage = 'Ses oynatılamadı. Tekrar deneyebilirsin.';
      notifyListeners();
    }
  }

  Future<void> setPlaybackSpeed(double speed) async {
    if (!_isLoaded ||
        _isLoading ||
        !supportedPlaybackSpeeds.contains(speed) ||
        _playbackSpeed == speed) {
      return;
    }

    // Playback-speed changes share the source-operation queue. This prevents
    // setSpeed from racing with a new setAsset request during fast navigation.
    final requestId = _loadRequestId;
    final operation = _loadQueue.then((_) async {
      if (_disposed ||
          requestId != _loadRequestId ||
          !_isLoaded ||
          _isLoading) {
        return;
      }
      await _player.setSpeed(speed);
      if (_disposed || requestId != _loadRequestId) return;
      _playbackSpeed = speed;
      notifyListeners();
    });
    _loadQueue = operation.then<void>(
      (_) {},
      onError: (Object _) {},
    );

    try {
      await operation;
    } catch (_) {
      if (_disposed || requestId != _loadRequestId) return;
      _errorMessage = 'Oynatma hızı değiştirilemedi.';
      notifyListeners();
    }
  }

  Future<void> seek(Duration target) async {
    if (!_isLoaded) return;
    final maximum = _player.duration ?? Duration.zero;
    final clamped = target < Duration.zero
        ? Duration.zero
        : target > maximum
            ? maximum
            : target;
    await _player.seek(clamped);
  }

  @override
  void dispose() {
    _disposed = true;
    _loadRequestId++;
    unawaited(_playerStateSubscription.cancel());
    unawaited(_errorSubscription.cancel());
    unawaited(_player.dispose());
    super.dispose();
  }
}
