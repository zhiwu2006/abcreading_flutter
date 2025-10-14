import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 熟悉度等级
enum FamiliarityLevel {
  familiar,    // 认识
  uncertain,   // 不确定
  unfamiliar,  // 不认识
}

/// 熟悉度等级扩展
extension FamiliarityLevelExtension on FamiliarityLevel {
  String get displayName {
    switch (this) {
      case FamiliarityLevel.familiar:
        return '认识';
      case FamiliarityLevel.uncertain:
        return '不确定';
      case FamiliarityLevel.unfamiliar:
        return '不认识';
    }
  }

  String get code {
    return toString().split('.').last;
  }

  static FamiliarityLevel fromCode(String code) {
    switch (code) {
      case 'familiar':
        return FamiliarityLevel.familiar;
      case 'uncertain':
        return FamiliarityLevel.uncertain;
      case 'unfamiliar':
        return FamiliarityLevel.unfamiliar;
      default:
        return FamiliarityLevel.unfamiliar;
    }
  }
}

/// 测试进度数据
class TestProgress {
  final String testId;
  final int totalWords;
  final int currentIndex;
  final Map<String, FamiliarityLevel> results;
  final DateTime startTime;
  final DateTime? lastUpdateTime;
  final bool isCompleted;

  const TestProgress({
    required this.testId,
    required this.totalWords,
    required this.currentIndex,
    required this.results,
    required this.startTime,
    this.lastUpdateTime,
    this.isCompleted = false,
  });

  /// 获取各等级的统计
  Map<FamiliarityLevel, int> get statistics {
    final stats = {
      FamiliarityLevel.familiar: 0,
      FamiliarityLevel.uncertain: 0,
      FamiliarityLevel.unfamiliar: 0,
    };
    
    for (final level in results.values) {
      stats[level] = (stats[level] ?? 0) + 1;
    }
    
    return stats;
  }

  /// 进度百分比
  double get progress {
    if (totalWords == 0) return 0.0;
    return currentIndex / totalWords;
  }

  /// 转换为JSON
  Map<String, dynamic> toJson() {
    return {
      'testId': testId,
      'totalWords': totalWords,
      'currentIndex': currentIndex,
      'results': results.map((k, v) => MapEntry(k, v.code)),
      'startTime': startTime.toIso8601String(),
      'lastUpdateTime': lastUpdateTime?.toIso8601String(),
      'isCompleted': isCompleted,
    };
  }

  /// 从JSON创建
  factory TestProgress.fromJson(Map<String, dynamic> json) {
    return TestProgress(
      testId: json['testId'] as String,
      totalWords: json['totalWords'] as int,
      currentIndex: json['currentIndex'] as int,
      results: (json['results'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(
          k,
          FamiliarityLevelExtension.fromCode(v as String),
        ),
      ),
      startTime: DateTime.parse(json['startTime'] as String),
      lastUpdateTime: json['lastUpdateTime'] != null
          ? DateTime.parse(json['lastUpdateTime'] as String)
          : null,
      isCompleted: json['isCompleted'] as bool? ?? false,
    );
  }

  /// 复制并更新
  TestProgress copyWith({
    String? testId,
    int? totalWords,
    int? currentIndex,
    Map<String, FamiliarityLevel>? results,
    DateTime? startTime,
    DateTime? lastUpdateTime,
    bool? isCompleted,
  }) {
    return TestProgress(
      testId: testId ?? this.testId,
      totalWords: totalWords ?? this.totalWords,
      currentIndex: currentIndex ?? this.currentIndex,
      results: results ?? this.results,
      startTime: startTime ?? this.startTime,
      lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }
}

/// 熟悉度测试服务
/// 
/// 负责管理词汇熟悉度测试的状态和进度
class FamiliarityTestService {
  static final FamiliarityTestService _instance =
      FamiliarityTestService._internal();
  factory FamiliarityTestService() => _instance;
  FamiliarityTestService._internal();

  // SharedPreferences 键
  static const String _keyTestProgress = 'familiarity_test_progress';
  static const String _keyTestWords = 'familiarity_test_words';

  // 内存缓存
  TestProgress? _cachedProgress;
  List<String>? _cachedWords;

  /// 开始新测试
  Future<TestProgress> startNewTest(List<String> words) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // 创建新测试
      final testId = 'test_${DateTime.now().millisecondsSinceEpoch}';
      final progress = TestProgress(
        testId: testId,
        totalWords: words.length,
        currentIndex: 0,
        results: {},
        startTime: DateTime.now(),
        lastUpdateTime: DateTime.now(),
      );

      // 保存测试数据
      await prefs.setString(_keyTestProgress, jsonEncode(progress.toJson()));
      await prefs.setStringList(_keyTestWords, words);

      // 更新缓存
      _cachedProgress = progress;
      _cachedWords = words;

      debugPrint('✅ 开始新测试: $testId, 总单词数: ${words.length}');
      return progress;
    } catch (e) {
      debugPrint('❌ 开始测试失败: $e');
      rethrow;
    }
  }

  /// 获取当前测试进度
  Future<TestProgress?> getCurrentTest() async {
    if (_cachedProgress != null) {
      return _cachedProgress;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final progressJson = prefs.getString(_keyTestProgress);

      if (progressJson == null) {
        return null;
      }

      final progress = TestProgress.fromJson(
        jsonDecode(progressJson) as Map<String, dynamic>,
      );

      _cachedProgress = progress;
      return progress;
    } catch (e) {
      debugPrint('❌ 获取测试进度失败: $e');
      return null;
    }
  }

