import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/models/writing_draft_analysis.dart';

void main() {
  group('WritingDraftAnalysis', () {
    test('returns zero metrics for an empty draft', () {
      final analysis = WritingDraftAnalysis.fromText('  ');
      expect(analysis.wordCount, 0);
      expect(analysis.uniqueWordCount, 0);
      expect(analysis.sentenceCount, 0);
      expect(analysis.paragraphCount, 0);
      expect(analysis.averageWordsPerSentence, 0);
      expect(analysis.linkingWordCount, 0);
    });

    test('counts words, unique words, sentences and paragraphs', () {
      final analysis = WritingDraftAnalysis.fromText(
        "I like learning English. I study every day!\n\n"
        "My friend studies with me?",
      );
      expect(analysis.wordCount, 13);
      expect(analysis.uniqueWordCount, 12);
      expect(analysis.sentenceCount, 3);
      expect(analysis.paragraphCount, 2);
      expect(analysis.averageWordsPerSentence, closeTo(13 / 3, 0.001));
    });

    test('handles apostrophes and avoids claiming grammar accuracy', () {
      final analysis = WritingDraftAnalysis.fromText(
        "I'm happy. I'm learning.",
      );
      expect(analysis.wordCount, 4);
      expect(analysis.uniqueWordCount, 3);
      expect(analysis.lexicalVariety, closeTo(0.75, 0.001));
      expect(analysis.suggestions, isNotEmpty);
    });

    test('provides structural suggestions for a long single paragraph', () {
      final analysis = WritingDraftAnalysis.fromText(
        [...List.filled(20, 'learning'), 'is', 'useful'].join(' '),
      );
      expect(analysis.suggestions.join(' '), contains('paragraflara'));
      expect(analysis.suggestions.join(' '), contains('eş anlamlılar'));
    });

    test('counts linking words without matching word fragments', () {
      final analysis = WritingDraftAnalysis.fromText(
        'I study because I want to learn. '
        'However, I sometimes need a break.',
        level: 'B1',
      );
      expect(analysis.linkingWordCount, 2);
      expect(analysis.distinctLinkingWordCount, 2);
      expect(analysis.level, 'B1');
    });

    test('uses CEFR-appropriate connector guidance', () {
      final beginner = WritingDraftAnalysis.fromText(
        List.filled(20, 'study').join(' '),
        level: 'A2',
      );
      final advanced = WritingDraftAnalysis.fromText(
        List.filled(20, 'study').join(' '),
        level: 'C1',
      );
      expect(beginner.suggestions.join(' '), contains('and, but veya because'));
      expect(advanced.suggestions.join(' '), contains('however, although veya therefore'));
    });

    test('falls back to A1 for unsupported levels', () {
      final analysis = WritingDraftAnalysis.fromText('A short text.', level: 'C3');
      expect(analysis.level, 'A1');
    });
  });
}
