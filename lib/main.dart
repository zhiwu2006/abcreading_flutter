import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'providers/app_provider.dart';
import 'providers/reading_preferences_provider.dart';
import 'providers/lesson_navigation_provider.dart';
import 'services/tts_service.dart';
import 'services/enhanced_dictionary_service.dart';
import 'presentation/modules/lesson_editor/lesson_editor_module.dart';
import 'core/config/supabase_config.dart';
import 'presentation/pages/home_page.dart';
import 'presentation/themes/app_theme.dart';

// ============================================================================
// 🚀 应用程序入口和初始化
// ============================================================================

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // 设置全屏模式（隐藏状态栏和导航栏）
  await SystemChrome.setEnabledSystemUIMode(
    SystemUiMode.immersiveSticky,
    overlays: [],
  );
  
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
    debugPrint('Supabase 初始化失败: $e');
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
        ChangeNotifierProvider(
          create: (_) => ReadingPreferencesProvider()..loadPreferences(),
        ),
        ChangeNotifierProvider(
          create: (_) => LessonNavigationProvider()..initialize(),
        ),
      ],
      child: MaterialApp(
        title: '英语阅读理解学习平台',
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.light,
        home: const HomePage(),
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}
