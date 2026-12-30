// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../../data/auth_repository.dart';
import '../../../data/sqlite_progress_repository.dart';
import '../../../data/guest_progress_merge_preview.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({
    super.key,
    required this.repository,
    this.syncPendingEvents,
    this.previewGuestProgress,
    this.importGuestProgress,
  });

  final AuthRepository repository;
  final Future<int> Function()? syncPendingEvents;
  final Future<GuestProgressMergePreview> Function()? previewGuestProgress;
  final Future<int> Function()? importGuestProgress;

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
  bool _isPreviewingMerge = false;
  bool _isImportingMerge = false;
  GuestProgressMergePreview? _mergePreview;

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
        _message = 'Hesaptan çıkış yapıldı. Misafir profiline geçiliyor; hesap ilerlemen ayrı tutuluyor.';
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

  Future<void> _loadMergePreview() async {
    final preview = widget.previewGuestProgress;
    if (preview == null) return;
    setState(() {
      _isPreviewingMerge = true;
      _message = null;
      _mergePreview = null;
    });
    try {
      final result = await preview();
      if (!mounted) return;
      setState(() {
        _isPreviewingMerge = false;
        _mergePreview = result;
        _isError = !result.canMerge;
        _message = result.canMerge
            ? 'Aktarım önizlemesi hazır. Henüz hiçbir veri değiştirilmedi.'
            : 'Kayıt çakışması veya desteklenmeyen etkinlik bulundu. Güvenlik için aktarım durduruldu.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isPreviewingMerge = false;
        _isError = true;
        _message = 'Misafir ilerlemesi önizlenemedi. Verilerin değiştirilmedi.';
      });
    }
  }

  Future<void> _confirmGuestImport() async {
    final import = widget.importGuestProgress;
    final preview = _mergePreview;
    if (import == null || preview == null || !preview.canMerge) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('İlerlemeyi hesaba aktar?'),
        content: Text(
          '${preview.eventsToImport} yeni kayıt hesabına eklenecek. '
          'Mevcut hesap ilerlemen korunacak; misafir profilindeki kayıtlar silinmeyecek.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Aktarımı onayla'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _isImportingMerge = true;
      _message = null;
    });
    try {
      final imported = await import();
      if (!mounted) return;
      setState(() {
        _isImportingMerge = false;
        _mergePreview = null;
        _isError = false;
        _message = imported == 0
            ? 'Aktarılacak yeni kayıt bulunamadı.'
            : '$imported kayıt hesabına aktarıldı. Bulut eşitlemesi sıradaki denemede yapılacak.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isImportingMerge = false;
        _isError = true;
        _message = 'Aktarım tamamlanamadı. İki profilin kayıtları korundu; tekrar önizleme alabilirsin.';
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
                ? 'Hesap oluşturabilir veya mevcut hesabınla giriş yapabilirsin. Giriş yaptığında hesabına ait ayrı profil otomatik açılır. Misafir ilerlemen hesabına izinsiz aktarılmaz.'
                : '${user.email ?? 'Giriş yapılmış kullanıcı'}\nBu hesabın öğrenme verileri ayrı profilde saklanır. Hesaptan çıkınca misafir profiline dönersin.',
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
            if (widget.previewGuestProgress != null &&
                widget.importGuestProgress != null) ...[
              const SizedBox(height: 14),
              const Divider(),
              const Text(
                'Misafir ilerlemesini hesaba aktar',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              const Text(
                'Önce kayıtları incele. Aktarım yalnızca açık onayından sonra yapılır; misafir profilin silinmez.',
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _isPreviewingMerge || _isImportingMerge
                    ? null
                    : _loadMergePreview,
                icon: _isPreviewingMerge
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.preview_outlined),
                label: Text(_isPreviewingMerge
                    ? 'Kayıtlar inceleniyor...'
                    : 'Aktarım önizlemesini göster'),
              ),
              if (_mergePreview != null) ...[
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Yeni kayıt: ${_mergePreview!.eventsToImport}'),
                        Text('Zaten mevcut: ${_mergePreview!.duplicateEvents}'),
                        Text('Kelime tekrarları: ${_mergePreview!.wordReviews}'),
                        Text('Öğrenme oturumları: ${_mergePreview!.learningSessions}'),
                        Text('Çalışma oturumları: ${_mergePreview!.studySessions}'),
                        Text('Tamamlanan etkinlikler: ${_mergePreview!.activityCompletions}'),
                        Text('Çalışma süresi: ${(_mergePreview!.studySeconds / 60).round()} dakika'),
                        if (!_mergePreview!.canMerge)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text(
                              'Çakışma bulunduğu için aktarım kullanılamıyor.',
                              style: TextStyle(color: Colors.red),
                            ),
                          ),
                        if (_mergePreview!.canMerge &&
                            _mergePreview!.eventsToImport > 0) ...[
                          const SizedBox(height: 10),
                          FilledButton(
                            onPressed: _isImportingMerge
                                ? null
                                : _confirmGuestImport,
                            child: Text(_isImportingMerge
                                ? 'Aktarılıyor...'
                                : 'İncelendi, aktarıma devam et'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ],
            OutlinedButton(
              onPressed: _isBusy || _isSyncing || _isImportingMerge ? null : _signOut,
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
