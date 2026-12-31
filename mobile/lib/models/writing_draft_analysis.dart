/// Transparent, local writing metrics. These are not a grammar score.
class WritingDraftAnalysis {
  const WritingDraftAnalysis({
    required this.wordCount,
    required this.uniqueWordCount,
    required this.sentenceCount,
    required this.paragraphCount,
    required this.linkingWordCount,
    required this.distinctLinkingWordCount,
    required this.averageWordsPerSentence,
    required this.level,
  });

  final int wordCount;
  final int uniqueWordCount;
  final int sentenceCount;
  final int paragraphCount;
  final int linkingWordCount;
  final int distinctLinkingWordCount;
  final double averageWordsPerSentence;
  final String level;

  double get lexicalVariety =>
      wordCount == 0 ? 0 : uniqueWordCount / wordCount;

  factory WritingDraftAnalysis.fromText(
    String text, {
    String level = 'A1',
  }) {
    final normalizedLevel = level.trim().toUpperCase();
    const levels = {'A1', 'A2', 'B1', 'B2', 'C1', 'C2'};
    final safeLevel = levels.contains(normalizedLevel) ? normalizedLevel : 'A1';
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return WritingDraftAnalysis(
        wordCount: 0,
        uniqueWordCount: 0,
        sentenceCount: 0,
        paragraphCount: 0,
        linkingWordCount: 0,
        distinctLinkingWordCount: 0,
        averageWordsPerSentence: 0,
        level: safeLevel,
      );
    }

    final words = RegExp(r"[A-Za-z]+(?:['’-][A-Za-z]+)*")
        .allMatches(trimmed)
        .map((match) => match.group(0)!.toLowerCase())
        .toList(growable: false);
    final sentenceParts = trimmed
        .split(RegExp(r"[.!?]+"))
        .where((part) => RegExp(r"[A-Za-z]").hasMatch(part))
        .toList(growable: false);
    final sentenceCount = sentenceParts.isEmpty ? 1 : sentenceParts.length;
    final paragraphs = trimmed
        .split(RegExp(r"\n\s*\n"))
        .where((paragraph) => paragraph.trim().isNotEmpty)
        .length;

    const linkingWords = {
      'and', 'but', 'because', 'so', 'also', 'then',
      'although', 'however', 'therefore', 'moreover',
      'furthermore', 'nevertheless', 'consequently',
      'firstly', 'secondly', 'finally', 'instead',
      'meanwhile', 'for example', 'in addition',
      'on the other hand', 'as a result',
    };
    final lowerText = ' $trimmed '.toLowerCase();
    final foundLinkingWords = <String>{};
    var linkingWordCount = 0;
    for (final phrase in linkingWords) {
      final pattern = RegExp(
        r'(?<![A-Za-z])' + RegExp.escape(phrase) + r'(?![A-Za-z])',
      );
      final matches = pattern.allMatches(lowerText).length;
      if (matches > 0) {
        foundLinkingWords.add(phrase);
        linkingWordCount += matches;
      }
    }

    return WritingDraftAnalysis(
      wordCount: words.length,
      uniqueWordCount: words.toSet().length,
      sentenceCount: sentenceCount,
      paragraphCount: paragraphs,
      linkingWordCount: linkingWordCount,
      distinctLinkingWordCount: foundLinkingWords.length,
      averageWordsPerSentence: words.length / sentenceCount,
      level: safeLevel,
    );
  }

  List<String> get suggestions {
    final result = <String>[];
    if (wordCount == 0) {
      result.add('Yazmaya başladığında metin önerileri burada görünecek.');
      return List.unmodifiable(result);
    }
    if (sentenceCount < 3) {
      result.add('Düşüncelerini birkaç tam cümleyle geliştirmeyi dene.');
    }
    if (wordCount >= 20 && paragraphCount == 1) {
      result.add('Uzun metnini anlamlı paragraflara ayırmayı düşün.');
    }
    if (wordCount >= 10 && lexicalVariety < 0.45) {
      result.add('Aynı kelimeleri tekrarlamak yerine uygun eş anlamlılar kullanmayı dene.');
    }
    if (wordCount >= 20 && linkingWordCount == 0) {
      result.add(
        level == 'A1' || level == 'A2'
            ? 'Fikirlerini bağlamak için and, but veya because gibi basit bağlaçları deneyebilirsin.'
            : 'Fikirler arasındaki ilişkiyi göstermek için however, although veya therefore gibi bağlayıcıları deneyebilirsin.',
      );
    }
    if (result.isEmpty) {
      result.add('Metnin temel yapısı iyi görünüyor. Şimdi dil bilgisi ve anlamı gözden geçir.');
    }
    return List.unmodifiable(result);
  }
}
