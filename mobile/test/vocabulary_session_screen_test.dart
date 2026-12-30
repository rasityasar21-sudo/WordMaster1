import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/features/learning/presentation/vocabulary_session_screen.dart';
import 'package:wordmaster/models/study_content.dart';
import 'package:wordmaster/progress_repository.dart';

void main() {
  testWidgets('shows a safe empty state when no words are supplied',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: VocabularySessionScreen(
          words: const [],
          repository: InMemoryProgressRepository(),
          activityId: 'empty-session',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bu oturumda gösterilecek kelime yok.'), findsOneWidget);
    expect(find.text('Geri dön'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });
}
