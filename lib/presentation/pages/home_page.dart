// ============================================================================
// 主页面组件 - 应用程序主界面
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../models/lesson.dart';
import '../../data/default_lessons.dart';
import '../../providers/reading_preferences_provider.dart';
import '../../providers/lesson_navigation_provider.dart';
import '../../services/tts_service.dart';
import '../../presentation/modules/lesson_editor/services/data_management/lesson_manager_service.dart';
import '../widgets/lesson/lesson_content_widget.dart';
import '../widgets/settings/reading_settings_widget.dart';
import '../widgets/global_search_dialog.dart';
import '../widgets/common/common_widgets.dart';
import '../themes/app_theme.dart';
import '../themes/app_colors.dart';
import '../../core/config/supabase_config.dart';
import '../pages/supabase_config_page.dart';
import '../pages/lesson_source_page.dart';
import '../pages/test_page.dart';
import '../modules/lesson_editor/lesson_editor_module.dart';
import '../widgets/gemini_settings_widget.dart';
import '../widgets/settings/ai_settings_widget.dart';
import '../pages/wrong_answer_review_page.dart';
import '../../services/wrong_answer_service.dart';
import '../modules/word_memory/word_memory_home_page.dart';

/// 主页面组件
/// 
/// 应用的主界面，包含课程列表、课程内容展示、侧边栏等
/// 使用 Provider 管理全局状态
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TTSService _ttsService = TTSService();
  // 课程列表滚动控制（用于数字导航）
  final ScrollController _lessonListScrollController = ScrollController();
  String? _filterDigit; // 课程编号首位数字过滤
  bool _isLessonListExpanded = true; // 课程列表展开状态
  
  // Getter to access currentLessonIndex from Provider
  int get currentLessonIndex =>
      Provider.of<LessonNavigationProvider>(context, listen: false).currentLessonIndex;
  
  // Setter to update currentLessonIndex via Provider
  set currentLessonIndex(int value) {
    Provider.of<LessonNavigationProvider>(context, listen: false).selectLesson(value);
  }
  
  // Getter to access isLoadingProgress from Provider
  bool get isLoadingProgress =>
      Provider.of<LessonNavigationProvider>(context, listen: false).isLoadingProgress;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initApp();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ttsService.stop();
    _lessonListScrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      // 应用重新显示时，刷新课程数据
      _refreshLessonsFromManager();
    }
  }

  /// 加载学习进度
  Future<void> _loadProgress() async {
    final navProvider = Provider.of<LessonNavigationProvider>(context, listen: false);
    try {
      final progress = await navProvider.progressService.loadProgress();
      if (progress != null &&
          progress.currentLessonIndex < defaultLessons.length) {
        await navProvider.selectLesson(progress.currentLessonIndex);
        if (mounted) {
          AppSnackBar.showSuccess(
            context,
            '📖 恢复学习进度: 第${progress.currentLessonNumber}课',
            duration: const Duration(seconds: 2),
          );
        }
      }
    } catch (e) {
      debugPrint('加载学习进度失败: $e');
    }
  }

  Future<void> _initApp() async {
    // 先加载课程（覆盖默认课程为远程/本地缓存），再恢复学习进度
    await _loadLessonsFromManager();
    
  }

  Future<void> _loadLessonsFromManager() async {
    try {
      final lessons = await LessonManagerService.instance.getLessons();
      if (lessons.isNotEmpty) {
        final prevIndex = currentLessonIndex;
        // 覆盖默认课程列表为最新数据（支持 143 个）
        defaultLessons
          ..clear()
          ..addAll(lessons);
        // 修正当前索引不越界
        final newIndex = prevIndex >= defaultLessons.length
            ? (defaultLessons.isNotEmpty ? defaultLessons.length - 1 : 0)
            : prevIndex;
        if (newIndex != prevIndex) {
          await Provider.of<LessonNavigationProvider>(context, listen: false)
              .selectLesson(newIndex);
        }
        setState(() {}); // Trigger rebuild
      }
    } catch (e) {
      debugPrint('加载课程列表失败: $e');
    }
  }

  /// 刷新课程数据（用于页面重新显示时）
  Future<void> _refreshLessonsFromManager() async {
    try {
      
      // 强制刷新课程管理器缓存
      await LessonManagerService.instance.forceReloadLocalCache();
      
      // 强制使用本地课程数据（确保获取最新数据）
      final lessons = await LessonManagerService.instance.getLocalLessons();
      
      if (lessons.isNotEmpty) {
        final prevIndex = currentLessonIndex;
        
        // 覆盖默认课程列表为最新数据
        defaultLessons
          ..clear()
          ..addAll(lessons);
        
        // 修正当前索引不越界
        final newIndex = prevIndex >= defaultLessons.length
            ? (defaultLessons.isNotEmpty ? defaultLessons.length - 1 : 0)
            : prevIndex;
        if (newIndex != prevIndex) {
          await Provider.of<LessonNavigationProvider>(context, listen: false)
              .selectLesson(newIndex);
        }
        setState(() {}); // Trigger rebuild
        
        // 显示刷新成功的提示
        if (mounted) {
          AppSnackBar.showInfo(
            context,
            '🔄 课程数据已刷新，共 ${defaultLessons.length} 个课程',
            duration: const Duration(seconds: 2),
          );
        }
      } else {
      }
    } catch (e) {
      debugPrint('刷新课程列表失败: $e');
      if (mounted) {
        AppSnackBar.showError(
          context,
          '❌ 刷新课程数据失败: $e',
        );
      }
    }
  }

  /// 保存学习进度
  Future<void> _saveProgress() async {
    final navProvider = Provider.of<LessonNavigationProvider>(context, listen: false);
    final currentIndex = navProvider.currentLessonIndex;
    if (currentIndex < defaultLessons.length) {
      await navProvider.progressService.updateCurrentLesson(currentIndex);
    }
  }

  /// 重置学习进度
  Future<void> _resetProgress() async {
    final confirmed = await AppDialog.showConfirm(
      context,
      title: '重置学习进度',
      message: '确定要重置学习进度吗？这将清除所有学习记录。',
      confirmText: '确定',
      cancelText: '取消',
      isDangerous: true, // 危险操作，按钮显示为红色
    );

    if (confirmed == true) {
      final navProvider = Provider.of<LessonNavigationProvider>(context, listen: false);
      final success = await navProvider.progressService.clearProgress();
      if (success) {
        await navProvider.selectLesson(0);
        setState(() {
        });
        if (mounted) {
          AppSnackBar.showSuccess(
            context,
            '✅ 学习进度已重置',
          );
        }
      } else {
        if (mounted) {
          AppSnackBar.showError(
            context,
            '❌ 重置失败，请重试',
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // 从 Provider 获取全局状态
    final navProvider = Provider.of<LessonNavigationProvider>(context);
    final prefsProvider = Provider.of<ReadingPreferencesProvider>(context, listen: false);
    
    final currentLessonIndex = navProvider.currentLessonIndex;
    final isLoadingProgress = navProvider.isLoadingProgress;
    
    // 检查是否正在加载或课程数据尚未完全加载
    if (isLoadingProgress || currentLessonIndex >= defaultLessons.length) {
      return Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: AppColors.gradientSecondary,
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text(
                  '正在加载课程数据...',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.black54,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: const Text(
          '英语阅读理解学习平台',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.menu),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.psychology),
            onPressed: () => _navigateToMemorySystem(),
            tooltip: '单词记忆系统',
          ),
          IconButton(
            icon: const Icon(Icons.edit_note),
            onPressed: () => _navigateToLessonEditor(),
            tooltip: '课程编辑器',
          ),
          IconButton(
            icon: const Icon(Icons.science),
            onPressed: () => _navigateToTestPage(),
            tooltip: '测试模块',
          ),
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: '全局搜索',
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => const GlobalSearchDialog(),
              );
            },
          ),
        ],
      ),
      drawer: _buildDrawer(),
      body: SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: AppColors.gradientSecondary,
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                _buildLessonSelector(),
                const SizedBox(height: 16),
                Expanded(
                  child: LessonContent(
                    lesson: defaultLessons[currentLessonIndex],
                    allLessons: defaultLessons,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDrawer() {
    return Drawer(
      child: Column(
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: AppColors.gradientPrimary,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Icon(
                  Icons.school,
                  size: 48,
                  color: Colors.white,
                ),
                SizedBox(height: 8),
                Text(
                  '英语学习平台',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '提升您的英语阅读能力',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                const ReadingSettings(),
                const SizedBox(height: 16),
                // Gemini AI 设置
                const GeminiSettingsWidget(),
                const SizedBox(height: 16),
                // AI 分析设置
                const AISettingsWidget(),
                const SizedBox(height: 16),
                // 错题本入口
                _buildWrongAnswerBookEntry(),
                const SizedBox(height: 16),
                _buildProgressInfo(),
                const SizedBox(height: 16),
                _buildLessonList(),
                const SizedBox(height: 16),
                _buildLessonSourceSection(),
                const SizedBox(height: 16),
                _buildSupabaseSection(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWrongAnswerBookEntry() {
    return FutureBuilder<Map<String, dynamic>>(
      future: WrongAnswerService().getStatistics(),
      builder: (context, snapshot) {
        final unreviewedCount = snapshot.hasData ? snapshot.data!['unreviewed'] as int : 0;
        
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.red[50]!, Colors.red[100]!],
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: ListTile(
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.red[400]!, Colors.red[600]!],
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.error_outline,
                color: Colors.white,
                size: 24,
              ),
            ),
            title: const Text(
              '错题本',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            subtitle: Text(
              unreviewedCount > 0 ? '有 $unreviewedCount 题待复习' : '暂无错题',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
            ),
            trailing: unreviewedCount > 0
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red[600],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$unreviewedCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  )
                : const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const WrongAnswerReviewPage(),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildLessonSourceSection() {
    final lessonManager = LessonManagerService.instance;
    final currentSource = lessonManager.currentSource;

    String sourceText;
    IconData sourceIcon;
    Color sourceColor;

    switch (currentSource) {
      case LessonSource.local:
        sourceText = '本地数据';
        sourceIcon = Icons.phone_android;
        sourceColor = AppColors.success;
        break;
      case LessonSource.remote:
        sourceText = '远程数据';
        sourceIcon = Icons.cloud;
        sourceColor = AppColors.primary;
        break;
      case LessonSource.mixed:
        sourceText = '智能混合';
        sourceIcon = Icons.sync;
        sourceColor = Colors.purple;
        break;
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.purple[50],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.purple[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.source,
                    color: Colors.purple[600],
                    size: 16,
                  ),
                ),
                const SizedBox(width: 12),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '课程数据源',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    Text(
                      '本地/远程数据管理',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: Icon(
              sourceIcon,
              color: sourceColor,
            ),
            title: const Text('数据源管理'),
            subtitle: Text(
              '当前: $sourceText',
              style: TextStyle(
                color: sourceColor,
                fontSize: 12,
              ),
            ),
            onTap: () async {
              Navigator.pop(context); // 关闭drawer
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const LessonSourcePage(),
                ),
              );
              // 返回后刷新状态
              setState(() {});
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSupabaseSection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.indigo[50],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.indigo[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.cloud,
                    color: Colors.indigo[600],
                    size: 16,
                  ),
                ),
                const SizedBox(width: 12),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '云端同步',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    Text(
                      'Supabase数据同步',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: Icon(
              SupabaseService.instance.isInitialized
                  ? Icons.cloud_done
                  : Icons.cloud_off,
              color: SupabaseService.instance.isInitialized
                  ? AppColors.success
                  : Colors.grey,
            ),
            title: const Text('Supabase配置'),
            subtitle: Text(
              SupabaseService.instance.isInitialized ? '已连接云端数据库' : '点击配置云端同步',
              style: TextStyle(
                color: SupabaseService.instance.isInitialized
                    ? AppColors.success
                    : Colors.grey[600],
                fontSize: 12,
              ),
            ),
            onTap: () async {
              Navigator.pop(context); // 关闭drawer
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SupabaseConfigPage(),
                ),
              );
              if (result == true) {
                // 配置成功后刷新状态
                setState(() {});
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildProgressInfo() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.infoBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.info),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.infoBackground,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.trending_up,
                    color: AppColors.primary,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 12),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '学习进度',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    Text(
                      '当前学习状态',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            // 边界检查：确保索引在有效范围内
            if (currentLessonIndex >= 0 && currentLessonIndex < defaultLessons.length) ...[
              Text(
                '📖 当前课程: 第${defaultLessons[currentLessonIndex].lesson}课',
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '📚 总进度: ${currentLessonIndex + 1}/${defaultLessons.length}',
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: (currentLessonIndex + 1) / defaultLessons.length,
                backgroundColor: AppColors.infoBackground,
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
              ),
            ] else ...[
              // 数据加载中，显示占位信息
              const Text(
                '📖 正在加载课程数据...',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            const SizedBox(height: 12),
            // 重置学习进度按钮
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _resetProgress,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('重置学习进度'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLessonList() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题栏 - 可点击展开/收起
          InkWell(
            onTap: () => setState(() => _isLessonListExpanded = !_isLessonListExpanded),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // 图标和标题放在一行
                  GestureDetector(
                    onTap: _showDigitNavigator,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.successBackground,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.list,
                        color: AppColors.success,
                        size: 16,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '课程列表',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          '选择要学习的课程',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // 展开/收起按钮
                  Icon(
                    _isLessonListExpanded ? Icons.expand_less : Icons.expand_more,
                    color: Colors.grey[600],
                    size: 24,
                  ),
                ],
              ),
            ),
          ),
          
          // 过滤标签（如果有）
          if (_filterDigit != null && _isLessonListExpanded)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: InputChip(
                label: Text('前缀: ${_filterDigit!}'),
                visualDensity: const VisualDensity(horizontal: -3, vertical: -3),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onDeleted: () {
                  setState(() => _filterDigit = null);
                },
              ),
            ),
          
          // 课程列表（可折叠）
          if (_isLessonListExpanded) ...[
            const Divider(height: 1),
            ListView.builder(
            controller: _lessonListScrollController,
            shrinkWrap: true,
            physics: const ClampingScrollPhysics(),
            itemCount: _getDigitFilteredLessons().length,
            itemExtent: 76, // 固定高度，提升滚动性能
            cacheExtent: 500, // 增加缓存范围
            addAutomaticKeepAlives: false, // 减少内存占用
            addRepaintBoundaries: true, // 优化重绘
            itemBuilder: (context, index) {
              final lessons = _getDigitFilteredLessons();
              final lesson = lessons[index];
              final originalIndex = defaultLessons.indexOf(lesson);
              final isSelected = originalIndex == currentLessonIndex;

              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: isSelected ? AppColors.primary : Colors.grey[300],
                  child: Text(
                    '${lesson.lesson}',
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.grey[600],
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        lesson.title,
                        style: TextStyle(
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          color: isSelected ? AppColors.primary : Colors.black87,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${lesson.vocabulary.length}/${lesson.questions.length}',
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                selected: isSelected,
                selectedTileColor: AppColors.infoBackground,
                onTap: () {
                  Provider.of<LessonNavigationProvider>(context, listen: false)
                      .selectLesson(originalIndex);
                  Navigator.pop(context);
                },
              );
            },
            ),
          ],
        ],
      ),
    );
  }

  /// 显示按课号首位数字导航（例如 3044 → 3）
  void _showDigitNavigator() {
    final digitsSet = <String>{};
    for (final l in defaultLessons) {
      final s = l.lesson.toString();
      if (s.isNotEmpty) digitsSet.add(s[0]);
    }
    final digits = digitsSet.toList()..sort();

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                label: const Text('全部'),
                onPressed: () {
                  Navigator.pop(context);
                  setState(() => _filterDigit = null);
                },
              ),
              ...digits
                .map((d) => ActionChip(
                      label: Text(d),
                      onPressed: () {
                        Navigator.pop(context);
                        setState(() => _filterDigit = d);
                      },
                    ))
              ,
            ],
          ),
        );
      },
    );
  }

  List<Lesson> _getDigitFilteredLessons() {
    if (_filterDigit == null || _filterDigit!.isEmpty) return defaultLessons;
    return defaultLessons
        .where((l) => l.lesson.toString().startsWith(_filterDigit!))
        .toList();
  }

  Widget _buildLessonSelector() {
    final currentLesson = defaultLessons[currentLessonIndex];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.1),
            spreadRadius: 1,
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: currentLessonIndex > 0
                ? () {
                    Provider.of<LessonNavigationProvider>(context, listen: false)
                        .selectLesson(currentLessonIndex - 1);
                  }
                : null,
            icon: const Icon(Icons.chevron_left),
            style: IconButton.styleFrom(
              backgroundColor:
                  currentLessonIndex > 0 ? AppColors.primary : Colors.grey[300],
              foregroundColor:
                  currentLessonIndex > 0 ? Colors.white : Colors.grey[600],
            ),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  '第${currentLesson.lesson}课: ${currentLesson.title}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  '${currentLessonIndex + 1} / ${defaultLessons.length}',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: currentLessonIndex < defaultLessons.length - 1
                ? () {
                    Provider.of<LessonNavigationProvider>(context, listen: false)
                        .selectLesson(currentLessonIndex + 1);
                  }
                : null,
            icon: const Icon(Icons.chevron_right),
            style: IconButton.styleFrom(
              backgroundColor: currentLessonIndex < defaultLessons.length - 1
                  ? AppColors.primary
                  : Colors.grey[300],
              foregroundColor: currentLessonIndex < defaultLessons.length - 1
                  ? Colors.white
                  : Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  void _navigateToTestPage() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => TestPage(),
      ),
    );
  }

  void _navigateToLessonEditor() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const LessonEditorPage(),
      ),
    );
  }

  void _navigateToMemorySystem() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const WordMemoryHomePage(),
      ),
    );
  }
}

