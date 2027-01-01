import 'package:flutter/material.dart';

import '../../../models/listening_content.dart';
import '../application/listening_audio_controller.dart';

class ListeningAudioControls extends StatefulWidget {
  const ListeningAudioControls({
    super.key,
    required this.exercise,
  });

  final ListeningExercise exercise;

  @override
  State<ListeningAudioControls> createState() =>
      _ListeningAudioControlsState();
}

class _ListeningAudioControlsState extends State<ListeningAudioControls>
    with WidgetsBindingObserver {
  late final ListeningAudioController _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = ListeningAudioController();
    _controller.load(widget.exercise.audioAsset, level: widget.exercise.level);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _controller.pausePlayback();
    }
  }

  @override
  void didUpdateWidget(covariant ListeningAudioControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.exercise.audioAsset != widget.exercise.audioAsset ||
        oldWidget.exercise.level != widget.exercise.level) {
      _controller.load(
        widget.exercise.audioAsset,
        level: widget.exercise.level,
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  String _formatDuration(Duration? duration) {
    final seconds = (duration ?? Duration.zero).inSeconds;
    final minutes = seconds ~/ 60;
    return '$minutes:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final duration = _controller.duration ?? Duration.zero;
        final position = _controller.position;
        final maximum = duration.inMilliseconds.toDouble();
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.headphones_outlined),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Dinleme kaydı',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(_formatDuration(duration)),
                  ],
                ),
                const SizedBox(height: 8),
                if (_controller.errorMessage != null)
                  Text(
                    _controller.errorMessage!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  )
                else if (_controller.isLoading)
                  const LinearProgressIndicator()
                else
                  Row(
                    children: [
                      IconButton.filled(
                        tooltip: _controller.isPlaying ? 'Duraklat' : 'Oynat',
                        onPressed: _controller.isLoaded
                            ? _controller.togglePlayback
                            : null,
                        icon: Icon(_controller.isPlaying
                            ? Icons.pause
                            : Icons.play_arrow),
                      ),
                      IconButton(
                        tooltip: 'Baştan dinle',
                        onPressed: _controller.isLoaded
                            ? _controller.replay
                            : null,
                        icon: const Icon(Icons.replay),
                      ),
                      Expanded(
                        child: StreamBuilder<Duration>(
                          stream: _controller.positionStream,
                          initialData: position,
                          builder: (context, snapshot) {
                            final value = (snapshot.data ?? Duration.zero)
                                .inMilliseconds
                                .clamp(0, duration.inMilliseconds)
                                .toDouble();
                            return Slider(
                              value: maximum == 0 ? 0 : value,
                              max: maximum <= 0 ? 1 : maximum,
                              onChanged: !_controller.isLoaded || maximum <= 0
                                  ? null
                                  : (milliseconds) => _controller.seek(
                                        Duration(
                                          milliseconds: milliseconds.round(),
                                        ),
                                      ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                Row(
                  children: [
                    const Text('Konuşma hızı'),
                    const SizedBox(width: 12),
                    DropdownButton<double>(
                      value: _controller.playbackSpeed,
                      underline: const SizedBox.shrink(),
                      items: ListeningAudioController.supportedPlaybackSpeeds
                          .map((speed) => DropdownMenuItem<double>(
                                value: speed,
                                child: Text('${speed}x'),
                              ))
                          .toList(growable: false),
                      onChanged: !_controller.isLoaded
                          ? null
                          : (speed) {
                              if (speed != null) {
                                _controller.setPlaybackSpeed(speed);
                              }
                            },
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_formatDuration(position)),
                    Text('Tekrar: ${_controller.replayCount}'),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
