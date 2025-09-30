import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'enhanced_sync_service.dart';
import 'lesson_manager_service.dart';
import '../database/supabase_service.dart';

/// 自动同步服务 - 负责自动将 Supabase 数据加载到课程列表
class AutoSyncService {
  static final AutoSyncService _instance = AutoSyncService._internal();
  factory AutoSyncService() => _instance;
  AutoSyncService._internal() {
    _initialize();
  }

  static AutoSyncService get instance => _instance;

  final EnhancedSyncService _enhancedSync = EnhancedSyncService.instance;
  final LessonManagerService _lessonManager = LessonManagerService.instance;
  final SupabaseService _supabaseService = SupabaseService.instance;

  Timer? _autoSyncTimer;
  Timer? _connectionCheckTimer;
  bool _isAutoSyncEnabled = true;
  int _syncIntervalMinutes = 5; // 默认5分钟同步一次
  bool _isInitialized = false;

  /// 同步状态流控制器
  final _syncStatusController = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get syncStatusStream => _syncStatusController.stream;

  /// 初始化自动同步服务
  Future<void> _initialize() async {
    if (_isInitialized) return;

    try {
      print('🚀 初始化同步服务...');

      // 加载配置
      await _loadConfiguration();

      // 如果 Supabase 已连接，立即执行一次同步（仅启动时）
      if (_supabaseService.isInitialized) {
        await _performInitialSync();
      }

      _isInitialized = true;
      print('✅ 同步服务初始化完成（仅启动时同步）');

    } catch (e) {
      print('❌ 同步服务初始化失败: $e');
    }
  }

  /// 加载配置
  Future<void> _loadConfiguration() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isAutoSyncEnabled = prefs.getBool('auto_sync_enabled') ?? true;
      _syncIntervalMinutes = prefs.getInt('auto_sync_interval') ?? 5;
      
