/// 阅读偏好设置类
class ReadingPreferences {
  final double fontSize;
  final String fontFamily;
  final double lineHeight;
  final String theme;
  final bool autoScroll;
  final double scrollSpeed;
  final bool highlightWords;
  final String backgroundColor;
  final String textColor;

  const ReadingPreferences({
    this.fontSize = 16.0,
    this.fontFamily = 'System',
    this.lineHeight = 1.5,
    this.theme = 'light',
    this.autoScroll = false,
    this.scrollSpeed = 1.0,
    this.highlightWords = true,
    this.backgroundColor = '#FFFFFF',
    this.textColor = '#000000',
  });

  ReadingPreferences copyWith({
    double? fontSize,
    String? fontFamily,
    double? lineHeight,
    String? theme,
    bool? autoScroll,
    double? scrollSpeed,
    bool? highlightWords,
    String? backgroundColor,
    String? textColor,
  }) {
    return ReadingPreferences(
      fontSize: fontSize ?? this.fontSize,
      fontFamily: fontFamily ?? this.fontFamily,
      lineHeight: lineHeight ?? this.lineHeight,
      theme: theme ?? this.theme,
      autoScroll: autoScroll ?? this.autoScroll,
      scrollSpeed: scrollSpeed ?? this.scrollSpeed,
      highlightWords: highlightWords ?? this.highlightWords,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      textColor: textColor ?? this.textColor,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ReadingPreferences &&
        other.fontSize == fontSize &&
        other.fontFamily == fontFamily &&
        other.lineHeight == lineHeight &&
        other.theme == theme &&
        other.autoScroll == autoScroll &&
        other.scrollSpeed == scrollSpeed &&
        other.highlightWords == highlightWords &&
        other.backgroundColor == backgroundColor &&
        other.textColor == textColor;
  }

  @override
  int get hashCode {
    return Object.hash(
      fontSize,
      fontFamily,
      lineHeight,
      theme,
      autoScroll,
      scrollSpeed,
      highlightWords,
      backgroundColor,
      textColor,
    );
  }
}


