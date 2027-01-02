// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/learning_engine.dart';
import 'package:wordmaster/main.dart';
import 'package:wordmaster/progress_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('review queue shows only due words from available content',
      (tester) async {
    final repository = InMemoryProgressRepository();
    final now = DateTime.now();

    await repository.saveWordReview(
      WordReviewState(
        wordId: 'en-a1-001',
        dueAt: now.subtract(const Duration(minutes: 5)),
        lastReviewedAt: now.subtract(const Duration(days: 1)),
      ),
    );
    await repository.saveWordReview(
      WordReviewState(
        wordId: 'not-in-current-course',
        dueAt: now.subtract(const Duration(minutes: 5)),
        lastReviewedAt: now.subtract(const Duration(days: 1)),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: LearningHomeScreen(
          language: const LearningLanguage(
            code: 'en',
            nativeName: 'English',
            englishName: 'English',
            textDirection: TextDirection.ltr,
          ),
          level: 'A1',
          dailyGoal: 10,
          repository: repository,
        ),
      ),
    );
    // The home screen contains indeterminate loading indicators while its
    // bundled content and progress futures resolve. Wait for the review action
    // itself instead of requiring every animation on the screen to settle.
    for (var attempt = 0;
        attempt < 50 && find.text('Zamanı gelen tekrarlar (1)').evaluate().isEmpty;
        attempt++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('Zamanı gelen tekrarlar (1)'), findsOneWidget);

    final reviewAction = find.text('Zamanı gelen tekrarlar (1)');
    await tester.ensureVisible(reviewAction);
    await tester.pump();
    await tester.tap(reviewAction);

    // The destination can also contain an indeterminate progress indicator.
    // Advance the route transition in bounded increments instead of waiting
    // for every animation in the widget tree to settle.
    final reviewTitle = find.text('Kelime tekrarı');
    for (var attempt = 0;
        attempt < 10 && reviewTitle.evaluate().isEmpty;
        attempt++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // Finish the route transition so the home screen is no longer on stage.
    await tester.pump(const Duration(milliseconds: 500));
    expect(reviewTitle, findsOneWidget);
    expect(find.text('apple'), findsOneWidget);
  });
}
