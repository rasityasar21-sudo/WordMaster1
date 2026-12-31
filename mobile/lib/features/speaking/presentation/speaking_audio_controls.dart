import 'dart:async';

import 'package:flutter/material.dart';

import '../data/speaking_audio_service.dart';

class SpeakingAudioControls extends StatefulWidget {
  const SpeakingAudioControls({
    super.key,
    required this.promptId,
    this.audioService,
  });

  final String promptId;
  final SpeakingAudioService? audioService;

  @override
  State<SpeakingAudioControls> createState() => _SpeakingAudioControlsState();
}

class _SpeakingAudioControlsState extends State<SpeakingAudioControls>
    with WidgetsBindingObserver {
  late final SpeakingAudioService _audio =
      widget.audioService ?? LocalSpeakingAudioService();
  bool _busy = false;
  bool _recording = false;
  bool _hasRecording = false;
  bool _playing = false;
  bool _appIsResumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appIsResumed = state == AppLifecycleState.resumed;
    if (!_appIsResumed) {
      unawaited(_stopForInterruption());
    }
  }

  Future<void> _stopForInterruption() async {
    if (_recording) {
      await _stopRecording();
    }
    if (_playing) {
      await _audio.stopPlayback();
      if (mounted) setState(() => _playing = false);
    }
  }

  Future<void> _startRecording() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ses kaydı hakkında'),
        content: const Text(
          'Mikrofon yalnızca kayıt başlattığında kullanılır. Ses kaydı '
          'bu cihazda, uygulamanın özel alanında tutulur ve sunucuya '
          'gönderilmez. Bu ilk sürümde kayıt, bu konu ekranından '
          'çıktığında otomatik silinir. İstediğin zaman kendin de silebilirsin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Devam et'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;

    setState(() => _busy = true);
    try {
      var started = await _audio.start(widget.promptId);
      if (started && !_appIsResumed) {
        await _audio.stop();
        started = false;
      }
      if (!mounted) return;
      setState(() {
        _recording = started;
        _hasRecording = _audio.hasRecording;
        _busy = false;
      });
      if (!started) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Mikrofon izni verilmedi. Kaydetmeden konuşma pratiğine devam edebilirsin.',
            ),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kayıt başlatılamadı. Tekrar deneyebilirsin.')),
      );
    }
  }

  Future<void> _stopRecording() async {
    if (!_recording || _busy) return;
    setState(() => _busy = true);
    try {
      await _audio.stop();
      if (!mounted) return;
      setState(() {
        _recording = false;
        _hasRecording = _audio.hasRecording;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _recording = false;
        _busy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kayıt tamamlanamadı; yeniden deneyebilirsin.')),
      );
    }
  }

  Future<void> _playRecording() async {
    if (_busy || !_hasRecording) return;
    setState(() {
      _busy = true;
      _playing = true;
    });
    try {
      await _audio.play();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kayıt oynatılamadı.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _playing = false;
          _busy = false;
        });
      }
    }
  }

  Future<void> _deleteRecording() async {
    if (_busy || !_hasRecording) return;
    setState(() => _busy = true);
    try {
      await _audio.delete();
      if (!mounted) return;
      setState(() {
        _hasRecording = false;
        _playing = false;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kayıt silinemedi. Tekrar deneyebilirsin.')),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_audio.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'İsteğe bağlı ses kaydı',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Kendini dinleyerek konuşma akışını kontrol edebilirsin. '
              'Kayıt zorunlu değildir; bu konu ekranından çıkınca otomatik silinir.',
            ),
            const SizedBox(height: 12),
            if (_recording)
              FilledButton.icon(
                onPressed: _busy ? null : _stopRecording,
                icon: const Icon(Icons.stop_circle_outlined),
                label: const Text('Kaydı durdur'),
              )
            else
              FilledButton.icon(
                onPressed: _busy ? null : _startRecording,
                icon: const Icon(Icons.mic_none),
                label: const Text('Ses kaydını başlat'),
              ),
            if (_hasRecording) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _playRecording,
                    icon: Icon(_playing ? Icons.graphic_eq : Icons.play_arrow),
                    label: Text(_playing ? 'Dinleniyor...' : 'Kaydı dinle'),
                  ),
                  TextButton.icon(
                    onPressed: _busy ? null : _deleteRecording,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Kaydı sil'),
                  ),
                ],
              ),
            ],
            if (_busy) ...[
              const SizedBox(height: 8),
              const LinearProgressIndicator(),
            ],
          ],
        ),
      ),
    );
  }
}
