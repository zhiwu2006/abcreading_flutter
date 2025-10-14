import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';

/// 同步状态管理服务
/// 
/// 负责记录智能词库与记忆系统的同步状态
class SyncStateService {
  static final SyncStateService _instance = SyncStateService._internal();
  factory SyncStateService() => _instance;
  SyncStateService._internal();

  static const String _keyLastSyncTime = 'vocab_sync_last_time';
  static const String _keySyncedCount = 'vocab_sync_count';
  static const String _keyVocabVersion = 'vocab_sync_version';
  static const String _keyNeedsResync = 'vocab_needs_resync';

  /// 获取上次同步时间
  Future<DateTime?> getLastSyncTime() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final timestamp = prefs.getInt(_keyLastSyncTime);
      if (timestamp == null) return null;
      return DateTime.fromMillisecondsSinceEpoch(timestamp);
    } catch (e) {
      debugPrint('❌ 获取同步时间失败: $e');
      return null;
    }
  }

  /// 设置同步时间
  Future<void> setLastSyncTime(DateTime time) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_keyLastSyncTime, time.millisecondsSinceEpoch);
      debugPrint('✅ 记录同步时间: $time');
    } catch (e) {
      debugPrint('❌ 保存同步时间失败: $e');
    }
  }

  /// 获取已同步的单词数量
  Future<int> getSyncedCount() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_keySyncedCount) ?? 0;
    } catch (e) {
      debugPrint('❌ 获取同步数量失败: $e');
      return 0;
    }
  }

  /// 设置已同步的单词数量
  Future<void> setSyncedCount(int count) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_keySyncedCount, count);
      debugPrint('✅ 记录同步数量: $count');
    } catch (e) {
      debugPrint('❌ 保存同步数量失败: $e');
    }
  }

  /// 获取词库版本
  Future<String?> getVocabVersion() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keyVocabVersion);
    } catch (e) {
      debugPrint('❌ 获取词库版本失败: $e');
      return null;
    }
  }

  /// 设置词库版本
  Future<void> setVocabVersion(String version) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyVocabVersion, version);
      debugPrint('✅ 记录词库版本: $version');
    } catch (e) {
      debugPrint('❌ 保存词库版本失败: $e');
    }
  }

  /// 检查是否需要重新同步
  Future<bool> needsResync() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyNeedsResync) ?? true;
    } catch (e) {
      debugPrint('❌ 检查同步状态失败: $e');
      return true;
    }
  }

  /// 设置是否需要重新同步
  Future<void> setNeedsResync(bool needs) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyNeedsResync, needs);
      debugPrint('✅ 设置同步需求: $needs');
    } catch (e) {
      debugPrint('❌ 保存同步需求失败: $e');
    }
  }

  /// 记录成功同步
  Future<void> recordSuccessfulSync({
    required int count,
    required String version,
  }) async {
    await setLastSyncTime(DateTime.now());
    await setSyncedCount(count);
    await setVocabVersion(version);
    await setNeedsResync(false);
    debugPrint('✅ 同步记录已更新: $count 个单词, 版本 $version');
  }

  /// 清除同步状态
  Future<void> clearSyncState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyLastSyncTime);
      await prefs.remove(_keySyncedCount);
      await prefs.remove(_keyVocabVersion);
      await prefs.remove(_keyNeedsResync);
      debugPrint('✅ 同步状态已清除');
    } catch (e) {
      debugPrint('❌ 清除同步状态失败: $e');
    }
  }

  /// 获取同步状态摘要
  Future<Map<String, dynamic>> getSyncSummary() async {
    final lastSync = await getLastSyncTime();
    final count = await getSyncedCount();
    final version = await getVocabVersion();
    final needs = await needsResync();

    return {
      'lastSyncTime': lastSync,
      'syncedCount': count,
      'vocabVersion': version,
      'needsResync': needs,
      'hasSynced': lastSync != null,
    };
  }
}



