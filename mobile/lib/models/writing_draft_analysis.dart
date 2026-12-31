/// Transparent, local writing metrics. These are not a grammar score.
class WritingDraftAnalysis {
  const WritingDraftAnalysis({
    required this.wordCount,
    required this.uniqueWordCount,
    required this.sentenceCount,
    required this.paragraphCount,
  });

  final int wordCount;
  final int uniqueWordCount;
  final int sentenceCount;
  final int paragraphCount;

  double get lexicalVariety =>
      wordCount == 0 ? 0 : uniqueWordCount / wordCount;

  factory WritingDraftAnalysis.fromText(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return const WritingDraftAnalysis(
        wordCount: 0,
        uniqueWordCount: 0,
        sentenceCount: 0,
        paragraphCount: 0,
      );
    }

    final words = RegExp(r"[A-Za-z]+(?:['’-][A-Za-z]+)*")
        .allMatches(trimmed)
        .map((match) => match.group(0)!.toLowerCase())
        .toList(growable: false);
    final sentences = RegExp(r"[.!?]+")
        .allMatches(trimmed)
        .length;
    final paragraphs = trimmed
        .split(RegExp(r"\n\s*\n"))
        .where((paragraph) => paragraph.trim().isNotEmpty)
        .length;

    return WritingDraftAnalysis(
      wordCount: words.length,
      uniqueWordCount: words.toSet().length,
      sentenceCount: sentences == 0 && words.isNotEmpty ? 1 : sentences,
      paragraphCount: paragraphs,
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
    if (result.isEmpty) {
      result.add('Metnin temel yapısı iyi görünüyor. Şimdi dil bilgisi ve anlamı gözden geçir.');
    }
    return List.unmodifiable(result);
  }
}
