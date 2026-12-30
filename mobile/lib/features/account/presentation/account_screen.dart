// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../../data/auth_repository.dart';
import '../../../data/sqlite_progress_repository.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({
    super.key,
    required this.repository,
    this.syncPendingEvents,
  });

  final AuthRepository repository;
  final Future<int> Function()? syncPendingEvents;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSignUp = false;
  bool _isBusy = false;
  String? _message;
  bool _isError = false;
  bool _isSyncing = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (!email.contains('@') || password.length < 8) {
      setState(() {
        _message = 'Geçerli bir e-posta ve en az 8 karakterli şifre gir.';
        _isError = true;
      });
      return;
    }

    setState(() {
      _isBusy = true;
      _message = null;
    });
    try {
      if (_isSignUp) {
        await widget.repository.signUp(email: email, password: password);
      } else {
        await widget.repository.signIn(email: email, password: password);
      }
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _isError = false;
        _message = widget.repository.currentUser == null
            ? 'Hesap isteği alındı. E-posta doğrulaması gerekiyorsa gelen kutunu kontrol et.'
            : 'Hesabınla giriş yaptın.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _isError = true;
        _message = 'İşlem tamamlanamadı. Bilgilerini kontrol edip tekrar dene.';
      });
    }
  }

  Future<void> _syncNow() async {
    final sync = widget.syncPendingEvents;
    if (sync == null) return;
    setState(() {
      _isSyncing = true;
      _message = null;
    });
    try {
      final count = await sync();
      if (!mounted) return;
      setState(() {
        _isSyncing = false;
        _isError = false;
        _message = count == 0
            ? 'Gönderilmeyi bekleyen yeni kayıt yok.'
            : '$count öğrenme kaydı güvenli şekilde eşitlendi.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSyncing = false;
        _isError = true;
        _message = error is ProgressAccountMismatchException
            ? error.toString()
            : 'Senkronizasyon tamamlanamadı. Kayıtlar bu cihazda korunuyor; tekrar deneyebilirsin.';
      });
    }
  }

  Future<void> _signOut() async {
    setState(() => _isBusy = true);
    try {
      await widget.repository.signOut();
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _message = 'Hesaptan çıkış yapıldı. Bu cihazdaki yerel ilerlemen korunuyor.';
        _isError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _message = 'Çıkış yapılamadı. Tekrar dene.';
        _isError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.repository.currentUser;
    return Scaffold(
      appBar: AppBar(title: const Text('WordMaster hesabı')),
      body: ListView(
        padding: const EdgeInsets.all(22),
        children: [
          const Icon(Icons.cloud_sync_outlined, size: 54),
          const SizedBox(height: 14),
          Text(
            user == null ? 'İlerlemeni hesabına bağla' : 'Hesabın bağlı',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            user == null
                ? 'Hesap oluşturabilir veya mevcut hesabınla giriş yapabilirsin. Profil güvenliği için giriş yaptıktan ya da çıkış yaptıktan sonra uygulamayı yeniden başlat; misafir ilerlemesi hesabına izinsiz aktarılmaz.'
                : '${user.email ?? 'Giriş yapılmış kullanıcı'}\nBu hesap profili uygulama açılışında yüklenir. Hesap değiştirirsen profilin yenilenmesi için uygulamayı yeniden başlat.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          if (user == null) ...[
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                labelText: 'E-posta',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _passwordController,
              obscureText: true,
              autofillHints: [
                _isSignUp ? AutofillHints.newPassword : AutofillHints.password,
              ],
              decoration: const InputDecoration(
                labelText: 'Şifre (en az 8 karakter)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _isBusy ? null : _submit,
              child: _isBusy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_isSignUp ? 'Hesap oluştur' : 'Giriş yap'),
            ),
            TextButton(
              onPressed: _isBusy
                  ? null
                  : () => setState(() {
                        _isSignUp = !_isSignUp;
                        _message = null;
                      }),
              child: Text(
                _isSignUp
                    ? 'Zaten hesabın var mı? Giriş yap'
                    : 'Yeni misin? Hesap oluştur',
              ),
            ),
          ] else ...[
            if (widget.syncPendingEvents != null) ...[
              FilledButton.icon(
                onPressed: _isBusy || _isSyncing ? null : _syncNow,
                icon: _isSyncing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.cloud_upload_outlined),
                label: Text(_isSyncing ? 'Senkronize ediliyor...' : 'İlerlemeyi şimdi senkronize et'),
              ),
              const SizedBox(height: 10),
            ],
            OutlinedButton(
              onPressed: _isBusy || _isSyncing ? null : _signOut,
              child: const Text('Çıkış yap'),
            ),
          ],
          if (_message != null) ...[
            const SizedBox(height: 12),
            Text(
              _message!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _isError
                    ? Theme.of(context).colorScheme.error
                    : Theme.of(context).colorScheme.primary,
              ),
            ),
          ],
          const SizedBox(height: 24),
          Text(
            'Güvenlik: Şifreni kimseyle paylaşma. WordMaster ekibi senden şifreni mesajla istemez.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
