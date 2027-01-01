import 'package:flutter/material.dart';

import '../../../learning_engine.dart';
import '../../../models/study_content.dart';

/// Searchable, word-centred view of curated lexical relationships.
class VocabularyMapScreen extends StatefulWidget {
  const VocabularyMapScreen({
    super.key,
    required this.words,
  });

  final List<StudyWord> words;

  @override
  State<VocabularyMapScreen> createState() => _VocabularyMapScreenState();
}

class _VocabularyMapScreenState extends State<VocabularyMapScreen> {
  String _query = '';
  LexicalRelationType? _filter;

  static const _labels = <LexicalRelationType, String>{
    LexicalRelationType.synonym: 'Eş anlamlı',
    LexicalRelationType.antonym: 'Zıt anlamlı',
    LexicalRelationType.wordFamily: 'Kelime ailesi',
    LexicalRelationType.collocation: 'Kelime birlikteliği',
  };

  List<({StudyWord word, List<LexicalRelation> relations})> get _items {
    final query = _query.trim().toLowerCase();
    final result = <({StudyWord word, List<LexicalRelation> relations})>[];
    for (final word in widget.words) {
      final relations = WordRelationshipEngine.build(
        synonyms: word.synonyms,
        antonyms: word.antonyms,
        wordFamily: word.wordFamily,
        collocations: word.collocations,
      ).where((relation) => _filter == null || relation.type == _filter).toList();
      if (relations.isEmpty) continue;
      final searchableWordText = <String>[
        word.word,
        word.meaning,
        word.translation,
        word.example,
        word.partOfSpeech,
        word.category,
      ].join(' ').toLowerCase();
      final matchesWord = query.isEmpty || searchableWordText.contains(query);
      final visibleRelations = query.isEmpty || matchesWord
          ? relations
          : relations.where(
              (relation) => relation.term.toLowerCase().contains(query),
            ).toList(growable: false);
      if (visibleRelations.isNotEmpty) {
        result.add((word: word, relations: visibleRelations));
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final relationCount = items.fold<int>(
      0,
      (total, item) => total + item.relations.length,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Kelime haritası')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Kelime veya bağlantı ara',
                border: const OutlineInputBorder(),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Aramayı temizle',
                        onPressed: () => setState(() => _query = ''),
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
          ),
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _filterChip('Tümü', null),
                for (final entry in _labels.entries)
                  _filterChip(entry.value, entry.key),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
            child: Row(
              children: [
                Text(
                  '${items.length} kelime • $relationCount bağlantı',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Bu arama ve filtrelerle eşleşen kelime bağlantısı bulunamadı.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final grouped = <LexicalRelationType, List<String>>{};
                      for (final relation in item.relations) {
                        grouped.putIfAbsent(relation.type, () => []).add(relation.term);
                      }
                      return Card(
                        elevation: 0,
                        child: ExpansionTile(
                          key: PageStorageKey<String>('lexical-map-${item.word.id}'),
                          initiallyExpanded: items.length == 1,
                          title: Text(
                            item.word.word,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(item.word.meaning),
                          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          children: [
                            for (final entry in grouped.entries)
                              Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _labels[entry.key]!,
                                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 7,
                                      runSpacing: 7,
                                      children: [
                                        for (final term in entry.value)
                                          Chip(
                                            label: Text(term),
                                            visualDensity: VisualDensity.compact,
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              'Bağlantılar içerik havuzundaki editoryal verilere dayanır. Eş anlamlı kelimeler her cümlede birbirinin yerine geçmeyebilir.',
              style: TextStyle(fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, LexicalRelationType? type) {
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: ChoiceChip(
        label: Text(label),
        selected: _filter == type,
        onSelected: (_) => setState(() => _filter = type),
      ),
    );
  }
}
