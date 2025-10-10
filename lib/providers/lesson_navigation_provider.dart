import 'package:flutter/foundation.dart';
import '../presentation/modules/lesson_editor/services/data_management/sync_progress_service.dart';

/// 课程导航状态管理
/// 
/// 管理当前课程索引和进度加载状态
/// 替代原有的 HomePage._currentLessonIndex 的 setState 管理方式
class LessonNavigationProvider extends ChangeNotifier {
  int _currentLessonIndex = 0;
  bool _isLoadingProgress = true;
  final SyncProgressService _progressService = SyncProgressService();
  
  int get currentLessonIndex => _currentLessonIndex;
  bool get isLoadingProgress => _isLoadingProgress;
  SyncProgressService get progressService => _progressService;
  
  /// 初始化并加载学习进度
  Future<void> initialize() async {
    debugPrint('🔄 初始化课程导航状态...');
    await _progressService.initialize();
    await _loadProgress();
  }
  
  /// 从本地存储加载学习进度
  Future<void> _loadProgress() async {
    _isLoadingProgress = true;
    notifyListeners();
    
    try {
      final progress = await _progressService.loadProgress();
      _currentLessonIndex = progress?.currentLessonIndex ?? 0;
      debugPrint('✅ 学习进度加载成功: 当前课程索引 = $_currentLessonIndex');
    } catch (e) {
      debugPrint('❌ 加载学习进度失败: $e');
      _currentLessonIndex = 0;
    } finally {
      _isLoadingProgress = false;
      notifyListeners();
    }
  }
  
  /// 选择并切换到指定课程
  Future<void> selectLesson(int index) async {
    if (index == _currentLessonIndex) return;
    
    _currentLessonIndex = index;
    notifyListeners();
    
    try {
      await _progressService.updateCurrentLesson(index);
      debugPrint('✅ 课程切换成功: 新课程索引 = $index');
    } catch (e) {
      debugPrint('❌ 保存课程进度失败: $e');
    }
  }
  
  /// 重新加载进度（用于刷新）
  Future<void> reloadProgress() async {
    await _loadProgress();
  }
}

