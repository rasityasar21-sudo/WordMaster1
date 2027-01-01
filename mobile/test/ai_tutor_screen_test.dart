import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wordmaster/features/ai/presentation/ai_tutor_screen.dart';

void main() {
  testWidgets('AI tutor explains that a signed-in session is required',
      (tester) async {
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-publishable-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    addTearDown(client.dispose);

    await tester.pumpWidget(
      MaterialApp(home: AiTutorScreen(client: client)),
    );

    expect(find.text('AI İngilizce koçu'), findsOneWidget);
    expect(find.text('İngilizce seviyen'), findsOneWidget);
    expect(find.text('Çalışma türü'), findsOneWidget);
    expect(find.text('Anlam ve kullanımını açıkla'), findsOneWidget);
    await tester.tap(find.text('Anlam ve kullanımını açıkla'));
    await tester.pump();
    expect(find.text('Örnek cümleler oluştur'), findsOneWidget);
    expect(find.text('Mini alıştırma hazırla'), findsOneWidget);
    await tester.tap(find.text('Örnek cümleler oluştur'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(
      find.byType(TextField),
      'although',
    );
    await tester.tap(find.text('AI ile çalış'));
    await tester.pump();

    expect(
      find.text('AI koçunu kullanmak için hesabına giriş yapmalısın.'),
      findsOneWidget,
    );
  });
}
