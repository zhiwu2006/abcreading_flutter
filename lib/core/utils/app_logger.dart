import 'package:logger/logger.dart';
import 'package:flutter/foundation.dart';

/// 应用统一日志工具
/// 
/// 使用方式：
/// ```dart
/// AppLogger.d('调试信息');
/// AppLogger.i('普通信息');
/// AppLogger.w('警告信息');
/// AppLogger.e('错误信息', error, stackTrace);
/// ```
class AppLogger {
  // 私有构造函数，防止实例化
  AppLogger._();

  static final Logger _logger = Logger(
    printer: PrettyPrinter(
      methodCount: 2, // 显示的方法调用栈层数
      errorMethodCount: 8, // 错误时显示的调用栈层数
      lineLength: 120, // 每行的最大长度
      colors: true, // 彩色输出
      printEmojis: true, // 打印表情符号
      printTime: true, // 打印时间戳
    ),
    // 根据环境设置日志级别
    level: kDebugMode ? Level.debug : Level.warning,
  );

  /// 调试日志 - 仅在开发环境输出
  /// 用于详细的开发调试信息
  static void d(String message, [dynamic error, StackTrace? stackTrace]) {
    if (kDebugMode) {
      _logger.d(message, error: error, stackTrace: stackTrace);
    }
  }

  /// 信息日志 - 重要的业务信息
  /// 用于记录重要的业务流程
  static void i(String message, [dynamic error, StackTrace? stackTrace]) {
    _logger.i(message, error: error, stackTrace: stackTrace);
  }

  /// 警告日志 - 潜在问题
  /// 用于记录可能的问题，但不影响正常运行
  static void w(String message, [dynamic error, StackTrace? stackTrace]) {
    _logger.w(message, error: error, stackTrace: stackTrace);
  }

  /// 错误日志 - 需要关注的错误
  /// 用于记录错误，影响功能但不崩溃
  static void e(String message, [dynamic error, StackTrace? stackTrace]) {
    _logger.e(message, error: error, stackTrace: stackTrace);
  }

  /// 致命错误日志 - 导致崩溃的错误
  /// 用于记录严重错误
  static void f(String message, [dynamic error, StackTrace? stackTrace]) {
    _logger.f(message, error: error, stackTrace: stackTrace);
  }

  /// 开发模式专用日志 - 仅开发环境输出，不包含emoji
  /// 用于临时调试
  static void dev(String message) {
    if (kDebugMode) {
      debugPrint('🔧 [DEV] $message');
    }
  }

  /// 性能日志 - 记录性能相关信息
  static void perf(String message, Duration duration) {
    if (kDebugMode) {
      _logger.i('⏱️ [PERF] $message: ${duration.inMilliseconds}ms');
    }
  }

  /// 网络日志 - 记录网络请求
  static void network(String message, {String? url, int? statusCode}) {
    if (kDebugMode) {
      final details = [
        if (url != null) 'URL: $url',
        if (statusCode != null) 'Status: $statusCode',
      ].join(', ');
      _logger.d('🌐 [NET] $message ${details.isNotEmpty ? '($details)' : ''}');
    }
  }

  /// 数据库日志 - 记录数据库操作
  static void db(String message) {
    if (kDebugMode) {
      _logger.d('💾 [DB] $message');
    }
  }

  /// 同步日志 - 记录同步操作
  static void sync(String message) {
    if (kDebugMode) {
      _logger.i('🔄 [SYNC] $message');
    }
  }

  /// UI日志 - 记录UI相关操作
  static void ui(String message) {
    if (kDebugMode) {
      _logger.d('🎨 [UI] $message');
    }
  }
}

