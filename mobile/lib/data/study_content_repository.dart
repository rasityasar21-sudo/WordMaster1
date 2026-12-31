import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/study_content.dart';


/// Quality gate for draft learning packs before they can be published.
class VocabularyEnrichmentCoverage {
  const VocabularyEnrichmentCoverage({
    required this.totalWords,
    required this.ipa,
    required this.senses,
    required this.synonyms,
    required this.antonyms,
    required this.collocations,
    required this.wordFamily,
    required this.usageNotes,
  });

  final int totalWords;
  final int ipa;
  final int senses;
  final int synonyms;
  final int antonyms;
  final int collocations;
  final int wordFamily;
  final int usageNotes;

  double get ipaRate => _rate(ipa);
  double get sensesRate => _rate(senses);
  double get synonymsRate => _rate(synonyms);
  double get antonymsRate => _rate(antonyms);
  double get collocationsRate => _rate(collocations);
  double get wordFamilyRate => _rate(wordFamily);
  double get usageNotesRate => _rate(usageNotes);

  double _rate(int count) => totalWords == 0 ? 0 : count / totalWords;

  /// Coverage across seven useful enrichment dimensions, not a quality grade.
  double get overallRate => totalWords == 0
      ? 0
      : (ipa + senses + synonyms + antonyms + collocations +
          wordFamily + usageNotes) / (totalWords * 7);

  /// Editorial target for broad metadata coverage. Falling short is advisory,
  /// not a publication blocker: some words do not naturally have every field.
  static const double enrichmentTargetRate = 0.8;

  Map<String, double> get dimensionRates => Map.unmodifiable({
        'IPA': ipaRate,
        'multiple senses': sensesRate,
        'synonyms': synonymsRate,
        'antonyms': antonymsRate,
        'collocations': collocationsRate,
        'word family': wordFamilyRate,
        'usage notes': usageNotesRate,
      });

  List<String> get dimensionsBelowTarget => List.unmodifiable(
        dimensionRates.entries
            .where((entry) => entry.value < enrichmentTargetRate)
            .map((entry) => entry.key),
      );
}

class StudyContentAudit {
  const StudyContentAudit({
    required this.wordCount,
    required this.issues,
    required this.enrichment,
  });

  final int wordCount;
  final List<String> issues;
  final VocabularyEnrichmentCoverage enrichment;

  bool get isPublishable => issues.isEmpty;
}

/// Loads curated learning catalogues and lesson content from bundled assets.
class StudyContentRepository {
  const StudyContentRepository();


