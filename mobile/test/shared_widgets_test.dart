// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/shared/widgets/choice_card.dart';
import 'package:wordmaster/shared/widgets/result_metric.dart';

void main() {
  testWidgets('choice card displays its content and handles selection taps',
      (tester) async {
    var tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChoiceCard(
            selected: true,
            title: 'English',
            subtitle: 'İngilizce',
            onTap: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('English'), findsOneWidget);
    expect(find.text('İngilizce'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);

    await tester.tap(find.byType(ListTile));
    expect(tapped, isTrue);
  });

  testWidgets('result metric displays label, value and icon', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ResultMetric(
            label: 'Kazanılan XP',
            value: '+20',
            icon: Icons.bolt_rounded,
          ),
        ),
      ),
    );

    expect(find.text('Kazanılan XP'), findsOneWidget);
    expect(find.text('+20'), findsOneWidget);
    expect(find.byIcon(Icons.bolt_rounded), findsOneWidget);
  });
}
