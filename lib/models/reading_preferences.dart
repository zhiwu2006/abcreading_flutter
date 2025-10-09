/// 阅读偏好设置模型
class ReadingPreferences {
  final int fontSize;
  final String fontFamily;
  final bool showVocabularyHighlight;
  final double lineHeight;

  const ReadingPreferences({
    this.fontSize = 24,
    this.fontFamily = 'Times',
    this.showVocabularyHighlight = true,
    this.lineHeight = 1.5,
  });

  ReadingPreferences copyWith({
    int? fontSize,
    String? fontFamily,
    bool? showVocabularyHighlight,
    double? lineHeight,
  }) {
    return ReadingPreferences(
      fontSize: fontSize ?? this.fontSize,
      fontFamily: fontFamily ?? this.fontFamily,
      showVocabularyHighlight:
          showVocabularyHighlight ?? this.showVocabularyHighlight,
      lineHeight: lineHeight ?? this.lineHeight,
    );
  }

  /// 获取字体样式
  String get fontFamilyStyle {
    switch (fontFamily) {
      case 'Times':
        return 'TimesNewRoman';
      case 'Arial':
        return 'Arial';
      case 'Georgia':
        return 'Georgia';
      case 'Roboto':
      default:
        return 'Roboto';
    }
  }

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'fontSize': fontSize,
      'fontFamily': fontFamily,
      'showVocabularyHighlight': showVocabularyHighlight,
      'lineHeight': lineHeight,
    };
  }

  /// 从 JSON 创建
  factory ReadingPreferences.fromJson(Map<String, dynamic> json) {
    return ReadingPreferences(
      fontSize: json['fontSize'] as int? ?? 24,
      fontFamily: json['fontFamily'] as String? ?? 'Times',
      showVocabularyHighlight:
          json['showVocabularyHighlight'] as bool? ?? true,
      lineHeight: json['lineHeight'] as double? ?? 1.5,
    );
  }
}

