import 'package:flutter/foundation.dart';
import '../../domain/entities/reading_preferences_entity.dart';
import '../../domain/repositories/preferences_repository.dart';

/// 阅读偏好设置状态管理Provider
class PreferencesProvider extends ChangeNotifier {
  final PreferencesRepository _repository;
  
  ReadingPreferencesEntity? _preferences;

  PreferencesProvider({required PreferencesRepository preferencesRepository})
      : _repository = preferencesRepository {
    _loadInitialPreferences();
  }

  /// 加载初始偏好设置
  Future<void> _loadInitialPreferences() async {
    try {
      _preferences = await _repository.getReadingPreferences();
      notifyListeners();
    } catch (e) {
      print('加载偏好设置失败: $e');
      _preferences = ReadingPreferencesEntity.defaultPreferences();
      notifyListeners();
    }
  }

  /// 公开的加载偏好设置方法
  Future<void> loadPreferences() async {
    await _loadInitialPreferences();
  }

  // Getters
  ReadingPreferencesEntity? get preferences => _preferences;
  
  double get fontSize => _preferences?.fontSize ?? 16.0;
  String get fontFamily => _preferences?.fontFamily ?? 'System';
  double get lineHeight => _preferences?.lineHeight ?? 1.5;
  String get theme => _preferences?.theme ?? 'light';
  bool get autoScroll => _preferences?.autoScroll ?? false;
  double get scrollSpeed => _preferences?.scrollSpeed ?? 1.0;
  bool get highlightWords => _preferences?.highlightWords ?? true;
  String get backgroundColor => _preferences?.backgroundColor ?? '#FFFFFF';
  String get textColor => _preferences?.textColor ?? '#000000';
  String get fontFamilyDisplay => _preferences?.fontFamilyDisplay ?? 'Times New Roman';
  bool get showVocabularyHighlight => _preferences?.showVocabularyHighlight ?? true;
  String get fontSizeDescription => _preferences?.fontSizeDescription ?? '正常';

  /// 更新字体大小
  Future<void> updateFontSize(double newSize) async {
    if (_preferences == null) return;
    
    _preferences = _preferences!.copyWith(fontSize: newSize);
    notifyListeners();
    
    try {
      await _repository.saveReadingPreferences(_preferences!);
      print('字体大小已更新: $newSize');
    } catch (e) {
      print('保存字体大小失败: $e');
    }
  }

  /// 更新字体类型
  Future<void> updateFontFamily(String newFamily) async {
    if (_preferences == null) return;
    
    _preferences = _preferences!.copyWith(
      fontFamily: newFamily,
      fontFamilyDisplay: newFamily,
    );
    notifyListeners();
    
    try {
      await _repository.saveReadingPreferences(_preferences!);
      print('字体类型已更新: $newFamily');
    } catch (e) {
      print('保存字体类型失败: $e');
    }
  }

  /// 切换生词高亮
  Future<void> toggleVocabularyHighlight({bool? showHighlight}) async {
    if (_preferences == null) return;
    
    final newValue = showHighlight ?? !showVocabularyHighlight;
    _preferences = _preferences!.copyWith(
      showVocabularyHighlight: newValue,
      highlightWords: newValue,
    );
    notifyListeners();
    
    try {
      await _repository.saveReadingPreferences(_preferences!);
      print('生词高亮已${newValue ? '开启' : '关闭'}');
    } catch (e) {
      print('保存生词高亮设置失败: $e');
    }
  }

  /// 批量更新偏好设置
  Future<void> batchUpdatePreferences({
    double? fontSize,
    String? fontFamily,
    double? lineHeight,
    String? theme,
    bool? autoScroll,
    double? scrollSpeed,
    bool? highlightWords,
    String? backgroundColor,
    String? textColor,
    bool? showVocabularyHighlight,
  }) async {
    if (_preferences == null) return;
    
    _preferences = _preferences!.copyWith(
      fontSize: fontSize,
      fontFamily: fontFamily,
      lineHeight: lineHeight,
      theme: theme,
      autoScroll: autoScroll,
      scrollSpeed: scrollSpeed,
      highlightWords: highlightWords,
      backgroundColor: backgroundColor,
      textColor: textColor,
      showVocabularyHighlight: showVocabularyHighlight,
    );
    notifyListeners();
    
    try {
      await _repository.saveReadingPreferences(_preferences!);
      print('偏好设置已批量更新');
    } catch (e) {
      print('保存偏好设置失败: $e');
    }
  }

  /// 重置为默认设置
  Future<void> resetToDefaults() async {
    _preferences = ReadingPreferencesEntity.defaultPreferences();
    notifyListeners();
    
    try {
      await _repository.saveReadingPreferences(_preferences!);
      print('已重置为默认设置');
    } catch (e) {
      print('重置设置失败: $e');
    }
  }

  /// 获取可用字体列表
  List<String> getAvailableFonts() {
    return [
      'System',
      'Times New Roman',
      'Arial',
      'Helvetica',
      'Georgia',
      'Verdana',
      'Courier New',
    ];
  }

  /// 获取字体大小范围
  Map<String, double> getFontSizeRange() {
    return {
      'min': 12.0,
      'max': 24.0,
      'step': 1.0,
    };
  }

  // 字体大小相关属性
  double get minFontSize => 12.0;
  double get maxFontSize => 24.0;
  
  bool get canDecreaseFontSize => fontSize > minFontSize;
  bool get canIncreaseFontSize => fontSize < maxFontSize;

  /// 增加字体大小
  Future<void> increaseFontSize() async {
    if (canIncreaseFontSize) {
      await updateFontSize(fontSize + 1.0);
    }
  }

  /// 减少字体大小
  Future<void> decreaseFontSize() async {
    if (canDecreaseFontSize) {
      await updateFontSize(fontSize - 1.0);
    }
  }

  // 字体大小步长
  double get fontSizeStep => 1.0;

  /// 获取字体选项
  List<String> getFontOptions() {
    return getAvailableFonts();
  }

  /// 获取偏好设置摘要
  Map<String, dynamic> getPreferencesSummary() {
    if (_preferences == null) return {};
    
    return {
      'font_size': _preferences!.fontSize,
      'font_family': _preferences!.fontFamily,
      'line_height': _preferences!.lineHeight,
      'theme': _preferences!.theme,
      'auto_scroll': _preferences!.autoScroll,
      'scroll_speed': _preferences!.scrollSpeed,
      'highlight_words': _preferences!.highlightWords,
      'background_color': _preferences!.backgroundColor,
      'text_color': _preferences!.textColor,
      'font_size_description': _preferences!.fontSizeDescription,
      'font_family_display': _preferences!.fontFamilyDisplay,
      'show_vocabulary_highlight': _preferences!.showVocabularyHighlight,
    };
  }
}