      print('📋 自动同步配置: 启用=$_isAutoSyncEnabled, 间隔=${_syncIntervalMinutes}分钟');
    } catch (e) {
      print('⚠️ 加载自动同步配置失败: $e');
    }
  }

  /// 保存配置
  Future<void> _saveConfiguration() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('auto_sync_enabled', _isAutoSyncEnabled);
      await prefs.setInt('auto_sync_interval', _syncIntervalMinutes);
    } catch (e) {
      print('⚠️ 保存自动同步配置失败: $e');
    }
  }

  /// 设置连接检查定时器（已禁用自动同步）
  void _setupConnectionCheck() {
    // 不再设置连接检查定时器，因为已禁用自动同步
    print('ℹ️ 连接检查定时器已禁用（仅启动时同步）');
  }

  /// 检查连接并同步（已禁用）
  Future<void> _checkConnectionAndSync() async {
    // 已禁用自动同步，此方法不再执行任何操作
    return;
  }

  /// 执行初始同步
  Future<void> _performInitialSync() async {
    try {
      print('🔄 执行初始数据同步...');

      // 首先检查是否需要上传默认数据
      final uploadResult = await _enhancedSync.uploadDefaultDataIfEmpty();
      if (uploadResult['uploaded'] == true) {
        print('📤 已上传默认数据到远程');
      }

      // 强制同步远程数据到本地缓存，确保本地缓存与远程数据库一致
      print('🔄 强制同步远程数据到本地缓存...');
      final forceSyncResult = await _enhancedSync.forceRemoteToLocalSync();
      
      if (forceSyncResult['success']) {
        print('✅ 远程数据已同步到本地缓存');
        
        // 通知同步状态
        _syncStatusController.add({
          'type': 'initial_sync_completed',
          'success': true,
          'message': '初始同步完成，本地缓存已更新',
          'timestamp': DateTime.now().toIso8601String(),
        });

        // 确保课程管理器使用混合模式
        _lessonManager.setSource(LessonSource.mixed);
        
      } else {
        print('⚠️ 强制同步失败: ${forceSyncResult['message']}');
        
        // 如果强制同步失败，尝试智能同步作为备选
        print('🔄 尝试智能同步作为备选方案...');
        final syncResult = await _enhancedSync.smartSync();
        
        if (syncResult['success']) {
          print('✅ 智能同步完成');
          _lessonManager.setSource(LessonSource.mixed);
        } else {
          print('❌ 所有同步方式都失败了');
        }
        
        _syncStatusController.add({
          'type': 'initial_sync_failed',
          'success': false,
          'message': '同步失败: ${forceSyncResult['message']}',
          'timestamp': DateTime.now().toIso8601String(),
        });
      }

    } catch (e) {
      print('❌ 初始同步异常: $e');
      
      _syncStatusController.add({
        'type': 'initial_sync_error',
        'success': false,
        'message': '初始同步异常: $e',
        'timestamp': DateTime.now().toIso8601String(),
      });
    }
  }

  /// 启动自动同步（已禁用）
  void _startAutoSync() {
    // 已禁用自动同步，此方法不再执行任何操作
    print('ℹ️ 自动同步已禁用（仅启动时同步）');
  }

  /// 停止自动同步（已禁用）
  void _stopAutoSync() {
    // 已禁用自动同步，此方法不再执行任何操作
    print('ℹ️ 自动同步已禁用（仅启动时同步）');
  }

  /// 执行自动同步（已禁用）
  Future<void> _performAutoSync() async {
    // 已禁用自动同步，此方法不再执行任何操作
    print('ℹ️ 自动同步已禁用（仅启动时同步）');
    return;
  }

  /// 手动触发同步
  Future<Map<String, dynamic>> manualSync() async {
    final result = <String, dynamic>{
      'success': false,
      'message': '',
    };

    try {
      print('🔄 手动触发同步...');

      if (!_supabaseService.isInitialized) {
        result['message'] = 'Supabase 未连接，无法同步';
        return result;
      }

      // 执行强制同步
      final syncResult = await _enhancedSync.forceRemoteToLocalSync();
      
      result['success'] = syncResult['success'];
      result['message'] = syncResult['message'];
      result['details'] = syncResult['details'];

      if (syncResult['success']) {
        _syncStatusController.add({
          'type': 'manual_sync_completed',
          'success': true,
          'message': '手动同步完成',
          'timestamp': DateTime.now().toIso8601String(),
        });
      }

    } catch (e) {
      result['message'] = '手动同步失败: $e';
      print('❌ 手动同步失败: $e');
    }

    return result;
  }

  /// 启用/禁用自动同步
  Future<void> setAutoSyncEnabled(bool enabled) async {
    _isAutoSyncEnabled = enabled;
    await _saveConfiguration();

    if (enabled && _supabaseService.isInitialized) {
      _startAutoSync();
      print('✅ 自动同步已启用');
    } else {
      _stopAutoSync();
      print('❌ 自动同步已禁用');
    }

    _syncStatusController.add({
      'type': 'auto_sync_setting_changed',
      'enabled': enabled,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  /// 设置同步间隔
  Future<void> setSyncInterval(int minutes) async {
    if (minutes < 1) {
      throw ArgumentError('同步间隔不能小于1分钟');
    }

    _syncIntervalMinutes = minutes;
    await _saveConfiguration();

    // 重启自动同步以应用新间隔
    if (_isAutoSyncEnabled && _supabaseService.isInitialized) {
      _startAutoSync();
    }

    print('⏰ 同步间隔已设置为 $minutes 分钟');

    _syncStatusController.add({
      'type': 'sync_interval_changed',
      'interval': minutes,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  /// 获取同步状态
  Map<String, dynamic> getStatus() {
    return {
      'is_initialized': _isInitialized,
      'is_auto_sync_enabled': false, // 已禁用自动同步
      'sync_mode': 'startup_only', // 仅启动时同步
      'is_auto_sync_running': false, // 不再运行自动同步
      'is_connection_check_running': false, // 不再检查连接
      'supabase_connected': _supabaseService.isInitialized,
      'lesson_manager_source': _lessonManager.currentSource.toString(),
    };
  }

  /// 强制重新初始化
  Future<void> forceReinitialize() async {
    print('🔄 强制重新初始化自动同步服务...');
    
    // 停止所有定时器
    _autoSyncTimer?.cancel();
    _connectionCheckTimer?.cancel();
    
    // 重置状态
    _isInitialized = false;
    
    // 重新初始化
    await _initialize();
  }

  /// 获取同步历史
  List<Map<String, dynamic>> getSyncHistory() {
    return _enhancedSync.getSyncHistory()
        .map((item) => {
              'timestamp': item.timestamp.toIso8601String(),
              'success': item.success,
              'message': item.message,
              'changed_items': item.changedItems,
              'type': item.type,
            })
        .toList();
  }

  /// 清除同步历史
  Future<void> clearSyncHistory() async {
    await _enhancedSync.clearSyncHistory();
    
    _syncStatusController.add({
      'type': 'sync_history_cleared',
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  /// 销毁服务
  void dispose() {
    _autoSyncTimer?.cancel();
    _connectionCheckTimer?.cancel();
    _syncStatusController.close();
    print('🗑️ 自动同步服务已销毁');
  }
}