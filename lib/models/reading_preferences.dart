// ============================================================================
// 阅读偏好设置数据模型
// ============================================================================

class ReadingPreferences {
  final int fontSize;
  final String fontFamily;
  final bool showVocabularyHighlight;
  final bool autoAnalysisEnabled;  // 自动分析开关

  const ReadingPreferences({
    this.fontSize = 24,
    this.fontFamily = 'Times',
    this.showVocabularyHighlight = true,
    this.autoAnalysisEnabled = true,  // 默认开启
  });

  ReadingPreferences copyWith({
    int? fontSize,
    String? fontFamily,
    bool? showVocabularyHighlight,
    bool? autoAnalysisEnabled,
  }) {
    return ReadingPreferences(
      fontSize: fontSize ?? this.fontSize,
      fontFamily: fontFamily ?? this.fontFamily,
      showVocabularyHighlight:
          showVocabularyHighlight ?? this.showVocabularyHighlight,
      autoAnalysisEnabled:
          autoAnalysisEnabled ?? this.autoAnalysisEnabled,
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
