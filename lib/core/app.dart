import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../providers/reading_preferences_provider.dart';
import '../providers/lesson_navigation_provider.dart';
import '../presentation/pages/home_page.dart';
import '../presentation/themes/app_theme.dart';

/// 应用程序根组件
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

