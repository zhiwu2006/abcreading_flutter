import 'package:flutter/material.dart';
import 'presentation/widgets/global_search_dialog.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'models/lesson.dart';
import 'data/default_lessons.dart';
import 'providers/app_provider.dart';
import 'services/tts_service.dart';
import 'presentation/modules/lesson_editor/lesson_editor_module.dart';
import 'services/enhanced_dictionary_service.dart';
import 'services/gemini_service.dart';
import 'presentation/widgets/gemini_word_dialog.dart';
import 'presentation/widgets/gemini_settings_widget.dart';
import 'presentation/widgets/word_definition_tabbed_dialog.dart';
import 'core/config/supabase_config.dart';
import 'presentation/pages/supabase_config_page.dart';
import 'presentation/pages/lesson_source_page.dart';
import 'utils/cache_debug_tool.dart';
import 'presentation/pages/test_page.dart';
import 'presentation/themes/app_theme.dart';
import 'presentation/themes/app_colors.dart';
import 'presentation/widgets/common/common_widgets.dart';

// ============================================================================
// 🚀 应用程序入口和初始化
// ============================================================================

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // 加载环境变量
  await dotenv.load(fileName: ".env");

  // 初始化Supabase
  try {
    final url = await SupabaseConfig.getUrl();
    final anonKey = await SupabaseConfig.getAnonKey();

    // 检查配置是否有效
    final isConfigValid = await SupabaseConfig.isConfigValid();
    if (isConfigValid) {
      await SupabaseService.initialize(
        url: url,
        anonKey: anonKey,
      );

      // 测试连接
      await SupabaseService.instance.testConnection();
    }
  } catch (e) {
    // 继续运行应用，使用本地存储
  }

  // 初始化其他服务
  await TTSService().initialize();
  await SyncProgressService().initialize();

  // 初始化增强词典服务
  await EnhancedDictionaryService.initialize();

  // 初始化自动同步服务
  AutoSyncService.instance;

  runApp(const EnglishLearningApp());
}

// ============================================================================
// 🎨 主应用程序和主题配置
// ============================================================================

class EnglishLearningApp extends StatelessWidget {
  const EnglishLearningApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppProvider()),
      ],
      child: MaterialApp(
        title: '英语阅读理解学习平台',
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.light, // 可以后续添加主题切换功能
        home: const HomePage(),
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}

// ============================================================================
// ⚙️ 阅读偏好设置数据类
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

// ============================================================================
// 📱 主页面组件 - 应用程序主界面
// ============================================================================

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
  // 课程列表滚动控制（用于数字导航）
  final ScrollController _lessonListScrollController = ScrollController();
  static const double _lessonTileEstimatedHeight = 72.0;
  String? _filterDigit; // 课程编号首位数字过滤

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
    try {
      final progress = await _progressService.loadProgress();
      if (progress != null &&
          progress.currentLessonIndex < defaultLessons.length) {
        setState(() {
          currentLessonIndex = progress.currentLessonIndex;
        });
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

  /// 刷新课程数据（用于页面重新显示时）
  Future<void> _refreshLessonsFromManager() async {
    try {
      
      // 强制刷新课程管理器缓存
      await LessonManagerService.instance.forceReloadLocalCache();
      
      // 强制使用本地课程数据（确保获取最新数据）
      final lessons = await LessonManagerService.instance.getLocalLessons();
      
      if (lessons.isNotEmpty) {
        final prevIndex = currentLessonIndex;
        final oldCount = defaultLessons.length;
        
        // 覆盖默认课程列表为最新数据
        defaultLessons
          ..clear()
          ..addAll(lessons);
        
        // 修正当前索引不越界
        setState(() {
          currentLessonIndex = prevIndex >= defaultLessons.length
              ? (defaultLessons.isNotEmpty ? defaultLessons.length - 1 : 0)
              : prevIndex;
        });
        
        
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
    if (currentLessonIndex < defaultLessons.length) {
      await _progressService.updateCurrentLesson(currentLessonIndex);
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
      final success = await _progressService.clearProgress();
      if (success) {
        setState(() {
          currentLessonIndex = 0;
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
    if (_isLoadingProgress) {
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
                ReadingSettings(
                  preferences: readingPreferences,
                  onPreferencesChange: (newPreferences) {
                    setState(() {
                      readingPreferences = newPreferences;
                    });
                  },
                ),
                const SizedBox(height: 16),
                // Gemini AI 设置
                const GeminiSettingsWidget(),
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
          // 已精简：功能内联到课程列表刷新
        ],
      ),
    );
  }

  Widget _buildAutoRefreshLessonListSection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.warningBackground,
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
                    color: AppColors.warningBackground,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.auto_fix_high,
                    color: AppColors.warning,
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
          // 已精简：仅保留正式用户项
        ],
      ),
    );
  }

  Widget _buildCacheDebugSection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.errorBackground,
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
                    color: AppColors.errorBackground,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.bug_report,
                    color: AppColors.error,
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
              color: AppColors.error,
            ),
            title: const Text('检查缓存状态'),
            subtitle: const Text('查看当前缓存数据状态'),
            onTap: () async {
              Navigator.pop(context); // 关闭drawer
              await CacheDebugTool.printDebugInfo();
              AppSnackBar.showInfo(
                context,
                '调试信息已输出到控制台',
                duration: const Duration(seconds: 2),
              );
            },
          ),
          ListTile(
            leading: Icon(
              Icons.refresh,
              color: AppColors.error,
            ),
            title: const Text('强制重新加载缓存'),
            subtitle: const Text('重新从存储加载缓存数据'),
            onTap: () async {
              Navigator.pop(context); // 关闭drawer

              AppSnackBar.showInfo(
                context,
                '正在重新加载缓存...',
                duration: const Duration(seconds: 1),
              );

              final result = await CacheDebugTool.forceReloadCache();

              if (result['success']) {
                AppSnackBar.showSuccess(
                  context,
                  '缓存重新加载成功，共 ${result['lessons_count']} 个课程',
                  duration: const Duration(seconds: 3),
                );
              } else {
                AppSnackBar.showError(
                  context,
                  '缓存重新加载失败: ${result['error']}',
                  duration: const Duration(seconds: 3),
                );
              }
            },
          ),
          // Provider 刷新功能已移除（未使用）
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
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary!),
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
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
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
                const SizedBox(
                  width: 180,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '课程列表',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      Text(
                        '选择要学习的课程',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_filterDigit != null)
                  InputChip(
                    label: Text('前缀: ${_filterDigit!}'),
                    visualDensity: const VisualDensity(horizontal: -3, vertical: -3),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onDeleted: () {
                      setState(() => _filterDigit = null);
                    },
                  ),
              ],
            ),
          ),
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
                    ),
                  ),
                ),
                title: Text(
                  lesson.title,
                  style: TextStyle(
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    color: isSelected ? AppColors.primary : Colors.black87,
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
                selectedTileColor: AppColors.infoBackground,
                onTap: () {
                  setState(() {
                    currentLessonIndex = originalIndex;
                  });
                  _saveProgress();
                  Navigator.pop(context);
                },
              );
            },
          ),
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
                    setState(() => currentLessonIndex--);
                    _saveProgress();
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
                    setState(() => currentLessonIndex++);
                    _saveProgress();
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

  void _showInfoDialog() {
    AppDialog.showInfo(
      context,
      title: '关于应用',
      message: '英语阅读理解学习平台\n\n'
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
      buttonText: '确定',
    );
  }

  void _navigateToTestPage() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const TestPage(),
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
}