  /// 获取测试单词列表
  Future<List<String>> getTestWords() async {
    if (_cachedWords != null) {
      return _cachedWords!;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final words = prefs.getStringList(_keyTestWords);

      if (words == null) {
        return [];
      }

      _cachedWords = words;
      return words;
    } catch (e) {
      debugPrint('❌ 获取测试单词失败: $e');
      return [];
    }
  }

  /// 获取剩余未测试的单词
  Future<List<String>> getRemainingWords() async {
    final progress = await getCurrentTest();
    final words = await getTestWords();

    if (progress == null || words.isEmpty) {
      return [];
    }

    // 过滤出未测试的单词
    return words.where((word) => !progress.results.containsKey(word)).toList();
  }

  /// 记录单词熟悉度
  Future<void> recordFamiliarity(
    String word,
    FamiliarityLevel level,
  ) async {
    try {
      final progress = await getCurrentTest();
      if (progress == null) {
        debugPrint('⚠️ 没有进行中的测试');
        return;
      }

      // 更新结果
      final newResults = Map<String, FamiliarityLevel>.from(progress.results);
      newResults[word] = level;

      // 更新进度
      final newProgress = progress.copyWith(
        results: newResults,
        currentIndex: newResults.length,
        lastUpdateTime: DateTime.now(),
      );

      // 保存
      await _saveProgress(newProgress);

      debugPrint(
        '✅ 记录单词熟悉度: $word → ${level.displayName} '
        '(${newProgress.currentIndex}/${newProgress.totalWords})',
      );
    } catch (e) {
      debugPrint('❌ 记录熟悉度失败: $e');
      rethrow;
    }
  }

  /// 撤销上一个记录
  Future<String?> undoLast() async {
    try {
      final progress = await getCurrentTest();
      if (progress == null || progress.results.isEmpty) {
        return null;
      }

      // 获取最后一个单词
      final lastWord = progress.results.keys.last;

      // 移除最后一个结果
      final newResults = Map<String, FamiliarityLevel>.from(progress.results);
      newResults.remove(lastWord);

      // 更新进度
      final newProgress = progress.copyWith(
        results: newResults,
        currentIndex: newResults.length,
        lastUpdateTime: DateTime.now(),
      );

      await _saveProgress(newProgress);

      debugPrint('↩️ 撤销记录: $lastWord');
      return lastWord;
    } catch (e) {
      debugPrint('❌ 撤销失败: $e');
      return null;
    }
  }

  /// 完成测试
  Future<Map<FamiliarityLevel, List<String>>> completeTest() async {
    try {
      final progress = await getCurrentTest();
      if (progress == null) {
        return {};
      }

      // 标记为已完成
      final completedProgress = progress.copyWith(
        isCompleted: true,
        lastUpdateTime: DateTime.now(),
      );

      await _saveProgress(completedProgress);

      // 按熟悉度分类
      final categorized = <FamiliarityLevel, List<String>>{
        FamiliarityLevel.familiar: [],
        FamiliarityLevel.uncertain: [],
        FamiliarityLevel.unfamiliar: [],
      };

      for (final entry in progress.results.entries) {
        categorized[entry.value]!.add(entry.key);
      }

      debugPrint('🎉 测试完成！');
      debugPrint('   - 认识: ${categorized[FamiliarityLevel.familiar]!.length}');
      debugPrint(
        '   - 不确定: ${categorized[FamiliarityLevel.uncertain]!.length}',
      );
      debugPrint(
        '   - 不认识: ${categorized[FamiliarityLevel.unfamiliar]!.length}',
      );

      return categorized;
    } catch (e) {
      debugPrint('❌ 完成测试失败: $e');
      rethrow;
    }
  }

  /// 获取测试结果
  Future<Map<String, FamiliarityLevel>> getTestResults() async {
    final progress = await getCurrentTest();
    return progress?.results ?? {};
  }

  /// 清除测试数据
  Future<void> clearTest() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyTestProgress);
      await prefs.remove(_keyTestWords);

      _cachedProgress = null;
      _cachedWords = null;

      debugPrint('🗑️ 测试数据已清除');
    } catch (e) {
      debugPrint('❌ 清除测试数据失败: $e');
    }
  }

  /// 保存进度（私有方法）
  Future<void> _saveProgress(TestProgress progress) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyTestProgress, jsonEncode(progress.toJson()));

      _cachedProgress = progress;

      // 每10个单词打印一次日志
      if (progress.currentIndex % 10 == 0) {
        debugPrint(
          '💾 保存测试进度: ${progress.currentIndex}/${progress.totalWords}',
        );
      }
    } catch (e) {
      debugPrint('❌ 保存进度失败: $e');
      rethrow;
    }
  }

  /// 获取测试摘要
  Future<String> getTestSummary() async {
    final progress = await getCurrentTest();
    if (progress == null) {
      return '无测试数据';
    }

    final stats = progress.statistics;
    return '进度: ${progress.currentIndex}/${progress.totalWords} | '
        '认识: ${stats[FamiliarityLevel.familiar]} | '
        '不确定: ${stats[FamiliarityLevel.uncertain]} | '
        '不认识: ${stats[FamiliarityLevel.unfamiliar]}';
  }
}