  /// Audits a content pack without changing it or silently repairing its data.
  StudyContentAudit auditContentPack(Map<String, dynamic> pack) {
    final issues = <String>[];
    final contentId = pack['contentId'];
    final status = pack['status'];
    final reviewRequired = pack['reviewRequiredBeforePublication'];
    final rawWords = pack['words'];

    if (contentId is! String || contentId.trim().isEmpty) {
      issues.add('contentId is required.');
    }
    if (status != 'approved') {
      issues.add('Content pack must have approved status.');
    }
    if (reviewRequired != false) {
      issues.add('Expert review must be completed before publication.');
    }
    if (rawWords is! List) {
      issues.add('words must be a list.');
      return StudyContentAudit(
        wordCount: 0,
        issues: List.unmodifiable(issues),
        enrichment: const VocabularyEnrichmentCoverage(
          totalWords: 0, ipa: 0, senses: 0, synonyms: 0, antonyms: 0,
          collocations: 0, wordFamily: 0, usageNotes: 0,
        ),
      );
    }

    const supportedLevels = {'A1', 'A2', 'B1', 'B2', 'C1', 'C2'};
    const supportedPartsOfSpeech = {
      'noun', 'verb', 'adjective', 'adverb', 'pronoun', 'preposition',
      'conjunction', 'determiner', 'interjection',
    };
    const supportedCategories = {
      'people_family', 'home', 'food_drink', 'daily_actions', 'education',
      'communication', 'time', 'colors', 'feelings', 'descriptions',
      'transport', 'places', 'weather', 'body_health', 'clothing',
      'shopping', 'work', 'technology', 'nature',
    };
    final ids = <String>{};
    final words = <String>{};
    var ipaCount = 0;
    var sensesCount = 0;
    var synonymsCount = 0;
    var antonymsCount = 0;
    var collocationsCount = 0;
    var wordFamilyCount = 0;
    var usageNotesCount = 0;
    for (var index = 0; index < rawWords.length; index++) {
      final item = rawWords[index];
      if (item is! Map) {
        issues.add('Word at index $index must be an object.');
        continue;
      }
      final id = item['id'];
      final word = item['word'];
      if (id is! String || id.trim().isEmpty) {
        issues.add('Word at index $index has no valid id.');
      } else if (!ids.add(id.trim())) {
        issues.add('Duplicate word id: ${id.trim()}.');
      }
      if (word is! String || word.trim().isEmpty) {
        issues.add('Word at index $index has no valid word text.');
      } else if (!words.add(word.trim().toLowerCase())) {
        issues.add('Duplicate vocabulary item: ${word.trim()}.');
      }
      for (final field in const [
        'meaning',
        'example',
        'translation',
        'partOfSpeech',
        'category',
      ]) {
        final value = item[field];
        if (value is! String || value.trim().isEmpty) {
          issues.add('Word at index $index is missing $field.');
        }
      }
      final partOfSpeech = item['partOfSpeech'];
      if (partOfSpeech is String &&
          partOfSpeech.trim().isNotEmpty &&
          !supportedPartsOfSpeech.contains(partOfSpeech)) {
        issues.add('Word at index $index has unsupported partOfSpeech: $partOfSpeech.');
      }
      final countability = item['countability'];
      if (partOfSpeech == 'noun' &&
          countability != null &&
          !{'countable', 'uncountable', 'context_dependent', 'plural_only'}
              .contains(countability)) {
        issues.add('Word at index $index has invalid noun countability: $countability.');
      }
      if (partOfSpeech != 'noun' && countability != null) {
        issues.add('Word at index $index has countability but is not a noun.');
      }
      final pluralForm = item['pluralForm'];
      final verbForms = item['verbForms'];
      if (partOfSpeech == 'noun' && countability == null) {
        issues.add('Word at index $index is missing noun countability.');
      }
      if (partOfSpeech == 'noun' &&
          countability == 'countable' &&
          (pluralForm is! String || pluralForm.trim().isEmpty)) {
        issues.add('Word at index $index is missing a countable noun pluralForm.');
      }
      if (partOfSpeech == 'verb' && verbForms == null) {
        issues.add('Word at index $index is missing verbForms.');
      }
      if (pluralForm != null &&
          (pluralForm is! String || pluralForm.trim().isEmpty)) {
        issues.add('Word at index $index has invalid pluralForm.');
      }
      if (partOfSpeech == 'verb' && verbForms != null) {
        if (verbForms is! Map ||
            !const ['thirdPersonSingular', 'pastSimple', 'pastParticiple']
                .every((key) => verbForms[key] is String &&
                    (verbForms[key] as String).trim().isNotEmpty)) {
          issues.add('Word at index $index has incomplete verbForms.');
        }
      } else if (verbForms != null && partOfSpeech != 'verb') {
        issues.add('Word at index $index has verbForms but is not a verb.');
      }
      final rawSenses = item['senses'];
      if (rawSenses is List && rawSenses.isNotEmpty) sensesCount++;
      if (rawSenses != null) {
        if (rawSenses is! List || rawSenses.isEmpty) {
          issues.add('Word at index $index has invalid senses; provide a non-empty list.');
        } else {
          final senseIds = <String>{};
          for (var senseIndex = 0; senseIndex < rawSenses.length; senseIndex++) {
            final sense = rawSenses[senseIndex];
            if (sense is! Map) {
              issues.add('Word at index $index has a non-object sense.');
              continue;
            }
            for (final field in const ['id', 'meaning', 'partOfSpeech', 'example', 'translation']) {
              final value = sense[field];
              if (value is! String || value.trim().isEmpty) {
                issues.add('Word at index $index sense $senseIndex is missing $field.');
              }
            }
            final senseId = sense['id'];
            if (senseId is String && !senseIds.add(senseId)) {
              issues.add('Word at index $index has duplicate sense id: $senseId.');
            }
          }
        }
      }
      final cefrLevel = item['cefrLevel'];
      if (cefrLevel != null &&
          (cefrLevel is! String || !supportedLevels.contains(cefrLevel))) {
        issues.add('Word at index $index has invalid cefrLevel: $cefrLevel.');
      }
      final ipa = item['ipa'];
      if (ipa is String && ipa.trim().isNotEmpty) ipaCount++;
      if (ipa != null && (ipa is! String || ipa.trim().isEmpty)) {
        issues.add('Word at index $index has invalid ipa.');
      }
      for (final field in const [
        'synonyms', 'antonyms', 'collocations', 'wordFamily',
      ]) {
        final values = item[field];
        if (values is List && values.isNotEmpty) {
          switch (field) {
            case 'synonyms':
              synonymsCount++;
              break;
            case 'antonyms':
              antonymsCount++;
              break;
            case 'collocations':
              collocationsCount++;
              break;
            case 'wordFamily':
              wordFamilyCount++;
              break;
          }
        }
        if (values != null &&
            (values is! List ||
                values.any((value) => value is! String || value.trim().isEmpty))) {
          issues.add('Word at index $index has invalid $field.');
        }
      }
      final usageNote = item['usageNote'];
      if (usageNote is String && usageNote.trim().isNotEmpty) usageNotesCount++;
      if (usageNote != null &&
          (usageNote is! String || usageNote.trim().isEmpty)) {
        issues.add('Word at index $index has invalid usageNote.');
      }
      final category = item['category'];
      if (category is String &&
          category.trim().isNotEmpty &&
          !supportedCategories.contains(category)) {
        issues.add('Word at index $index has unsupported category: $category.');
      }
    }

    if (rawWords.isEmpty) {
      issues.add('Content pack must contain at least one word.');
    }
    return StudyContentAudit(
      wordCount: rawWords.length,
      issues: List.unmodifiable(issues),
      enrichment: VocabularyEnrichmentCoverage(
        totalWords: rawWords.length,
        ipa: ipaCount,
        senses: sensesCount,
        synonyms: synonymsCount,
        antonyms: antonymsCount,
        collocations: collocationsCount,
        wordFamily: wordFamilyCount,
        usageNotes: usageNotesCount,
      ),
    );
  }