// ============================================================================
// ⚙️ 阅读设置组件 - 字体、高亮等个性化设置
// ============================================================================

class ReadingSettings extends StatefulWidget {
  final ReadingPreferences preferences;
  final Function(ReadingPreferences) onPreferencesChange;

  const ReadingSettings({
    super.key,
    required this.preferences,
    required this.onPreferencesChange,
  });

  @override
  State<ReadingSettings> createState() => _ReadingSettingsState();
}

class _ReadingSettingsState extends State<ReadingSettings> {
  bool isExpanded = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => isExpanded = !isExpanded),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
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
                      Icons.settings,
                      color: Colors.indigo[600],
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '阅读设置',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          '自定义阅读体验',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    isExpanded ? Icons.expand_less : Icons.expand_more,
                    color: Colors.grey[400],
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildFontSizeSettings(),
                  const SizedBox(height: 24),
                  _buildFontFamilySettings(),
                  const SizedBox(height: 24),
                  _buildVocabularyHighlightSettings(),
                  const SizedBox(height: 24),
                  _buildPreview(),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFontSizeSettings() {
    final fontSizes = [
      {'label': '小', 'value': 14},
      {'label': '中', 'value': 16},
      {'label': '大', 'value': 18},
      {'label': '特大', 'value': 20},
      {'label': '超大', 'value': 24},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.text_fields, size: 16, color: Colors.black54),
            SizedBox(width: 8),
            Text(
              '字体大小',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: fontSizes.map((size) {
            final isSelected = widget.preferences.fontSize == size['value'];
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: InkWell(
                  onTap: () => widget.onPreferencesChange(
                    widget.preferences.copyWith(fontSize: size['value'] as int),
                  ),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected ? Colors.indigo : Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected ? Colors.indigo : Colors.grey[300]!,
                      ),
                    ),
                    child: Text(
                      size['label'] as String,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.black87,
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 8),
        Text(
          '当前: ${widget.preferences.fontSize}px',
          style: const TextStyle(
            fontSize: 12,
            color: Colors.black54,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildFontFamilySettings() {
    final fontFamilies = [
      {'label': 'Roboto', 'value': 'Roboto'},
      {'label': 'Times', 'value': 'Times'},
      {'label': 'Arial', 'value': 'Arial'},
      {'label': 'Georgia', 'value': 'Georgia'},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.font_download, size: 16, color: Colors.black54),
            SizedBox(width: 8),
            Text(
              '字体样式',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: fontFamilies.map((font) {
            final isSelected = widget.preferences.fontFamily == font['value'];
            return InkWell(
              onTap: () => widget.onPreferencesChange(
                widget.preferences
                    .copyWith(fontFamily: font['value'] as String),
              ),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? Colors.indigo : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSelected ? Colors.indigo : Colors.grey[300]!,
                  ),
                ),
                child: Text(
                  font['label'] as String,
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.black87,
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                    fontFamily: font['value'] as String,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildVocabularyHighlightSettings() {
    return Row(
      children: [
        Icon(
          widget.preferences.showVocabularyHighlight
              ? Icons.visibility
              : Icons.visibility_off,
          size: 16,
          color: Colors.black54,
        ),
        const SizedBox(width: 8),
        const Expanded(
          child: Text(
            '词汇高亮显示',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ),
        Switch(
          value: widget.preferences.showVocabularyHighlight,
          onChanged: (value) => widget.onPreferencesChange(
            widget.preferences.copyWith(showVocabularyHighlight: value),
          ),
          activeThumbColor: Colors.indigo,
        ),
      ],
    );
  }

  Widget _buildPreview() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '预览效果：',
            style: TextStyle(
              fontSize: 12,
              color: Colors.black54,
            ),
          ),
          const SizedBox(height: 8),
          RichText(
            text: TextSpan(
              style: TextStyle(
                fontSize: widget.preferences.fontSize.toDouble(),
                color: Colors.black87,
                height: 1.5,
                fontFamily: widget.preferences.fontFamilyStyle,
              ),
              children: [
                const TextSpan(text: 'Sally wants a '),
                TextSpan(
                  text: 'dog',
                  style: TextStyle(
                    backgroundColor: widget.preferences.showVocabularyHighlight
                        ? Colors.yellow[200]
                        : null,
                    fontWeight: widget.preferences.showVocabularyHighlight
                        ? FontWeight.bold
                        : null,
                  ),
                ),
                const TextSpan(
                    text: '. Can I have a dog? Sally asks mom and dad.'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '大小: ${widget.preferences.fontSize}px | 字体: ${widget.preferences.fontFamily} | 高亮: ${widget.preferences.showVocabularyHighlight ? '开启' : '关闭'}',
            style: const TextStyle(
              fontSize: 12,
              color: Colors.black38,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 📖 课程内容组件 - 核心学习功能 (故事、词汇、句子、测试)
// ============================================================================

class LessonContent extends StatefulWidget {
  final Lesson lesson;
  final ReadingPreferences readingPreferences;
  final TTSService ttsService;
  final ProgressService progressService;
  final bool showChrome;
  final ValueChanged<bool>? onChromeVisibilityChange;

  const LessonContent({
    super.key,
    required this.lesson,
    required this.readingPreferences,
    required this.ttsService,
    required this.progressService,
    this.showChrome = true,
    this.onChromeVisibilityChange,
  });

  @override
  State<LessonContent> createState() => _LessonContentState();
}

class _LessonContentState extends State<LessonContent>
    with TickerProviderStateMixin {
  late TabController _tabController;
  bool _isShowingWordDialog = false;
  String? _longPressHighlightedWord;

  void _setLongPressHighlight(String word) {
    if (_longPressHighlightedWord == word) return;
    setState(() {
      _longPressHighlightedWord = word;
    });
  }

  void _clearLongPressHighlight() {
    if (_longPressHighlightedWord == null) return;
    setState(() {
      _longPressHighlightedWord = null;
    });
  }
  Map<int, String> selectedAnswers = {};
  bool showResults = false;
  int score = 0;
  Set<String> highlightedWords = {};
  late ScrollController _scrollController;
  double _lastOffset = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _updateHighlightedWords();
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _scrollController = ScrollController();
    _scrollController.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(LessonContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.readingPreferences.showVocabularyHighlight !=
        widget.readingPreferences.showVocabularyHighlight) {
      _updateHighlightedWords();
    }
    if (oldWidget.lesson.lesson != widget.lesson.lesson) {
      // 切换课程时重置状态
      selectedAnswers.clear();
      showResults = false;
      score = 0;
      _updateHighlightedWords();
    }
  }

  void _updateHighlightedWords() {
    if (widget.readingPreferences.showVocabularyHighlight) {
      highlightedWords =
          widget.lesson.vocabulary.map((v) => v.word.toLowerCase()).toSet();
    } else {
      highlightedWords.clear();
    }
    setState(() {});
  }

  @override
  void dispose() {
    _tabController.dispose();
    widget.ttsService.stop();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final current = _scrollController.position.pixels;
    final direction = current > _lastOffset
        ? ScrollDirection.reverse
        : ScrollDirection.forward;
    _lastOffset = current;
    if (widget.onChromeVisibilityChange == null) return;
    // 仅在词汇/句子/练习题三个页签里响应（索引1/2/3）
    if (_tabController.index == 1 ||
        _tabController.index == 2 ||
        _tabController.index == 3) {
      if (direction == ScrollDirection.reverse && widget.showChrome) {
        widget.onChromeVisibilityChange!(false);
      } else if (direction == ScrollDirection.forward && !widget.showChrome) {
        widget.onChromeVisibilityChange!(true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          child: widget.showChrome
              ? Container(
                  key: const ValueKey('tabs-visible'),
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
                  child: TabBar(
                    controller: _tabController,
                    tabs: [
                      _buildCompactTab(Icons.book, '阅读故事'),
                      _buildCompactTab(Icons.visibility, '词汇学习'),
                      _buildCompactTab(Icons.chat_bubble, '重点句子'),
                      _buildCompactTab(Icons.quiz, '练习题'),
                    ],
                    labelColor: AppColors.primary,
                    unselectedLabelColor: Colors.grey[600],
                    indicatorColor: AppColors.primary,
                    indicatorWeight: 3,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                    isScrollable: false,
                  ),
                )
              : const SizedBox.shrink(key: ValueKey('tabs-hidden')),
        ),
        SizedBox(height: widget.showChrome ? 16 : 8),
        Expanded(
          child: Stack(
            children: [
              Container(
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
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildStoryTab(),
                    _buildVocabularyTab(scrollController: _scrollController),
                    _buildSentencesTab(scrollController: _scrollController),
                    _buildQuizTab(scrollController: _scrollController),
                  ],
                ),
              ),
              if (_tabController.index == 0)
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: FloatingActionButton(
                    mini: true,
                    onPressed: _showFullScreenReading,
                    backgroundColor: Colors.black.withValues(alpha: 0.75),
                    foregroundColor: Colors.white,
                    child: const Icon(Icons.fullscreen),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// 构建故事阅读标签页
  Widget _buildStoryTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.book, color: AppColors.primary, size: 24),
              const SizedBox(width: 8),
              const Text(
                '故事阅读',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: () => _speakFullStory(),
                icon: Icon(
                  widget.ttsService.isSpeakingId('full_story')
                      ? Icons.stop_circle
                      : Icons.play_circle,
                  color: AppColors.primary,
                ),
                tooltip: '朗读全文',
              ),
            ],
          ),
          const SizedBox(height: 24),
          _buildClickableContent(widget.lesson.content),
          if (widget.readingPreferences.showVocabularyHighlight) ...[
            const SizedBox(height: 24),
            _buildVocabularyHighlightSection(),
          ] else ...[
            const SizedBox(height: 24),
            _buildHighlightDisabledSection(),
          ],
        ],
      ),
    );
  }

  /// 🎯 FULLSCREEN: 显示全屏阅读界面
  ///
  /// 功能特点：
  /// - 白底黑字配色方案 (已从 Sepia 色修改)
  /// - 支持单词点击朗读和长按查释义
  /// - 右上角浮动退出按钮
  /// - 沉浸式阅读体验
  ///
  /// 搜索关键词: FULLSCREEN, 全屏阅读, _showFullScreenReading
  /// 最后修改: 2025-01-XX (配色改为白底黑字)
  void _showFullScreenReading() async {
    await showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'fullscreen',
      barrierColor: Colors.black26,
      pageBuilder: (context, anim1, anim2) {
        return SafeArea(
          child: Material(
            color: Colors.white, // 🎨 THEME: 全屏阅读白色背景 (搜索: THEME)
            child: Stack(
              children: [
                Positioned.fill(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 8),
                        // 标题行
                        Row(
                          children: [
                            const Icon(Icons.menu_book,
                                color: Colors.black87, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '全文阅读',
                                style: TextStyle(
                                  color: Colors.black87,
                                  fontSize: widget.readingPreferences.fontSize
                                          .toDouble() +
                                      2,
                                  fontWeight: FontWeight.w600,
                                  fontFamily:
                                      widget.readingPreferences.fontFamilyStyle,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // 正文
                        DefaultTextStyle(
                          style: TextStyle(
                            color: Colors.black87,
                            height: 1.7,
                            fontSize:
                                widget.readingPreferences.fontSize.toDouble(),
                            fontFamily:
                                widget.readingPreferences.fontFamilyStyle,
                          ),
                          child: _buildClickableContent(widget.lesson.content),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: 16,
                  top: 16,
                  child: FloatingActionButton(
                    mini: true,
                    backgroundColor: Colors.black87,
                    foregroundColor: Colors.white,
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: const Icon(Icons.fullscreen_exit),
                  ),
                ),
              ],
            ),
          ),
        );
      },
      transitionDuration: const Duration(milliseconds: 200),
      transitionBuilder: (context, anim, _, child) {
        return FadeTransition(opacity: anim, child: child);
      },
    );
  }

  /// 构建可点击的文本内容
  Widget _buildClickableContent(String content) {
    final paragraphs = content.split('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: paragraphs.map((paragraph) {
        if (paragraph.trim().isEmpty) return const SizedBox(height: 8);

        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: _buildClickableParagraph(paragraph),
        );
      }).toList(),
    );
  }

  /// 🔍 WORD_CLICK: 构建可点击的段落 - 单词交互核心逻辑
  ///
  /// 功能特点：
  /// - 单词点击：朗读发音
  /// - 单词长按：显示释义弹窗
  /// - 词汇高亮：课程词汇下划线标记
  /// - 智能分词：正确处理标点符号
  ///
  /// 搜索关键词: WORD_CLICK, 单词点击, GestureDetector
  Widget _buildClickableParagraph(String paragraph) {
    final tokenReg = RegExp(r'(\s+|[.,!?;:"()[\]{}]|[^\s.,!?;:\"()\[\]{}]+)');
    final parts = tokenReg
        .allMatches(paragraph)
        .map((m) => m.group(0)!)
        .where((t) => t.isNotEmpty)
        .toList();
    final List<Widget> widgets = [];

    for (int i = 0; i < parts.length; i++) {
      final part = parts[i];

      if (part.isEmpty) continue;

      if (RegExp(r'^\s+$').hasMatch(part)) {
        // 空格部分
        widgets.add(Text(
          part,
          style: TextStyle(
            fontSize: widget.readingPreferences.fontSize.toDouble(),
            color: Colors.black87,
            height: 1.6,
            fontFamily: widget.readingPreferences.fontFamilyStyle,
          ),
        ));
      } else if (RegExp(r'^[.,!?;:"()[\]{}]+$').hasMatch(part)) {
        // 标点符号部分
        widgets.add(Text(
          part,
          style: TextStyle(
            fontSize: widget.readingPreferences.fontSize.toDouble(),
            color: Colors.black87,
            height: 1.6,
            fontFamily: widget.readingPreferences.fontFamilyStyle,
          ),
        ));
      } else {
        // 单词部分
        final cleanWord = part.replaceAll(RegExp(r'[^\w]'), '').toLowerCase();
        final isLongPressingThis = _longPressHighlightedWord == cleanWord;
        final shouldHighlight =
            widget.readingPreferences.showVocabularyHighlight &&
                highlightedWords.contains(cleanWord);
        final isVocabWord = widget.lesson.vocabulary
            .any((vocab) => vocab.word.toLowerCase() == cleanWord);

        widgets.add(GestureDetector(
          onTap: () => _speakWord(part), // 🔊 TTS: 点击朗读
          onLongPressStart: (_) async {
            _setLongPressHighlight(cleanWord);
            try {
              await _showWordMeaning(context, cleanWord, part);
            } finally {
              _clearLongPressHighlight();
            }
          }, // 🔍 SEARCH: 长按开始即弹窗
          child: Container(
            decoration: BoxDecoration(
              color: isLongPressingThis
                  ? Colors.yellow[300]
                  : (shouldHighlight ? Colors.yellow[200] : null),
              borderRadius: BorderRadius.circular(2),
              border: isVocabWord
                  ? Border(
                      bottom: BorderSide(
                        color: AppColors.infoLight,
                        width: 1,
                        style: BorderStyle.solid,
                      ),
                    )
                  : null,
            ),
            child: Text(
              part,
              style: TextStyle(
                fontSize: widget.readingPreferences.fontSize.toDouble(),
                fontWeight: (shouldHighlight || isLongPressingThis)
                    ? FontWeight.bold
                    : null,
                color: Colors.black87,
                height: 1.6,
                fontFamily: widget.readingPreferences.fontFamilyStyle,
              ),
            ),
          ),
        ));
      }

      // 不再手动插入空格，由 token 本身携带空白；避免破坏标点。
    }

    return Wrap(
      children: widgets,
    );
  }

  /// 构建词汇高亮控制区域
  Widget _buildVocabularyHighlightSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.infoBackground,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.info),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb, color: AppColors.primary, size: 16),
              const SizedBox(width: 8),
              const Text(
                '点击词汇控制高亮显示',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.lesson.vocabulary.map((vocab) {
              final isHighlighted =
                  highlightedWords.contains(vocab.word.toLowerCase());
              return InkWell(
                onTap: () => _toggleWordHighlight(vocab.word),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isHighlighted ? Colors.yellow[200] : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isHighlighted
                          ? Colors.yellow[600]!
                          : AppColors.info,
                    ),
                  ),
                  child: Text(
                    vocab.word,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color:
                          isHighlighted ? Colors.yellow[800] : AppColors.primary,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  /// 构建高亮功能关闭提示区域
  Widget _buildHighlightDisabledSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, color: Colors.grey[600], size: 16),
              const SizedBox(width: 8),
              const Text(
                '词汇高亮已关闭',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            '您可以在左侧侧边栏的"阅读设置"中开启词汇高亮功能',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  /// 构建词汇学习标签页
  Widget _buildVocabularyTab({ScrollController? scrollController}) {
    final vocabularyList = widget.lesson.vocabulary;
    
    return Column(
      children: [
        // 固定头部
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.visibility, color: AppColors.success, size: 24),
                  SizedBox(width: 8),
                  Text(
                    '词汇学习',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.successBackground,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.success),
                ),
                child: Row(
                  children: [
                    Icon(Icons.volume_up, color: AppColors.success, size: 16),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        '语音朗读功能：点击 🔊 按钮可以朗读单词和释义，帮助您学习正确发音',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.success,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // 优化后的列表
        Expanded(
          child: ListView.builder(
            controller: scrollController,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            itemCount: vocabularyList.length,
            cacheExtent: 500, // 增加缓存范围
            addAutomaticKeepAlives: false, // 减少内存占用
            addRepaintBoundaries: true, // 优化重绘
            physics: const BouncingScrollPhysics(), // 更流畅的滚动
            itemBuilder: (context, index) {
              return _buildVocabularyCard(vocabularyList[index], index);
            },
          ),
        ),
      ],
    );
  }

  /// 构建词汇卡片
  Widget _buildVocabularyCard(Vocabulary vocab, int index) {
    final vocabId = 'vocab-$index';
    final isPlaying = widget.ttsService.isSpeakingId(vocabId);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: AppColors.gradientSuccess,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.success, width: 2),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vocab.word,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                    fontFamily: widget.readingPreferences.fontFamilyStyle,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  vocab.meaning,
                  style: TextStyle(
                    fontSize: 20,
                    color: Colors.grey[600],
                    fontFamily: widget.readingPreferences.fontFamilyStyle,
                  ),
                ),
              ],
            ),
          ),
          Column(
            children: [
              IconButton(
                onPressed: () => _speakVocabulary(vocab, vocabId),
                icon: Icon(
                  isPlaying ? Icons.stop_circle : Icons.play_circle,
                  color: isPlaying ? AppColors.error : AppColors.success,
                  size: 32,
                ),
                tooltip: '朗读单词和释义',
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildMiniSpeakButton(
                      '🔊 单词',
                      () => widget.ttsService
                          .speakWord(vocab.word, id: '$vocabId-word'),
                      '$vocabId-word',
                      AppColors.primary),
                  const SizedBox(width: 4),
                  _buildMiniSpeakButton(
                      '🔊 释义',
                      () => widget.ttsService.speak(vocab.meaning.split(';')[0],
                          id: '$vocabId-meaning'),
                      '$vocabId-meaning',
                      Colors.purple),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 构建小型朗读按钮
  Widget _buildMiniSpeakButton(
      String text, VoidCallback onTap, String id, Color color) {
    final isPlaying = widget.ttsService.isSpeakingId(id);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isPlaying ? color : color.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 10,
            color: isPlaying ? Colors.white : color,
          ),
        ),
      ),
    );
  }

  /// 构建重点句子标签页
  Widget _buildSentencesTab({ScrollController? scrollController}) {
    final sentencesList = widget.lesson.sentences;
    
    return Column(
      children: [
        // 固定头部
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.chat_bubble, color: Colors.purple, size: 24),
                  SizedBox(width: 8),
                  Text(
                    '重点句子解析',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.purple[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.purple[200]!),
                ),
                child: Row(
                  children: [
                    Icon(Icons.volume_up, color: Colors.purple[600], size: 16),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        '句子朗读功能：点击每个句子右侧的 🔊 按钮可以朗读英文句子，帮助您练习发音和语调',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.purple,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // 优化后的列表
        Expanded(
          child: ListView.builder(
            controller: scrollController,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            itemCount: sentencesList.length,
            cacheExtent: 500, // 增加缓存范围
            addAutomaticKeepAlives: false, // 减少内存占用
            addRepaintBoundaries: true, // 优化重绘
            physics: const BouncingScrollPhysics(), // 更流畅的滚动
            itemBuilder: (context, index) {
              return _buildSentenceCard(sentencesList[index], index);
            },
          ),
        ),
      ],
    );
  }

  /// 构建句子卡片
  Widget _buildSentenceCard(Sentence sentence, int index) {
    final sentenceId = 'sentence-$index';
    final isPlaying = widget.ttsService.isSpeakingId(sentenceId);

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: AppColors.gradientLesson,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.purple[200]!, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '"${sentence.text}"',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w500,
                    fontStyle: FontStyle.italic,
                    color: Colors.black87,
                    fontFamily: widget.readingPreferences.fontFamilyStyle,
                  ),
                ),
              ),
              IconButton(
                onPressed: () =>
                    widget.ttsService.speak(sentence.text, id: sentenceId),
                icon: Icon(
                  isPlaying ? Icons.stop_circle : Icons.play_circle,
                  color: isPlaying ? AppColors.error : Colors.purple,
                  size: 28,
                ),
                tooltip: '朗读句子',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.purple[100]!),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '📝 解析：',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.purple,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    sentence.note,
                    style: TextStyle(
                      fontSize: 20,
                      color: Colors.grey[600],
                      fontFamily: widget.readingPreferences.fontFamilyStyle,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              _buildMiniSpeakButton(
                  '🔊 慢速',
                  () => widget.ttsService
                      .speakSentenceSlow(sentence.text, id: '$sentenceId-slow'),
                  '$sentenceId-slow',
                  Colors.indigo),
              const SizedBox(width: 8),
              _buildMiniSpeakButton(
                  '🔊 快速',
                  () => widget.ttsService
                      .speakSentenceFast(sentence.text, id: '$sentenceId-fast'),
                  '$sentenceId-fast',
                  AppColors.warning),
            ],
          ),
        ],
      ),
    );
  }

  /// 构建练习题标签页
  Widget _buildQuizTab({ScrollController? scrollController}) {
    return SingleChildScrollView(
      controller: scrollController,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.quiz, color: AppColors.warning, size: 24),
              const SizedBox(width: 8),
              const Text(
                '练习题',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const Spacer(),
              if (showResults) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.successBackground,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.emoji_events,
                          color: AppColors.success, size: 16),
                      const SizedBox(width: 4),
                      Text(
                        '得分: $score/${widget.lesson.questions.length}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: _resetQuiz,
                  icon: const Icon(Icons.refresh),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 24),
          ...widget.lesson.questions.asMap().entries.map((entry) {
            final qIndex = entry.key;
            final question = entry.value;
            return _buildQuestionCard(question, qIndex);
          }).toList(),
          if (!showResults) ...[
            const SizedBox(height: 24),
            _buildSubmitSection(),
          ],
        ],
      ),
    );
  }

  /// 构建问题卡片
  Widget _buildQuestionCard(Question question, int qIndex) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  question.q,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                    fontFamily: widget.readingPreferences.fontFamilyStyle,
                  ),
                ),
              ),
              IconButton(
                onPressed: () =>
                    widget.ttsService.speak(question.q, id: 'question-$qIndex'),
                icon: Icon(
                  widget.ttsService.isSpeakingId('question-$qIndex')
                      ? Icons.stop_circle
                      : Icons.play_circle,
                  color: AppColors.warning,
                ),
                tooltip: '朗读题目',
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...['A', 'B', 'C', 'D'].map((key) {
            final value = question.options.getOption(key);
            if (value == null) return const SizedBox.shrink();

            final isSelected = selectedAnswers[qIndex] == key;
            final isCorrect = question.answer == key;
            final isWrong = showResults && isSelected && !isCorrect;
            final shouldShowCorrect = showResults && isCorrect;

            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                onTap:
                    showResults ? null : () => _handleAnswerSelect(qIndex, key),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isWrong
                        ? AppColors.errorBackground
                        : shouldShowCorrect
                            ? AppColors.successBackground
                            : isSelected
                                ? AppColors.infoBackground
                                : Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isWrong
                          ? AppColors.errorLight
                          : shouldShowCorrect
                              ? AppColors.successLight
                              : isSelected
                                  ? AppColors.infoLight
                                  : Colors.grey[200]!,
                      width: 2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$key. $value',
                          style: TextStyle(
                            fontSize: 20,
                            color: isWrong
                                ? AppColors.errorDark
                                : shouldShowCorrect
                                    ? AppColors.successDark
                                    : isSelected
                                        ? AppColors.primaryDark
                                        : Colors.black87,
                            fontFamily:
                                widget.readingPreferences.fontFamilyStyle,
                          ),
                        ),
                      ),
                      if (showResults) ...[
                        if (isCorrect)
                          const Icon(Icons.check_circle,
                              color: AppColors.success, size: 20)
                        else if (isWrong)
                          const Icon(Icons.cancel, color: AppColors.error, size: 20),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  /// 🎨 UI: 构建紧凑型标签页 - 响应式布局
  ///
  /// 功能：
  /// - 根据屏幕宽度自动调整显示模式
  /// - 宽屏：图标 + 文字水平排列
  /// - 窄屏：仅显示图标，节省空间
  ///
  /// 搜索关键词: COMPACT_TAB, 响应式标签, _buildCompactTab
  Widget _buildCompactTab(IconData icon, String text) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // 获取屏幕宽度
        final screenWidth = MediaQuery.of(context).size.width;
        final tabWidth = screenWidth / 4; // 4个标签平分宽度

        // 如果每个标签宽度小于80px，只显示图标
        if (tabWidth < 80) {
          return Tab(
            height: 40, // 固定高度，只显示图标
            child: Icon(icon, size: 20),
          );
        }
        // 如果每个标签宽度小于120px，显示图标和简化文字
        else if (tabWidth < 120) {
          final shortText = _getShortText(text);
          return Tab(
            height: 40,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    shortText,
                    style: const TextStyle(fontSize: 11),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          );
        }
        // 宽屏模式：显示完整图标和文字
        else {
          return Tab(
            height: 40,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    text,
                    style: const TextStyle(fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          );
        }
      },
    );
  }

  /// 获取简化文字
  String _getShortText(String text) {
    switch (text) {
      case '阅读故事':
        return '阅读';
      case '词汇学习':
        return '词汇';
      case '重点句子':
        return '句子';
      case '练习题':
        return '练习';
      default:
        return text.length > 2 ? text.substring(0, 2) : text;
    }
  }

  /// 构建提交答案区域
  Widget _buildSubmitSection() {
    return Center(
      child: Column(
        children: [
          ElevatedButton(
            onPressed: selectedAnswers.length == widget.lesson.questions.length
                ? _submitQuiz
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.warning,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              '提交答案',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '已完成 ${selectedAnswers.length}/${widget.lesson.questions.length} 题',
            style: const TextStyle(
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  // 辅助方法
  void _speakFullStory() {
    widget.ttsService.speak(widget.lesson.content, id: 'full_story');
  }

  void _speakWord(String word) {
    widget.ttsService.speakWord(word);
  }

  /// 🔍 SEARCH: 显示单词释义弹窗 - 长按单词查释义核心功能
  ///
  /// 功能流程：
  /// 1. 优先查找课程词汇表中的释义
  /// 2. 如果没找到，查询离线字典 (ECDICT)
  /// 3. 找到则显示释义弹窗 (包含朗读功能)
  /// 4. 都没找到则显示在线查词选项对话框
  ///
  /// 🚀 性能优化：添加即时加载指示器，避免用户感觉延迟
  ///
  /// 搜索关键词: SEARCH, 单词释义, _showWordMeaning, 离线字典
  Future<void> _showWordMeaning(
      BuildContext context, String cleanWord, String originalWord) async {
    if (_isShowingWordDialog) return;
    // 查找对应的词汇释义
    final vocabulary = widget.lesson.vocabulary.firstWhere(
      (vocab) => vocab.word.toLowerCase() == cleanWord,
      orElse: () => Vocabulary(word: originalWord, meaning: ''),
    );

    // 如果找到了课程词汇，显示课程词汇释义
    if (vocabulary.meaning.isNotEmpty) {
      _isShowingWordDialog = true;
      await showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Icon(Icons.translate, color: AppColors.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    vocabulary.word,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => widget.ttsService.speakWord(vocabulary.word),
                  icon: Icon(
                    Icons.volume_up,
                    color: AppColors.primary,
                    size: 20,
                  ),
                  tooltip: '朗读单词',
                ),
              ],
            ),
            content: Container(
              constraints: const BoxConstraints(maxWidth: 300),
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.infoBackground,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.info),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.lightbulb_outline,
                            color: AppColors.primary, size: 16),
                        const SizedBox(width: 8),
                        const Text(
                          '中文释义',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    vocabulary.meaning,
                    style: const TextStyle(
                      fontSize: 16,
                      color: Colors.black87,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      TextButton.icon(
                        onPressed: () =>
                            widget.ttsService.speakWord(vocabulary.word),
                        icon: const Icon(Icons.play_circle, size: 18),
                        label: const Text('朗读单词'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.success,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => widget.ttsService
                            .speak(vocabulary.meaning.split(';')[0]),
                        icon: const Icon(Icons.record_voice_over, size: 18),
                        label: const Text('朗读释义'),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.purple[600],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('关闭'),
              ),
            ],
          );
        },
      );
      _isShowingWordDialog = false;
    } else {
      // 🚀 性能优化：立即显示加载指示器，避免用户感觉卡顿
      _isShowingWordDialog = true;
      
      // 显示加载对话框
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  '查询中 "$originalWord"',
                  style: const TextStyle(fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  '正在查询词典...',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        },
      );
      
      // 如果没有找到课程词汇释义，尝试查询离线字典
      try {
        final dictionaryEntry =
            await EnhancedDictionaryService.lookupWord(cleanWord).timeout(
          const Duration(seconds: 5), // 添加超时保护
          onTimeout: () => null,
        );

        // 关闭加载对话框
        Navigator.of(context).pop();

        if (dictionaryEntry != null) {
          // 显示离线字典释义
          await _showDictionaryMeaning(context, dictionaryEntry, originalWord);
        } else {
          // 显示 Gemini AI 查询选项
          await _showGeminiQueryOption(context, cleanWord, originalWord);
        }
      } catch (e) {
        // 关闭加载对话框
        if (Navigator.canPop(context)) {
          Navigator.of(context).pop();
        }
        // 出错显示提示
        AppSnackBar.showError(
          context,
          '查询失败，请检查网络连接',
          duration: const Duration(seconds: 2),
        );
      } finally {
        _isShowingWordDialog = false;
      }
    }
  }

  

  /// 🔍 DICTIONARY: 显示离线字典释义弹窗（带 Gemini 选项卡）
  ///
  /// 功能：显示从 ECDICT 离线字典查询到的单词释义
  /// 包含音标、中文释义、朗读功能等完整信息
  /// 支持切换到 Gemini AI 查询
  ///
  /// 搜索关键词: DICTIONARY, 离线字典, _showDictionaryMeaning
  Future<void> _showDictionaryMeaning(
      BuildContext context, DictionaryResult entry, String originalWord) async {
    _isShowingWordDialog = true;
    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return WordDefinitionTabbedDialog(
          word: entry.word,
          dictionaryResult: entry,
          ttsService: widget.ttsService,
        );
      },
    );
    _isShowingWordDialog = false;
  }

  /// 旧的单独字典对话框（保留作为备用）
  Future<void> _showDictionaryMeaningOld(
      BuildContext context, DictionaryResult entry, String originalWord) async {
    _isShowingWordDialog = true;
    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(Icons.book, color: Colors.indigo[600], size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.word,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.indigo[800],
                      ),
                    ),
                    if (entry.formattedPhonetic.isNotEmpty)
                      Text(
                        entry.formattedPhonetic,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => widget.ttsService.speakWord(entry.word),
                icon: Icon(
                  Icons.volume_up,
                  color: Colors.indigo[600],
                  size: 20,
                ),
                tooltip: '朗读单词',
              ),
            ],
          ),
          content: Container(
            constraints: const BoxConstraints(
              maxWidth: 350,
              maxHeight: 400, // 限制最大高度
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 释义标题
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.indigo[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.indigo[200]!),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.translate,
                          color: Colors.indigo[600], size: 16),
                      const SizedBox(width: 8),
                      Text(
                        entry.source == 'Free Dictionary API' ? '英文释义' : '中文释义',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Colors.indigo,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.successBackground,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          entry.source == 'Free Dictionary API'
                              ? '在线词典'
                              : '离线词典',
                          style: TextStyle(
                            fontSize: 10,
                            color: AppColors.successDark,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 释义内容 - 使用滚动容器（固定高度，避免布局冲突）
                SizedBox(
                  height: 220,
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 主要释义
                        Text(
                          entry.primaryMeaning.isNotEmpty
                              ? entry.primaryMeaning
                              : '暂无释义',
                          style: const TextStyle(
                            fontSize: 16,
                            color: Colors.black87,
                            height: 1.4,
                            fontWeight: FontWeight.w500,
                          ),
                        ),

                        // 调试信息（临时）
                        if (entry.primaryMeaning.isEmpty)
                          Container(
                            margin: const EdgeInsets.only(top: 8),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.errorBackground,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: AppColors.error),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '调试信息:',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.errorDark,
                                  ),
                                ),
                                Text(
                                  'Word: ${entry.word}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.error,
                                  ),
                                ),
                                Text(
                                  'Meanings: ${entry.meanings}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.error,
                                  ),
                                ),
                                Text(
                                  'Source: ${entry.source}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.error,
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // 其他释义（如果有多个）
                        if (entry.meanings.length > 1) ...[
                          const SizedBox(height: 8),
                          ...entry.meanings.skip(1).map((meaning) => Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '• $meaning',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey[700],
                                    height: 1.3,
                                  ),
                                ),
                              )),
                        ],

                        // 例句（如果有）
                        if (entry.hasExamples) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.infoBackground,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: AppColors.info),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.format_quote,
                                        color: AppColors.primary, size: 14),
                                    const SizedBox(width: 4),
                                    Text(
                                      '例句',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primaryDark,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  entry.firstExample,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey[700],
                                    fontStyle: FontStyle.italic,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // 词性信息（如果有）
                        if (entry.partOfSpeech.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.warningBackground,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              entry.partOfSpeech,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.warningDark,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // 操作按钮
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton.icon(
                      onPressed: () => widget.ttsService.speakWord(entry.word),
                      icon: const Icon(Icons.play_circle, size: 18),
                      label: const Text('朗读单词'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.success,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () =>
                          widget.ttsService.speak(entry.primaryMeaning),
                      icon: const Icon(Icons.record_voice_over, size: 18),
                      label: const Text('朗读释义'),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.purple[600],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('关闭'),
            ),
          ],
        );
      },
    );
    _isShowingWordDialog = false;
  }

  /// 🤖 GEMINI: 显示 Gemini AI 查询选项
  ///
  /// 功能：当没有找到课程词汇和离线字典时，提供 Gemini AI 查询选项
  ///
  /// 搜索关键词: GEMINI, AI查询, _showGeminiQueryOption
  Future<void> _showGeminiQueryOption(
      BuildContext context, String cleanWord, String originalWord) async {
    if (_isShowingWordDialog) return;
    
    _isShowingWordDialog = true;
    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(Icons.psychology, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '未找到释义',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '单词 "$originalWord" 在课程词汇和离线字典中都没有找到释义。',
                style: const TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.infoBackground,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.info),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.psychology, color: AppColors.primaryDark, size: 16),
                        const SizedBox(width: 8),
                        Text(
                          '使用 Gemini AI 查询',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '通过 Google AI Studio 的 Gemini API 获取详细的单词释义，包括发音、定义、例句和词源信息。',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.primaryDark,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            ElevatedButton.icon(
              onPressed: () async {
                Navigator.of(context).pop();
                await _queryGeminiWord(context, cleanWord, originalWord);
              },
              icon: const Icon(Icons.psychology, size: 16),
              label: const Text('AI 查询'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        );
      },
    );
    _isShowingWordDialog = false;
  }

  /// 🤖 GEMINI: 查询 Gemini AI 单词释义
  ///
  /// 功能：调用 Gemini API 查询单词释义并显示结果
  ///
  /// 搜索关键词: GEMINI, AI查询, _queryGeminiWord
  Future<void> _queryGeminiWord(
      BuildContext context, String cleanWord, String originalWord) async {
    if (_isShowingWordDialog) return;
    
    final geminiService = GeminiService();
    
    // 检查是否已配置 API Key
    final hasApiKey = await geminiService.hasApiKey();
    if (!hasApiKey) {
      _showSnackBar('请先在设置中配置 Gemini API Key', isError: true);
      return;
    }

    _isShowingWordDialog = true;
    
    // 显示加载对话框
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(
                '正在查询 "$originalWord"...',
                style: const TextStyle(fontSize: 16),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                '通过 Gemini AI 获取详细释义',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        );
      },
    );

    try {
      // 调用 Gemini API
      final definition = await geminiService.queryWord(cleanWord);
      
      // 关闭加载对话框
      Navigator.of(context).pop();
      
      // 显示结果
      await showDialog(
        context: context,
        builder: (BuildContext context) {
          return GeminiWordDialog(
            definition: definition,
            ttsService: widget.ttsService,
          );
        },
      );
      
    } catch (e) {
      // 关闭加载对话框
      Navigator.of(context).pop();
      
      // 显示错误信息
      _showSnackBar('查询失败: $e', isError: true);
    }
    
    _isShowingWordDialog = false;
  }

  /// 显示提示消息
  void _showSnackBar(String message, {bool isError = false}) {
    if (mounted) {
      if (isError) {
        AppSnackBar.showError(
          context,
          message,
          duration: const Duration(seconds: 3),
        );
      } else {
        AppSnackBar.showSuccess(
          context,
          message,
          duration: const Duration(seconds: 3),
        );
      }
    }
  }

  /// 打开在线词典
  void _openOnlineDictionary(
      BuildContext context, String word, String type) async {
    Navigator.of(context).pop(); // 关闭对话框

    String url;
    String dictName;
    switch (type) {
      case 'youdao':
        url = 'https://dict.youdao.com/search?q=$word';
        dictName = '有道词典';
        break;
      case 'baidu':
        url = 'https://fanyi.baidu.com/#en/zh/$word';
        dictName = '百度翻译';
        break;
      case 'iciba':
        url = 'https://www.iciba.com/word?w=$word';
        dictName = '金山词霸';
        break;
      default:
        url = 'https://dict.youdao.com/search?q=$word';
        dictName = '有道词典';
    }

    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);

        // 显示成功提示
        if (context.mounted) {
          AppSnackBar.showSuccess(
            context,
            '已打开 $dictName 查询 "$word"',
            duration: const Duration(seconds: 2),
          );
        }
      } else {
        throw Exception('无法打开链接');
      }
    } catch (e) {
      // 如果打开失败，提供复制链接选项
      if (context.mounted) {
        // 这个有 action，暂时保持原样或使用自定义 SnackBar
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('无法打开词典，已复制链接到剪贴板'),
            backgroundColor: AppColors.warning,
            duration: const Duration(seconds: 3),
            action: SnackBarAction(
              label: '重试',
              textColor: Colors.white,
              onPressed: () => _openOnlineDictionary(context, word, type),
            ),
          ),
        );

        // 复制链接到剪贴板
        await Clipboard.setData(ClipboardData(text: url));
      }
    }
  }

  void _speakVocabulary(Vocabulary vocab, String id) {
    widget.ttsService.speak('${vocab.word}. ${vocab.meaning}', id: id);
  }

  void _toggleWordHighlight(String word) {
    setState(() {
      final lowerWord = word.toLowerCase();
      if (highlightedWords.contains(lowerWord)) {
        highlightedWords.remove(lowerWord);
      } else {
        highlightedWords.add(lowerWord);
      }
    });
  }

  void _handleAnswerSelect(int questionIndex, String answer) {
    if (!showResults) {
      setState(() {
        selectedAnswers[questionIndex] = answer;
      });
    }
  }

  void _submitQuiz() async {
    final correctCount = widget.lesson.questions.asMap().entries.fold<int>(
      0,
      (count, entry) {
        final index = entry.key;
        final question = entry.value;
        return selectedAnswers[index] == question.answer ? count + 1 : count;
      },
    );

    setState(() {
      score = correctCount;
      showResults = true;
    });

    // 保存分数到进度服务
    await widget.progressService
        .updateLessonScore(widget.lesson.lesson.toString(), correctCount);

    // 显示结果对话框
    if (mounted) {
      _showResultDialog(correctCount);
    }
  }

  void _showResultDialog(int correctCount) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('测试完成！'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              correctCount >= widget.lesson.questions.length * 0.8
                  ? Icons.emoji_events
                  : correctCount >= widget.lesson.questions.length * 0.6
                      ? Icons.thumb_up
                      : Icons.school,
              size: 48,
              color: correctCount >= widget.lesson.questions.length * 0.8
                  ? Colors.amber
                  : correctCount >= widget.lesson.questions.length * 0.6
                      ? AppColors.success
                      : AppColors.primary,
            ),
            const SizedBox(height: 16),
            Text(
              '您的得分：$correctCount/${widget.lesson.questions.length}',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '正确率：${(correctCount / widget.lesson.questions.length * 100).toStringAsFixed(1)}%',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              correctCount >= widget.lesson.questions.length * 0.8
                  ? '🎉 太棒了！您掌握得很好！'
                  : correctCount >= widget.lesson.questions.length * 0.6
                      ? '👍 不错！继续加油！'
                      : '📚 还需要多练习哦！',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14),
            ),
          ],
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

  void _resetQuiz() {
    setState(() {
      selectedAnswers.clear();
      showResults = false;
      score = 0;
    });
  }
}
