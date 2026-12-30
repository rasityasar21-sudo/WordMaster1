import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// AI-powered English tutor. Requests are sent to a protected Supabase Edge Function;
/// provider credentials are never stored in the mobile application.
class AiTutorScreen extends StatefulWidget {
  const AiTutorScreen({super.key, required this.client});

  final SupabaseClient client;

  @override
  State<AiTutorScreen> createState() => _AiTutorScreenState();
}

class _AiTutorScreenState extends State<AiTutorScreen> {
  final _inputController = TextEditingController();
  String _level = 'A2';
  String _mode = 'explain';
  String? _answer;
  String? _error;
  bool _loading = false;

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  Future<void> _askTutor() async {
    final input = _inputController.text.trim();
    if (input.isEmpty || _loading) return;
    if (input.length > 80) {
      setState(() => _error = 'En fazla 80 karakter girebilirsin.');
      return;
    }
    if (widget.client.auth.currentSession == null) {
      setState(() => _error = 'AI koçunu kullanmak için hesabına giriş yapmalısın.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _answer = null;
    });
    try {
      final response = await widget.client.functions.invoke(
        'word-coach',
        body: {'word': input, 'level': _level, 'mode': _mode},
      );
      final data = response.data;
      if (data is! Map || data['answer'] is! String) {
        throw const FormatException('AI yanıtı beklenen biçimde değil.');
      }
      if (!mounted) return;
      setState(() => _answer = (data['answer'] as String).trim());
    } on FunctionException catch (error) {
      if (!mounted) return;
      final details = error.details;
      setState(() => _error = details is Map && details['error'] is String
          ? details['error'] as String
          : 'AI hizmetine şu anda ulaşılamıyor. Biraz sonra tekrar dene.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _error =
          'Yanıt alınamadı. İnternet bağlantını ve AI sunucu ayarlarını kontrol et.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasSession = widget.client.auth.currentSession != null;
    return Scaffold(
      appBar: AppBar(title: const Text('AI İngilizce koçu')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Kelimeleri ve İngilizce ifadeleri seviyene uygun şekilde öğren.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _inputController,
            maxLength: 80,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _askTutor(),
            decoration: const InputDecoration(
              labelText: 'Kelime veya kısa ifade',
              hintText: 'Örn. although, give up, I have been...',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.translate_rounded),
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _level,
            decoration: const InputDecoration(
              labelText: 'İngilizce seviyen',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'A1', child: Text('A1 • Başlangıç')),
              DropdownMenuItem(value: 'A2', child: Text('A2 • Temel')),
              DropdownMenuItem(value: 'B1', child: Text('B1 • Orta')),
              DropdownMenuItem(value: 'B2', child: Text('B2 • Orta üstü')),
              DropdownMenuItem(value: 'C1', child: Text('C1 • İleri')),
              DropdownMenuItem(value: 'C2', child: Text('C2 • Yetkin')),
            ],
            onChanged: _loading ? null : (value) {
              if (value != null) setState(() => _level = value);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _mode,
            decoration: const InputDecoration(
              labelText: 'Çalışma türü',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'explain', child: Text('Anlam ve kullanımını açıkla')),
              DropdownMenuItem(value: 'examples', child: Text('Örnek cümleler oluştur')),
              DropdownMenuItem(value: 'practice', child: Text('Mini alıştırma hazırla')),
            ],
            onChanged: _loading ? null : (value) {
              if (value != null) setState(() => _mode = value);
            },
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _loading ? null : _askTutor,
            icon: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_awesome_rounded),
            label: Text(_loading ? 'Hazırlanıyor...' : 'AI ile çalış'),
          ),
          if (!hasSession)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text('AI koçu için giriş yapılmış bir hesap gerekir.'),
            ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          if (_answer != null) ...[
            const SizedBox(height: 20),
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: SelectableText(
                  _answer!,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
