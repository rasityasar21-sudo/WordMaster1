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
            initialValue: _level,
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
            initialValue: _mode,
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


/// Shown when the app has not been connected to a Supabase AI environment.
class AiTutorSetupScreen extends StatelessWidget {
  const AiTutorSetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('AI İngilizce koçu')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Icon(Icons.auto_awesome_rounded,
              size: 42, color: theme.colorScheme.primary),
          const SizedBox(height: 12),
          Text('AI altyapısı hazır, bağlantı bekliyor',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              )),
          const SizedBox(height: 8),
          const Text(
            'WordMaster içinde AI koç ekranı ve güvenli sunucu fonksiyonu '
            'hazırlandı. Ancak bu uygulama henüz bir Supabase projesine '
            'bağlanmadığı için şu anda gerçek AI yanıtı veremez. Sahte veya '
            'önceden yazılmış yanıt gösterilmez.',
          ),
          const SizedBox(height: 20),
          Text('Tamamlanan uygulama işleri',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              )),
          const SizedBox(height: 10),
          const _AiSetupStep(
            number: '✓',
            title: 'AI koç ekranı',
            detail: 'Kelime açıklama, örnek cümle ve mini alıştırma modları.',
          ),
          const _AiSetupStep(
            number: '✓',
            title: 'Güvenli sunucu bağlantısı',
            detail: 'OpenAI anahtarı mobil uygulamaya konulmaz; sunucuda tutulur.',
          ),
          const _AiSetupStep(
            number: '✓',
            title: 'Kullanıcı doğrulama ve kota',
            detail: 'İstekler oturumla doğrulanır ve kullanıcı başına günlük sınır uygulanır.',
          ),
          const Divider(height: 28),
          Text('Gerçek AI’ı etkinleştirmek için gerekenler',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              )),
          const SizedBox(height: 10),
          const _AiSetupStep(
            number: '1',
            title: 'Supabase projesi',
            detail: 'WordMaster için bir Supabase projesi oluşturulup proje bağlantı bilgileri alınmalı.',
          ),
          const _AiSetupStep(
            number: '2',
            title: 'Sunucu AI anahtarı',
            detail: 'OpenAI API anahtarı Supabase sunucu secret alanına eklenmeli. Anahtarı sohbete veya GitHub’a gönderme.',
          ),
          const _AiSetupStep(
            number: '3',
            title: 'Dağıtım ve uygulama bağlantısı',
            detail: 'Veritabanı migration’ı ve word-coach fonksiyonu dağıtılmalı; mobil uygulama aynı projenin URL ve publishable key bilgileriyle derlenmeli.',
          ),
          const SizedBox(height: 12),
          Card(
            elevation: 0,
            color: theme.colorScheme.surfaceContainerHighest,
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Bu adımlar özel hesap erişimi ve proje bilgileri gerektirir. '
                'Kod tarafındaki hazırlıkları ben yapabilirim; hesap oluşturma '
                've gizli anahtar ekleme işlemleri hesap sahibinin kontrolünde kalır.',
              ),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Öğrenmeye dön'),
          ),
          const SizedBox(height: 8),
          Text(
            'Ayrıntılı teknik kurulum adımları docs/AI_TUTOR_SETUP.md dosyasında bulunur.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _AiSetupStep extends StatelessWidget {
  const _AiSetupStep({
    required this.number,
    required this.title,
    required this.detail,
  });

  final String number;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 16,
            child: Text(number),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                )),
                const SizedBox(height: 3),
                Text(detail),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
