class StudySessionClock {
  final Stopwatch _stopwatch = Stopwatch();
  Duration _accumulated = Duration.zero;

  void start() {
    _accumulated = Duration.zero;
    _stopwatch
      ..reset()
      ..start();
  }

  void pause() {
    if (_stopwatch.isRunning) {
      _accumulated += _stopwatch.elapsed;
      _stopwatch
        ..stop()
        ..reset();
    }
  }

  void restoreElapsed(Duration duration) {
    if (_stopwatch.isRunning) {
      throw StateError('Pause the study clock before restoring elapsed time.');
    }
    _accumulated = duration.isNegative ? Duration.zero : duration;
  }

  void resume() {
    if (!_stopwatch.isRunning) _stopwatch.start();
  }

  Duration get elapsed =>
      _accumulated + (_stopwatch.isRunning ? _stopwatch.elapsed : Duration.zero);
}
