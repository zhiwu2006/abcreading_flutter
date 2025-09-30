import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/lesson.dart';
import '../../data/default_lessons.dart';
import '../../providers/app_provider.dart';
import '../../services/tts_service.dart';
import '../modules/lesson_editor/lesson_editor_module.dart';
import '../../presentation/pages/supabase_config_page.dart';
import '../../presentation/pages/lesson_source_page.dart';
import '../../presentation/pages/enhanced_lesson_list_page.dart';
import '../../presentation/pages/auto_refresh_lesson_list_page.dart';
import '../../utils/cache_debug_tool.dart';
import '../../utils/provider_refresh_tool.dart';
import '../../presentation/pages/test_page.dart';
import '../../presentation/modules/lesson_editor/lesson_editor_page.dart';
import '../widgets/reading_preferences_widget.dart';
import '../widgets/reading_settings_widget.dart';
import '../widgets/lesson_content_widget.dart';
import '../widgets/global_search_dialog.dart';

/// 主页面 - 英语学习平台的主界面
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  int currentLessonIndex = 0;
  ReadingPreferences readingPreferences = const ReadingPreferences();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TTSService _ttsService = TTSService();
  final SyncProgressService _progressService = SyncProgressService();
  bool _isLoadingProgress = true;
  bool _showChrome = true; // 控制"第几课"标题栏与Tab栏显示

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
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // 已禁用自动同步，不再在应用生命周期变化时刷新数据
    // 只在应用启动时同步一次
  }

  /// 加载学习进度
  Future<void> _loadProgress() async {
    try {
      final progress = await _progressService.loadProgress();
      if (progress != null &&
          progress.currentLessonIndex < defaultLessons.length) {
        setState(() {
          currentLessonIndex = progress.currentLessonIndex;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('📖 恢复学习进度: 第${progress.currentLessonNumber}课'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('加载学习进度失败: $e');
    } finally {
      setState(() {
        _isLoadingProgress = false;
      });
    }
  }

  Future<void> _initApp() async {
    // 先加载课程（覆盖默认课程为远程/本地缓存），再恢复学习进度
    await _loadLessonsFromManager();
    await _loadProgress();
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
        setState(() {
          currentLessonIndex = prevIndex >= defaultLessons.length
              ? (defaultLessons.isNotEmpty ? defaultLessons.length - 1 : 0)
              : prevIndex;
        });
      }
    } catch (e) {
      debugPrint('加载课程列表失败: $e');
    }
  }

  /// 刷新课程数据（已禁用自动刷新）
  Future<void> _refreshLessonsFromManager() async {
    // 已禁用自动刷新，此方法不再执行任何操作
    // 只在应用启动时同步一次
    print('ℹ️ 自动刷新已禁用（仅启动时同步）');
  }

  /// 保存学习进度
  Future<void> _saveProgress() async {
    if (currentLessonIndex < defaultLessons.length) {
      await _progressService.updateCurrentLesson(currentLessonIndex);
    }
  }

  /// 重置学习进度
  Future<void> _resetProgress() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('重置学习进度'),
        content: const Text('确定要重置学习进度吗？这将清除所有学习记录。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('确定'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final success = await _progressService.clearProgress();
      if (success) {
        setState(() {
          currentLessonIndex = 0;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ 学习进度已重置'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('❌ 重置失败，请重试'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingProgress) {
      return Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFF8FAFC), Color(0xFFE0E7FF)],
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
                  '正在加载学习进度...',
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
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          '英语阅读理解学习平台',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFF3B82F6),
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.menu),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        actions: [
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
            icon: const Icon(Icons.refresh),
            onPressed: _resetProgress,
            tooltip: '重置学习进度',
          ),
          Container(
            width: 50,
            height: 50,
            color: Colors.red,
            child: IconButton(
              icon: const Icon(Icons.search, color: Colors.white, size: 30),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('搜索按钮被点击了！')),
                );
              },
              tooltip: '全局搜索',
            ),
          ),
        ],
      ),
      drawer: _buildDrawer(),
      body: SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFF8FAFC), Color(0xFFE0E7FF)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  child: _showChrome
                      ? _buildLessonSelector()
                      : const SizedBox.shrink(),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: LessonContent(
                    lesson: defaultLessons[currentLessonIndex],
                    readingPreferences: readingPreferences,
                    ttsService: _ttsService,
                    progressService: _progressService,
                    showChrome: _showChrome,
                    onChromeVisibilityChange: (show) {
                      if (show != _showChrome) {
                        setState(() => _showChrome = show);
                      }
                    },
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
                colors: [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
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
                ReadingSettings(
                  preferences: readingPreferences,
                  onPreferencesChange: (newPreferences) {
                    setState(() {
                      readingPreferences = newPreferences;
                    });
                  },
                ),
                const SizedBox(height: 16),
                _buildProgressInfo(),
                const SizedBox(height: 16),
                _buildLessonList(),
                const SizedBox(height: 16),
                _buildEnhancedLessonListSection(),
                const SizedBox(height: 16),
                _buildAutoRefreshLessonListSection(),
                const SizedBox(height: 16),
                _buildCacheDebugSection(),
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

  Widget _buildEnhancedLessonListSection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.teal[50],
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
                    color: Colors.teal[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.auto_awesome,
                    color: Colors.teal[600],
                    size: 16,
                  ),
                ),
                const SizedBox(width: 12),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '智能课程列表',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    Text(
                      '自动同步Supabase数据',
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
              Icons.list_alt,
              color: Colors.teal[600],
            ),
            title: const Text('查看课程列表'),
            subtitle: const Text(
              '自动加载最新的Supabase课程数据',
              style: TextStyle(
                fontSize: 12,
              ),
            ),
            onTap: () async {
              Navigator.pop(context); // 关闭drawer
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const EnhancedLessonListPage(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAutoRefreshLessonListSection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.orange[50],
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
                    color: Colors.orange[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.auto_fix_high,
                    color: Colors.orange[600],
                    size: 16,
                  ),
                ),
                const SizedBox(width: 12),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '自动刷新课程列表',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    Text(
                      '解决同步后显示问题',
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
              Icons.refresh,
              color: Colors.orange[600],
            ),
            title: const Text('自动刷新课程列表'),
            subtitle: const Text(
              '自动检测并刷新同步后的课程数据',
              style: TextStyle(
                fontSize: 12,
              ),
            ),
            onTap: () async {
              Navigator.pop(context); // 关闭drawer
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AutoRefreshLessonListPage(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCacheDebugSection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.red[50],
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
                    color: Colors.red[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.bug_report,
                    color: Colors.red[600],
                    size: 16,
                  ),
                ),
                const SizedBox(width: 12),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '缓存调试工具',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    Text(
                      '检查和修复缓存问题',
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
              Icons.info_outline,
              color: Colors.red[600],
            ),
            title: const Text('检查缓存状态'),
            subtitle: const Text('查看当前缓存数据状态'),
            onTap: () async {
              Navigator.pop(context); // 关闭drawer
              await CacheDebugTool.printDebugInfo();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('调试信息已输出到控制台'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
          ),
          ListTile(
            leading: Icon(
              Icons.refresh,
              color: Colors.red[600],
            ),
            title: const Text('强制重新加载缓存'),
            subtitle: const Text('重新从存储加载缓存数据'),
            onTap: () async {
              Navigator.pop(context); // 关闭drawer

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('正在重新加载缓存...'),
                  duration: Duration(seconds: 1),
                ),
              );

              final result = await CacheDebugTool.forceReloadCache();

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(result['success']
                      ? '缓存重新加载成功，共 ${result['lessons_count']} 个课程'
                      : '缓存重新加载失败: ${result['error']}'),
                  backgroundColor:
                      result['success'] ? Colors.green : Colors.red,
                  duration: const Duration(seconds: 3),
                ),
              );
            },
          ),
          ListTile(
            leading: Icon(
              Icons.sync_alt,
              color: Colors.red[600],
            ),
            title: const Text('刷新界面Provider'),
            subtitle: const Text('强制刷新课程列表和进度显示'),
            onTap: () async {
              Navigator.pop(context); // 关闭drawer
              ProviderRefreshTool.showProviderStatusDialog(context);
            },
          ),
        ],
      ),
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
        sourceColor = Colors.green;
        break;
      case LessonSource.remote:
        sourceText = '远程数据';
        sourceIcon = Icons.cloud;
        sourceColor = Colors.blue;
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
                  ? Colors.green
                  : Colors.grey,
            ),
            title: const Text('Supabase配置'),
            subtitle: Text(
              SupabaseService.instance.isInitialized ? '已连接云端数据库' : '点击配置云端同步',
              style: TextStyle(
                color: SupabaseService.instance.isInitialized
                    ? Colors.green[600]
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
        color: Colors.blue[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue[200]!),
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
                    color: Colors.blue[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.trending_up,
                    color: Colors.blue[600],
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
            Text(
              '📖 当前课程: 第${defaultLessons[currentLessonIndex].lesson}课',
              style: const TextStyle(
                fontSize: 14,
                color: Colors.blue,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '📚 总进度: ${currentLessonIndex + 1}/${defaultLessons.length}',
              style: const TextStyle(
                fontSize: 14,
                color: Colors.blue,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (currentLessonIndex + 1) / defaultLessons.length,
              backgroundColor: Colors.blue[100],
              valueColor: AlwaysStoppedAnimation<Color>(Colors.blue[600]!),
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
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.green[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.list,
                    color: Colors.green[600],
                    size: 16,
                  ),
                ),
                const SizedBox(width: 12),
                const Column(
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
              ],
            ),
          ),
          const Divider(height: 1),
          ...defaultLessons.asMap().entries.map((entry) {
            final index = entry.key;
            final lesson = entry.value;
            final isSelected = index == currentLessonIndex;

            return ListTile(
              leading: CircleAvatar(
                backgroundColor: isSelected ? Colors.blue : Colors.grey[300],
                child: Text(
                  '${lesson.lesson}',
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.grey[600],
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              title: Text(
                lesson.title,
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? Colors.blue : Colors.black87,
                ),
              ),
              subtitle: Text(
                '${lesson.vocabulary.length}个生词 • ${lesson.questions.length}道练习题',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                ),
              ),
              selected: isSelected,
              selectedTileColor: Colors.blue[50],
              onTap: () {
                setState(() {
                  currentLessonIndex = index;
                });
                _saveProgress(); // 保存进度
                Navigator.pop(context);
              },
            );
          }).toList(),
        ],
      ),
    );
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
            color: Colors.grey.withOpacity(0.1),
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
                    setState(() => currentLessonIndex--);
                    _saveProgress();
                  }
                : null,
            icon: const Icon(Icons.chevron_left),
            style: IconButton.styleFrom(
              backgroundColor:
                  currentLessonIndex > 0 ? Colors.blue : Colors.grey[300],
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
                    setState(() => currentLessonIndex++);
                    _saveProgress();
                  }
                : null,
            icon: const Icon(Icons.chevron_right),
            style: IconButton.styleFrom(
              backgroundColor: currentLessonIndex < defaultLessons.length - 1
                  ? Colors.blue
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

  void _showInfoDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('关于应用'),
        content: const Text(
          '英语阅读理解学习平台\n\n'
          '这是一个专为提升英语阅读能力而设计的学习应用。\n\n'
          '功能特色：\n'
          '• 丰富的阅读材料\n'
          '• 词汇学习与高亮\n'
          '• 重点句子解析\n'
          '• 理解练习题\n'
          '• 个性化阅读设置\n'
          '• 语音朗读功能\n'
          '• 学习进度跟踪\n\n'
          '适合各个水平的英语学习者使用。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  void _navigateToTestPage() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const TestPage(),
      ),
    );
  }

  /// 显示全局搜索弹窗
  void _showSearchDialog() {
    showDialog(
      context: context,
      builder: (context) => const GlobalSearchDialog(),
    );
  }

  Future<void> _navigateToLessonEditor() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const LessonEditorPage(),
      ),
    );

    // 从编辑器返回后，强制刷新一次课程数据，确保主界面是最新数据
    try {
      await LessonManagerService.instance.forceReloadLocalCache();
    } catch (_) {}
    await _loadLessonsFromManager();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ 已刷新课程数据'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }
}