  /// Normalizes English/Turkish search text so dotted and dotless I
  /// behave consistently on Turkish keyboards.
  static String normalizeSearchText(String value) {
    return value
        .toLowerCase()
        .replaceAll('ı', 'i')
        .replaceAll('\u0307', '')
        .trim();
  }

  /// Filters an already-loaded vocabulary list without mutating its source.
  ///
  /// Search includes the headword, legacy meaning, examples, translations,
  /// and every structured sense. Category IDs are matched exactly.
  List<StudyWord> filterWords(
    List<StudyWord> words, {
    String? query,
    String? category,
  }) {
    final normalizedQuery = normalizeSearchText(query ?? '');
    final normalizedCategory = category?.trim();
    final filtered = words.where((word) {
      if (normalizedCategory != null &&
          normalizedCategory.isNotEmpty &&
          word.category != normalizedCategory) {
        return false;
      }
      if (normalizedQuery.isEmpty) return true;
      final searchableText = <String>[
        word.word,
        word.meaning,
        word.example,
        word.translation,
        word.cefrLevel ?? '',
        word.ipa ?? '',
        ...word.synonyms,
        ...word.antonyms,
        ...word.collocations,
        ...word.wordFamily,
        word.usageNote ?? '',
        ...word.senses.expand((sense) => [
              sense.meaning,
              sense.partOfSpeech,
              sense.example,
              sense.translation,
            ]),
      ].join(' ');
      return normalizeSearchText(searchableText).contains(normalizedQuery);
    }).toList(growable: false);
    return List.unmodifiable(filtered);
  }

  Future<List<StudyContentPackDescriptor>> loadContentPacks({
    String? learningLanguage,
    String? explanationLanguage,
    String? level,
  }) async {
    final source = await rootBundle.loadString(
      'assets/data/content_manifest.json',
    );
    final decoded = jsonDecode(source) as Map<String, dynamic>;
    final items = decoded['packs'] as List<dynamic>;
    final packs = items
        .map((item) => StudyContentPackDescriptor.fromJson(
              item as Map<String, dynamic>,
            ))
        .where((pack) =>
            learningLanguage == null ||
            pack.learningLanguage == learningLanguage)
        .where((pack) =>
            explanationLanguage == null ||
            pack.explanationLanguage == explanationLanguage)
        .where((pack) => level == null || pack.level == level)
        .toList(growable: false);
    return List.unmodifiable(packs);
  }

  Future<List<LearningLanguage>> loadLanguages() async {
    final source = await rootBundle.loadString('assets/data/languages.json');
    final decoded = jsonDecode(source) as List<dynamic>;
    return decoded
        .map((item) => LearningLanguage.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  /// Returns only learning languages with a registered content pack for the
  /// selected explanation language. The manifest remains the source of truth.
  Future<List<LearningLanguage>> loadAvailableLearningLanguages({
    required String explanationLanguage,
  }) async {
    final languages = await loadLanguages();
    final packs = await loadContentPacks(
      explanationLanguage: explanationLanguage,
    );
    final availableCodes = packs.map((pack) => pack.learningLanguage).toSet();
    return List.unmodifiable(
      languages.where((language) => availableCodes.contains(language.code)),
    );
  }

  /// Returns CEFR levels that have a matching pack, in canonical order.
  Future<List<String>> loadAvailableLevels({
    required String learningLanguage,
    required String explanationLanguage,
  }) async {
    final packs = await loadContentPacks(
      learningLanguage: learningLanguage,
      explanationLanguage: explanationLanguage,
    );
    final available = packs.map((pack) => pack.level).toSet();
    const orderedLevels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];
    return List.unmodifiable(
      orderedLevels.where((level) => available.contains(level)),
    );
  }

  /// Loads words from a manifest descriptor, keeping CEFR packs independent.
  Future<List<StudyWord>> loadWordsForPack(
    StudyContentPackDescriptor pack,
  ) async {
    final source = await rootBundle.loadString(pack.assetPath);
    final decoded = jsonDecode(source) as Map<String, dynamic>;
    if (decoded['contentId'] != pack.contentId || decoded['level'] != pack.level) {
      throw FormatException('Content pack metadata does not match its manifest entry.');
    }
    final items = decoded['words'] as List<dynamic>;
    return List.unmodifiable(items.map((item) =>
        StudyWord.fromJson(item as Map<String, dynamic>)));
  }

  Future<List<StudyWord>> loadStarterWords() async {
    final packs = await loadContentPacks(
      learningLanguage: 'en',
      explanationLanguage: 'tr',
      level: 'A1',
    );
    if (packs.isEmpty) throw StateError('English-Turkish A1 pack is not registered.');
    return loadWordsForPack(packs.first);
  }
}
