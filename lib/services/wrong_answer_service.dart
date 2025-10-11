import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/wrong_answer_record.dart';

/// 错题管理服务
/// 
/// 负责错题记录的增删改查和本地持久化
class WrongAnswerService {
  static final WrongAnswerService _instance = WrongAnswerService._internal();
  factory WrongAnswerService() => _instance;
  WrongAnswerService._internal();

  static const String _storageKey = 'wrong_answer_records';
  static const int _maxRecords = 500; // 最多保存500条错题记录

  /// 添加错题记录
  /// 
  /// 如果该单词已经存在记录，则增加错误次数
  Future<void> addWrongAnswer({
    required String word,
    required String correctAnswer,
    required String userAnswer,
    required int lessonNumber,
    String? lessonTitle,
    String? exampleSentence,
    String? geminiExplanation,
  }) async {
    try {
      final records = await getAllRecords();
      
      // 检查是否已存在该单词的记录
      final existingIndex = records.indexWhere((r) => r.word == word);
      
      if (existingIndex >= 0) {
        // 已存在，增加错误次数
        final existing = records[existingIndex];
        records[existingIndex] = existing.incrementWrongCount().copyWith(
          userAnswer: userAnswer,
          geminiExplanation: geminiExplanation ?? existing.geminiExplanation,
        );
      } else {
        // 新建记录
        final record = WrongAnswerRecord(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          word: word,
          correctAnswer: correctAnswer,
          userAnswer: userAnswer,
          timestamp: DateTime.now(),
          wrongCount: 1,
          exampleSentence: exampleSentence,
          lessonNumber: lessonNumber,
          lessonTitle: lessonTitle,
          geminiExplanation: geminiExplanation,
        );
        records.add(record);
      }

      // 如果记录数超过上限，删除最旧的记录
      if (records.length > _maxRecords) {
        records.sort((a, b) => b.timestamp.compareTo(a.timestamp));
        records.removeRange(_maxRecords, records.length);
      }

      await _saveRecords(records);
      debugPrint('✅ 添加错题记录: $word (总计 ${records.length} 条)');
    } catch (e) {
      debugPrint('❌ 添加错题记录失败: $e');
    }
  }

  /// 获取所有错题记录
  Future<List<WrongAnswerRecord>> getAllRecords() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString(_storageKey);
      
      if (jsonString == null || jsonString.isEmpty) {
        return [];
      }

      final List<dynamic> jsonList = jsonDecode(jsonString);
      return jsonList
          .map((json) => WrongAnswerRecord.fromJson(json as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('❌ 读取错题记录失败: $e');
      return [];
    }
  }

  /// 获取未复习的错题
  Future<List<WrongAnswerRecord>> getUnreviewedRecords() async {
    final records = await getAllRecords();
    return records.where((r) => !r.isReviewed).toList();
  }

  /// 获取指定课程的错题
  Future<List<WrongAnswerRecord>> getRecordsByLesson(int lessonNumber) async {
    final records = await getAllRecords();
    return records.where((r) => r.lessonNumber == lessonNumber).toList();
  }

  /// 获取错误次数最多的N个单词
  Future<List<WrongAnswerRecord>> getMostWrongWords(int count) async {
    final records = await getAllRecords();
    records.sort((a, b) => b.wrongCount.compareTo(a.wrongCount));
    return records.take(count).toList();
  }

  /// 搜索错题（按单词）
  Future<List<WrongAnswerRecord>> searchRecords(String keyword) async {
    final records = await getAllRecords();
    final lowercaseKeyword = keyword.toLowerCase();
    return records.where((r) {
      return r.word.toLowerCase().contains(lowercaseKeyword) ||
             r.correctAnswer.toLowerCase().contains(lowercaseKeyword);
    }).toList();
  }

  /// 标记错题为已复习
  Future<void> markAsReviewed(String recordId) async {
    try {
      final records = await getAllRecords();
      final index = records.indexWhere((r) => r.id == recordId);
      
      if (index >= 0) {
        records[index] = records[index].markAsReviewed();
        await _saveRecords(records);
        debugPrint('✅ 标记为已复习: ${records[index].word}');
      }
    } catch (e) {
      debugPrint('❌ 标记已复习失败: $e');
    }
  }

  /// 批量标记为已复习
  Future<void> markMultipleAsReviewed(List<String> recordIds) async {
    try {
      final records = await getAllRecords();
      bool hasChanges = false;

      for (final id in recordIds) {
        final index = records.indexWhere((r) => r.id == id);
        if (index >= 0 && !records[index].isReviewed) {
          records[index] = records[index].markAsReviewed();
          hasChanges = true;
        }
      }

      if (hasChanges) {
        await _saveRecords(records);
        debugPrint('✅ 批量标记 ${recordIds.length} 条记录为已复习');
      }
    } catch (e) {
      debugPrint('❌ 批量标记失败: $e');
    }
  }

