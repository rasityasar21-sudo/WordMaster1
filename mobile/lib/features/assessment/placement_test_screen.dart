import 'package:flutter/material.dart';

import 'placement_test.dart';

/// Pops with the recommended CEFR level, or null when abandoned.
class PlacementTestScreen extends StatefulWidget {
  const PlacementTestScreen({super.key, this.loader = loadPlacementQuestions});

  final Future<Map<String, List<PlacementQuestion>>> Function() loader;

  @override
  State<PlacementTestScreen> createState() => _PlacementTestScreenState();
}

class _PlacementTestScreenState extends State<PlacementTestScreen> {
  PlacementSession? _session;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final session = PlacementSession(await widget.loader());
      if (mounted) setState(() => _session = session);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    return Scaffold(
      appBar: AppBar(title: const Text('Seviye belirleme')),
      body: _failed
          ? const Center(child: Text('Sınav soruları yüklenemedi.'))
          : session == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: session.isFinished
                      ? _result(session.recommendedLevel!)
                      : _question(session),
                ),
    );
  }

  List<Widget> _question(PlacementSession session) => [
        Text('${session.level} soruları • ${session.answered + 1}. soru'),
        const SizedBox(height: 16),
        Text(session.question.prompt,
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        for (var i = 0; i < session.question.options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              onPressed: () => setState(() => session.answer(i)),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(session.question.options[i]),
              ),
            ),
          ),
        TextButton(
          onPressed: () => setState(() => session.answer(-1)),
          child: const Text('Bilmiyorum'),
        ),
      ];

  List<Widget> _result(String level) => [
        Text('Önerilen seviye: $level',
            style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        const Text(
          'Bu kısa test bir başlangıç tahminidir, resmî CEFR sertifikası '
          'değildir. Seviyeni istediğin zaman değiştirebilirsin.',
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(level),
          child: const Text('Bu seviyeyi kullan'),
        ),
      ];
}
