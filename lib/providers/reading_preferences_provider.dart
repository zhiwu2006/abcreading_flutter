import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/reading_preferences.dart';

/// 阅读偏好状态管理
/// 
/// 管理全局阅读偏好设置，包括字体大小、字体样式、词汇高亮等
/// 替代原有的 HomePage._readingPreferences 的 setState 管理方式
class ReadingPreferencesProvider extends ChangeNotifier {
  ReadingPreferences _preferences = const ReadingPreferences();
  
  ReadingPreferences get preferences => _preferences;
  
  /// 从本地存储加载阅读偏好
  Future<void> loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _preferences = ReadingPreferences(
        fontSize: prefs.getInt('fontSize') ?? 24,
        fontFamily: prefs.getString('fontFamily') ?? 'Times',
        showVocabularyHighlight: prefs.getBool('showVocabularyHighlight') ?? true,
        autoAnalysisEnabled: prefs.getBool('auto_analysis_enabled') ?? true,
      );
      notifyListeners();
      debugPrint('✅ 阅读偏好加载成功: 字体=${_preferences.fontSize}, 字体样式=${_preferences.fontFamily}, 自动分析=${_preferences.autoAnalysisEnabled}');
    } catch (e) {
      debugPrint('❌ 加载阅读偏好失败: $e');
    }
  }
  
  /// 更新阅读偏好并持久化到本地存储
  Future<void> updatePreferences(ReadingPreferences newPreferences) async {
    _preferences = newPreferences;
    notifyListeners();
    
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('fontSize', newPreferences.fontSize);
      await prefs.setString('fontFamily', newPreferences.fontFamily);
      await prefs.setBool('showVocabularyHighlight', newPreferences.showVocabularyHighlight);
      await prefs.setBool('auto_analysis_enabled', newPreferences.autoAnalysisEnabled);
      debugPrint('✅ 阅读偏好保存成功');
    } catch (e) {
      debugPrint('❌ 保存阅读偏好失败: $e');
    }
  }
  
  /// 更新字体大小
  Future<void> updateFontSize(int fontSize) async {
    await updatePreferences(_preferences.copyWith(fontSize: fontSize));
  }
  
  /// 更新字体样式
  Future<void> updateFontFamily(String fontFamily) async {
    await updatePreferences(_preferences.copyWith(fontFamily: fontFamily));
  }
  
  /// 切换词汇高亮显示
  Future<void> toggleVocabularyHighlight() async {
    await updatePreferences(
      _preferences.copyWith(showVocabularyHighlight: !_preferences.showVocabularyHighlight),
    );
  }
  
  /// 切换自动分析开关
  Future<void> toggleAutoAnalysis() async {
    await updatePreferences(
      _preferences.copyWith(autoAnalysisEnabled: !_preferences.autoAnalysisEnabled),
    );
  }
  
  /// 更新自动分析开关
  Future<void> updateAutoAnalysis(bool enabled) async {
    await updatePreferences(
      _preferences.copyWith(autoAnalysisEnabled: enabled),
    );
  }
}


