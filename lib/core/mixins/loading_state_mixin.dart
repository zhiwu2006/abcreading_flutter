import 'package:flutter/material.dart';

/// 数据加载状态管理 Mixin
/// 
/// 提供统一的加载状态管理逻辑，避免重复代码
mixin LoadingStateMixin<T extends StatefulWidget> on State<T> {
  bool _isLoading = false;
  String _errorMessage = '';
  
  /// 获取加载状态
  bool get isLoading => _isLoading;
  
  /// 获取错误信息
  String get errorMessage => _errorMessage;
  
  /// 设置加载状态
  void setLoading(bool loading) {
    if (mounted) {
      setState(() {
        _isLoading = loading;
        if (loading) {
          _errorMessage = ''; // 开始加载时清空错误信息
        }
      });
    }
  }
  
  /// 设置错误信息
  void setError(String error) {
    if (mounted) {
      setState(() {
        _errorMessage = error;
        _isLoading = false;
      });
    }
  }
  
  /// 清空错误信息
  void clearError() {
    if (mounted) {
      setState(() {
        _errorMessage = '';
      });
    }
  }
  
  /// 执行异步加载操作（带自动状态管理）
  Future<R?> executeWithLoading<R>(
    Future<R> Function() operation, {
    String? errorPrefix,
    void Function(String)? onError,
  }) async {
    setLoading(true);
    
    try {
      final result = await operation();
      setLoading(false);
      return result;
    } catch (e) {
      final errorMsg = errorPrefix != null ? '$errorPrefix: $e' : '$e';
      setError(errorMsg);
      onError?.call(errorMsg);
      return null;
    }
  }
  
  /// 构建加载指示器
  Widget buildLoadingIndicator({
    String message = '正在加载...',
    Color? color,
  }) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(
            valueColor: color != null 
                ? AlwaysStoppedAnimation<Color>(color)
                : null,
          ),
          const SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(
              fontSize: 14,
              color: color ?? Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }
  
  /// 构建错误指示器
  Widget buildErrorIndicator({
    String? title = '加载失败',
    VoidCallback? onRetry,
    String retryButtonText = '重试',
    IconData icon = Icons.error_outline,
    Color? color,
  }) {
    final errorColor = color ?? Colors.red[600];
    
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 64,
            color: errorColor?.withOpacity(0.5),
          ),
          const SizedBox(height: 16),
          if (title != null) ...[
            Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: errorColor,
              ),
            ),
            const SizedBox(height: 8),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              _errorMessage,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: errorColor,
                fontSize: 14,
              ),
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: errorColor,
              ),
              child: Text(retryButtonText),
            ),
          ],
        ],
      ),
    );
  }
  
  /// 构建空数据指示器
  Widget buildEmptyIndicator({
    String message = '暂无数据',
    IconData icon = Icons.inbox_outlined,
    Color? color,
  }) {
    final emptyColor = color ?? Colors.grey[400];
    
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 64,
            color: emptyColor,
          ),
          const SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(
              fontSize: 16,
              color: emptyColor,
            ),
          ),
        ],
      ),
    );
  }
  
  /// 构建内容包装器（自动处理加载、错误、空数据状态）
  Widget buildContentWrapper({
    required Widget content,
    required bool hasData,
    String loadingMessage = '正在加载...',
    String emptyMessage = '暂无数据',
    String errorTitle = '加载失败',
    VoidCallback? onRetry,
  }) {
    if (_isLoading) {
      return buildLoadingIndicator(message: loadingMessage);
    }
    
    if (_errorMessage.isNotEmpty) {
      return buildErrorIndicator(
        title: errorTitle,
        onRetry: onRetry,
      );
    }
    
    if (!hasData) {
      return buildEmptyIndicator(message: emptyMessage);
    }
    
    return content;
  }
}

