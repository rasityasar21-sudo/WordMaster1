import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const WordMasterApp());
}

class WordMasterApp extends StatelessWidget {
  const WordMasterApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF4568F5);
    return MaterialApp(
      title: 'WordMaster',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
        scaffoldBackgroundColor: const Color(0xFFF5F7FC),
      ),
      home: const LanguageSelectionScreen(),
    );
  }
}

class LearningLanguage {
  const LearningLanguage({
    required this.code,
    required this.nativeName,
    required this.englishName,
    required this.textDirection,
  });

  final String code;
  final String nativeName;
  final String englishName;
  final TextDirection textDirection;

  factory LearningLanguage.fromJson(Map<String, dynamic> json) {
    return LearningLanguage(
      code: json['code'] as String,
      nativeName: json['nativeName'] as String,
      englishName: json['englishName'] as String,
      textDirection: json['textDirection'] == 'rtl'
          ? TextDirection.rtl
          : TextDirection.ltr,
    );
  }
}

class LanguageSelectionScreen extends StatefulWidget {
  const LanguageSelectionScreen({super.key});

  @override
  State<LanguageSelectionScreen> createState() =>
      _LanguageSelectionScreenState();
}

class _LanguageSelectionScreenState extends State<LanguageSelectionScreen> {
  late final Future<List<LearningLanguage>> _languages =
      _loadLanguages();
  String? _selectedCode;

  Future<List<LearningLanguage>> _loadLanguages() async {
    final source = await rootBundle.loadString('assets/data/languages.json');
    final decoded = jsonDecode(source) as List<dynamic>;
    return decoded
        .map((item) =>
            LearningLanguage.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'WORDMASTER',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.5),
        ),
        centerTitle: false,
      ),
      body: FutureBuilder<List<LearningLanguage>>(
        future: _languages,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(
              child: Text('Dil kataloğu yüklenemedi.'),
            );
          }

          final languages = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Yeni bir dil keşfet.',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                'Öğrenmek istediğin dili seç. Daha fazla dil zamanla eklenecek.',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              ...languages.map((language) {
                final selected = _selectedCode == language.code;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    elevation: 0,
                    color: selected
                        ? Theme.of(context).colorScheme.primaryContainer
                        : Theme.of(context).colorScheme.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(
                        color: selected
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                    child: ListTile(
                      onTap: () =>
                          setState(() => _selectedCode = language.code),
                      title: Text(
                        language.nativeName,
                        textDirection: language.textDirection,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(language.englishName),
                      trailing: selected
                          ? Icon(
                              Icons.check_circle,
                              color: Theme.of(context).colorScheme.primary,
                            )
                          : const Icon(Icons.chevron_right),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _selectedCode == null
                    ? null
                    : () {
                        final language = languages.firstWhere(
                          (item) => item.code == _selectedCode,
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              '${language.nativeName} seçildi. '
                              'Sonraki adım: seviye seçimi.',
                            ),
                          ),
                        );
                      },
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Text('Devam et'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
