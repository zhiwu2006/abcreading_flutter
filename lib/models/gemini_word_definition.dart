/// Gemini API 返回的单词定义数据模型
class GeminiWordDefinition {
  final String word;
  final String pronunciation;
  final List<GeminiDefinition> definitions;
  final List<String> examples;
  final String etymology;

  GeminiWordDefinition({
    required this.word,
    required this.pronunciation,
    required this.definitions,
    required this.examples,
    required this.etymology,
  });

  factory GeminiWordDefinition.fromJson(Map<String, dynamic> json) {
    return GeminiWordDefinition(
      word: json['word'] ?? '',
      pronunciation: json['pronunciation'] ?? '',
      definitions: (json['definitions'] as List?)
          ?.map((e) => GeminiDefinition.fromJson(e))
          .toList() ?? [],
      examples: List<String>.from(json['examples'] ?? []),
      etymology: json['etymology'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'word': word,
      'pronunciation': pronunciation,
      'definitions': definitions.map((e) => e.toJson()).toList(),
      'examples': examples,
      'etymology': etymology,
    };
  }
}

/// Gemini API 返回的单词定义项
class GeminiDefinition {
  final String partOfSpeech;
  final String meaning;
  final String? chineseTranslation;

  GeminiDefinition({
    required this.partOfSpeech,
    required this.meaning,
    this.chineseTranslation,
  });

  factory GeminiDefinition.fromJson(Map<String, dynamic> json) {
    return GeminiDefinition(
      partOfSpeech: json['partOfSpeech'] ?? '',
      meaning: json['meaning'] ?? '',
      chineseTranslation: json['chineseTranslation'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'partOfSpeech': partOfSpeech,
      'meaning': meaning,
      'chineseTranslation': chineseTranslation,
    };
  }
}

