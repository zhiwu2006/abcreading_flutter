import 'package:flutter/material.dart';
import '../themes/app_colors.dart';

/// 应用颜色常量
/// 
/// 提供统一的颜色定义，避免硬编码
class AppColors {
  // 主色调
  static const Color primary = Color(0xFF2563EB); // 蓝色
  static const Color primaryLight = Color(0xFF60A5FA);
  static const Color primaryDark = Color(0xFF1D4ED8);
  
  static const Color secondary = Color(0xFF10B981); // 绿色
  static const Color secondaryLight = Color(0xFF34D399);
  static const Color secondaryDark = Color(0xFF059669);
  
  static const Color accent = Color(0xFFF59E0B); // 橙色
  static const Color accentLight = Color(0xFFFBBF24);
  static const Color accentDark = Color(0xFFD97706);
  
  // 背景色
  static const Color background = Color(0xFFF8FAFC);
  static const Color backgroundLight = Color(0xFFFFFFFF);
  static const Color backgroundDark = Color(0xFFE0E7FF);
  
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceLight = Color(0xFFFAFAFA);
  static const Color surfaceDark = Color(0xFFF5F5F5);
  
  static const Color card = Color(0xFFFFFFFF);
  
  // 文字色
  static const Color textPrimary = Color(0xFF1F2937);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textTertiary = Color(0xFF9CA3AF);
  static const Color textDisabled = Color(0xFFD1D5DB);
  static const Color textHint = Color(0xFFE5E7EB);
  
  static const Color textOnPrimary = Color(0xFFFFFFFF);
  static const Color textOnSecondary = Color(0xFFFFFFFF);
  static const Color textOnAccent = Color(0xFF111827);
  
  // 状态色
  static const Color success = Color(0xFF10B981);
  static const Color successLight = Color(0xFF34D399);
  static const Color successDark = Color(0xFF059669);
  static const Color successBackground = Color(0xFFF0FDF4);
  
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningLight = Color(0xFFFBBF24);
  static const Color warningDark = Color(0xFFD97706);
  static const Color warningBackground = Color(0xFFFEF3C7);
  
  static const Color error = Color(0xFFEF4444);
  static const Color errorLight = Color(0xFFF87171);
  static const Color errorDark = Color(0xFFDC2626);
  static const Color errorBackground = Color(0xFFFEE2E2);
  
  static const Color info = Color(0xFF3B82F6);
  static const Color infoLight = Color(0xFF60A5FA);
  static const Color infoDark = Color(0xFF2563EB);
  static const Color infoBackground = Color(0xFFEBF8FF);
  
  // 边框色
  static const Color border = Color(0xFFE5E7EB);
  static const Color borderLight = Color(0xFFF3F4F6);
  static const Color borderDark = Color(0xFFD1D5DB);
  
  static const Color divider = Color(0xFFE5E7EB);
  
  // 特殊功能色
  static const Color vocabulary = Color(0xFFEBF8FF); // 词汇高亮背景
  static const Color vocabularyBorder = Color(0xFF3B82F6);
  
  static const Color lesson = Color(0xFFF0FDF4); // 课程背景
  static const Color lessonBorder = Color(0xFF10B981);
  
  static const Color test = Color(0xFFFAF5FF); // 测试背景
  static const Color testBorder = Color(0xFFA855F7);
  
  static const Color reading = Color(0xFFFDF2F8); // 阅读背景
  static const Color readingBorder = Color(0xFFEC4899);
  
  // 渐变色
  static const List<Color> gradientPrimary = [
    Color(0xFF3B82F6),
    Color(0xFF1D4ED8),
  ];
  
  static const List<Color> gradientSecondary = [
    Color(0xFFF8FAFC),
    Color(0xFFE0E7FF),
  ];
  
  static const List<Color> gradientSuccess = [
    Color(0xFFF0FDF4),
    Color(0xFFEBF8FF),
  ];
  
  static const List<Color> gradientWarning = [
    Color(0xFFFFFBEB),
    Color(0xFFFFF7ED),
  ];
  
  static const List<Color> gradientError = [
    Color(0xFFFEE2E2),
    Color(0xFFFECDD3),
  ];
  
  static const List<Color> gradientLesson = [
    Color(0xFFFAF5FF),
    Color(0xFFFDF2F8),
  ];
  
  static const List<Color> gradientPurple = [
    primary,
    Color(0xFF764ba2),
  ]; // 紫色渐变
  
  static const List<Color> gradientGreen = [
    success,
    Color(0xFF38A169),
  ]; // 深绿渐变
  
  // 难度颜色
  static const Color difficultyEasy = Color(0xFF10B981);
  static const Color difficultyMedium = Color(0xFFF59E0B);
  static const Color difficultyHard = Color(0xFFEF4444);
  
  // 深色模式颜色
  static const Color darkBackground = Color(0xFF111827);
  static const Color darkSurface = Color(0xFF1F2937);
  static const Color darkCard = Color(0xFF374151);
  static const Color darkTextPrimary = Color(0xFFF9FAFB);
  static const Color darkTextSecondary = Color(0xFFD1D5DB);
  static const Color darkBorder = Color(0xFF4B5563);
  
  // 透明度变体（用于覆盖层等）
  static Color primaryWithOpacity(double opacity) =>
      primary.withValues(alpha: opacity);
  
  static Color secondaryWithOpacity(double opacity) =>
      secondary.withValues(alpha: opacity);
  
  static Color textPrimaryWithOpacity(double opacity) =>
      textPrimary.withValues(alpha: opacity);
  
  static Color blackWithOpacity(double opacity) =>
      Colors.black.withValues(alpha: opacity);
  
  static Color whiteWithOpacity(double opacity) =>
      Colors.white.withValues(alpha: opacity);
}

