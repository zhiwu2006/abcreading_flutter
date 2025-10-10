// ============================================================================
// 阅读偏好设置数据模型
// ============================================================================

class ReadingPreferences {
  final int fontSize;
  final String fontFamily;
  final bool showVocabularyHighlight;

  const ReadingPreferences({
    this.fontSize = 24,
    this.fontFamily = 'Times',
    this.showVocabularyHighlight = true,
  });

  ReadingPreferences copyWith({
    int? fontSize,
    String? fontFamily,
    bool? showVocabularyHighlight,
  }) {
    return ReadingPreferences(
      fontSize: fontSize ?? this.fontSize,
      fontFamily: fontFamily ?? this.fontFamily,
      showVocabularyHighlight:
          showVocabularyHighlight ?? this.showVocabularyHighlight,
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
}