  /// 删除指定错题记录
  Future<void> deleteRecord(String recordId) async {
    try {
      final records = await getAllRecords();
      records.removeWhere((r) => r.id == recordId);
      await _saveRecords(records);
      debugPrint('✅ 删除错题记录: $recordId');
    } catch (e) {
      debugPrint('❌ 删除错题记录失败: $e');
    }
  }

  /// 批量删除错题记录
  Future<void> deleteMultipleRecords(List<String> recordIds) async {
    try {
      final records = await getAllRecords();
      records.removeWhere((r) => recordIds.contains(r.id));
      await _saveRecords(records);
      debugPrint('✅ 批量删除 ${recordIds.length} 条错题记录');
    } catch (e) {
      debugPrint('❌ 批量删除失败: $e');
    }
  }

  /// 清空所有错题记录
  Future<void> clearAllRecords() async {
    try {
      await _saveRecords([]);
      debugPrint('✅ 清空所有错题记录');
    } catch (e) {
      debugPrint('❌ 清空错题记录失败: $e');
    }
  }

  /// 更新错题的 AI 解释
  Future<void> updateGeminiExplanation(
    String recordId,
    String explanation,
  ) async {
    try {
      final records = await getAllRecords();
      final index = records.indexWhere((r) => r.id == recordId);
      
      if (index >= 0) {
        records[index] = records[index].copyWith(
          geminiExplanation: explanation,
        );
        await _saveRecords(records);
        debugPrint('✅ 更新 AI 解释: ${records[index].word}');
      }
    } catch (e) {
      debugPrint('❌ 更新 AI 解释失败: $e');
    }
  }

  /// 获取统计信息
  Future<Map<String, dynamic>> getStatistics() async {
    final records = await getAllRecords();
    
    if (records.isEmpty) {
      return {
        'total': 0,
        'unreviewed': 0,
        'totalWrongCount': 0,
        'averageWrongCount': 0.0,
        'mostWrongWord': null,
        'recentRecords': 0,
      };
    }

    // 统计数据
    final unreviewedCount = records.where((r) => !r.isReviewed).length;
    final totalWrongCount = records.fold<int>(
      0,
      (sum, record) => sum + record.wrongCount,
    );
    final averageWrongCount = totalWrongCount / records.length;
    
    // 找出错误最多的单词
    records.sort((a, b) => b.wrongCount.compareTo(a.wrongCount));
    final mostWrongWord = records.first;
    
    // 最近7天的记录数
    final sevenDaysAgo = DateTime.now().subtract(const Duration(days: 7));
    final recentRecords = records
        .where((r) => r.timestamp.isAfter(sevenDaysAgo))
        .length;

    return {
      'total': records.length,
      'unreviewed': unreviewedCount,
      'totalWrongCount': totalWrongCount,
      'averageWrongCount': averageWrongCount,
      'mostWrongWord': {
        'word': mostWrongWord.word,
        'count': mostWrongWord.wrongCount,
      },
      'recentRecords': recentRecords,
    };
  }

  /// 获取学习趋势数据（最近N天）
  Future<Map<DateTime, int>> getTrendData(int days) async {
    final records = await getAllRecords();
    final trendData = <DateTime, int>{};
    
    final now = DateTime.now();
    for (int i = 0; i < days; i++) {
      final date = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: i));
      trendData[date] = 0;
    }

    for (final record in records) {
      final recordDate = DateTime(
        record.timestamp.year,
        record.timestamp.month,
        record.timestamp.day,
      );
      
      if (trendData.containsKey(recordDate)) {
        trendData[recordDate] = trendData[recordDate]! + 1;
      }
    }

    return trendData;
  }

  /// 导出错题记录为 JSON
  Future<String> exportToJson() async {
    final records = await getAllRecords();
    final jsonList = records.map((r) => r.toJson()).toList();
    return jsonEncode(jsonList);
  }

  /// 从 JSON 导入错题记录
  Future<void> importFromJson(String jsonString) async {
    try {
      final List<dynamic> jsonList = jsonDecode(jsonString);
      final records = jsonList
          .map((json) => WrongAnswerRecord.fromJson(json as Map<String, dynamic>))
          .toList();
      
      await _saveRecords(records);
      debugPrint('✅ 导入 ${records.length} 条错题记录');
    } catch (e) {
      debugPrint('❌ 导入错题记录失败: $e');
      rethrow;
    }
  }

  // ============================================================================
  // 私有方法
  // ============================================================================

  /// 保存错题记录到本地
  Future<void> _saveRecords(List<WrongAnswerRecord> records) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = records.map((r) => r.toJson()).toList();
      final jsonString = jsonEncode(jsonList);
      await prefs.setString(_storageKey, jsonString);
    } catch (e) {
      debugPrint('❌ 保存错题记录失败: $e');
      rethrow;
    }
  }
}

