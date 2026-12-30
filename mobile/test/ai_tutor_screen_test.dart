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
    );
    addTearDown(client.dispose);

    await tester.pumpWidget(
      MaterialApp(home: AiTutorScreen(client: client)),
    );

    expect(find.text('AI İngilizce koçu'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField),
      'although',
    );
    await tester.tap(find.text('AI ile çalış'));
    await tester.pumpAndSettle();

    expect(
      find.text('AI koçunu kullanmak için hesabına giriş yapmalısın.'),
      findsOneWidget,
    );
  });
}
