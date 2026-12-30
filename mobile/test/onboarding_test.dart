import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/main.dart';

void main() {
  testWidgets('onboarding starts with learning language selection',
      (tester) async {
    await tester.pumpWidget(const WordMasterApp());
    await tester.pumpAndSettle();

    expect(find.text('Hangi dili öğrenmek istiyorsun?'), findsOneWidget);
    expect(find.text('İngilizce'), findsOneWidget);
    expect(find.text('Devam et'), findsOneWidget);
  });

  testWidgets('user can move from language selection to level selection',
      (tester) async {
    await tester.pumpWidget(const WordMasterApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('İngilizce'));
    await tester.tap(find.text('Devam et'));
    await tester.pumpAndSettle();

    expect(find.text('Mevcut seviyen nedir?'), findsOneWidget);
    expect(find.text('A1'), findsOneWidget);
    expect(find.text('C2'), findsOneWidget);
  });
}
