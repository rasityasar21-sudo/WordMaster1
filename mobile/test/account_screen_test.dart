// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/data/auth_repository.dart';
import 'package:wordmaster/features/account/presentation/account_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _FakeAuthRepository implements AuthRepository {
  @override
  User? get currentUser => null;

  @override
  Stream<AuthState> get authStateChanges => const Stream<AuthState>.empty();

  @override
  Future<void> signIn({required String email, required String password}) async {}

  @override
  Future<void> signOut() async {}

  @override
  Future<void> signUp({required String email, required String password}) async {}
}

void main() {
  testWidgets('account screen switches between sign-in and sign-up',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AccountScreen(repository: _FakeAuthRepository()),
      ),
    );

    expect(find.text('Giriş yap'), findsOneWidget);
    await tester.tap(find.text('Yeni misin? Hesap oluştur'));
    await tester.pumpAndSettle();

    expect(find.text('Hesap oluştur'), findsOneWidget);
    expect(find.text('Zaten hesabın var mı? Giriş yap'), findsOneWidget);
  });

  testWidgets('account screen validates email and password locally',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AccountScreen(repository: _FakeAuthRepository()),
      ),
    );

    await tester.tap(find.text('Giriş yap'));
    await tester.pumpAndSettle();

    expect(
      find.text('Geçerli bir e-posta ve en az 8 karakterli şifre gir.'),
      findsOneWidget,
    );
  });
}
