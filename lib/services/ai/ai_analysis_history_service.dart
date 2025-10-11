import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';

/// AI 分析历史记录项
class AIAnalysisRecord {
  final String id;              // 唯一标识
  final String lessonInfo;      // 课程信息
  final String analysis;        // 分析内容
  final DateTime timestamp;     // 分析时间
  final String filename;        // 文件名
  
  AIAnalysisRecord({
    required this.id,
    required this.lessonInfo,
    required this.analysis,
    required this.timestamp,
    required this.filename,
  });
  
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'lessonInfo': lessonInfo,
      'analysis': analysis,
      'timestamp': timestamp.toIso8601String(),
      'filename': filename,
    };
  }
  
  factory AIAnalysisRecord.fromJson(Map<String, dynamic> json) {
    return AIAnalysisRecord(
      id: json['id'] as String,
      lessonInfo: json['lessonInfo'] as String,
      analysis: json['analysis'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      filename: json['filename'] as String,
    );
  }
  
  /// 获取格式化的时间字符串
  String get formattedTime {
    return DateFormat('yyyy-MM-dd HH:mm').format(timestamp);
  }
  
  /// 获取分析内容的预览（前100个字符）
  String get preview {
    if (analysis.length <= 100) {
      return analysis;
    }
    return '${analysis.substring(0, 100)}...';
  }
  
  /// 获取字数统计
  int get wordCount {
    return analysis.length;
  }
}

/// AI 分析历史记录管理服务
class AIAnalysisHistoryService {
  static final AIAnalysisHistoryService _instance = AIAnalysisHistoryService._internal();
  factory AIAnalysisHistoryService() => _instance;
  AIAnalysisHistoryService._internal();
  
  /// 获取历史记录目录
  Future<Directory> getHistoryDirectory() async {
    final directory = await getApplicationDocumentsDirectory();
    final historyDir = Directory('${directory.path}/ai_analysis_history');
    
    if (!await historyDir.exists()) {
      await historyDir.create(recursive: true);
    }
    
    return historyDir;
  }
  
  /// 生成文件名
  String generateFilename(String lessonInfo) {
    final date = DateTime.now();
    final dateStr = DateFormat('yyyyMMdd_HHmmss').format(date);
    
    // 从 lessonInfo 提取课程编号
    // 例如: "Lesson 1: Title" -> "lesson_01"
    // 例如: "Lesson 1-3 (共3课)" -> "lessons_01_03"
    String prefix = 'analysis';
    
    // 尝试提取课程编号
    final regExp = RegExp(r'Lesson\s+(\d+)(?:-(\d+))?');
    final match = regExp.firstMatch(lessonInfo);
    
    if (match != null) {
      final start = match.group(1);
      final end = match.group(2);
      
      if (end != null) {
        prefix = 'lessons_${start}_$end';
      } else {
        prefix = 'lesson_$start';
      }
    }
    
    return '${prefix}_$dateStr.json';
  }
  
  /// 保存分析记录
  Future<AIAnalysisRecord> saveAnalysis({
    required String lessonInfo,
    required String analysis,
  }) async {
    try {
      final historyDir = await getHistoryDirectory();
      final filename = generateFilename(lessonInfo);
      final id = DateTime.now().millisecondsSinceEpoch.toString();
      
      final record = AIAnalysisRecord(
        id: id,
        lessonInfo: lessonInfo,
        analysis: analysis,
        timestamp: DateTime.now(),
        filename: filename,
      );
      
      final file = File('${historyDir.path}/$filename');
      await file.writeAsString(jsonEncode(record.toJson()));
      
      print('✅ AI 分析记录已保存: $filename');
      return record;
    } catch (e) {
      print('❌ 保存 AI 分析记录失败: $e');
      rethrow;
    }
  }
  
  /// 获取所有历史记录
  Future<List<AIAnalysisRecord>> getAllRecords() async {
    try {
      final historyDir = await getHistoryDirectory();
      final files = historyDir.listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.json'))
          .toList();
      
      final records = <AIAnalysisRecord>[];
      
      for (final file in files) {
        try {
          final content = await file.readAsString();
          final json = jsonDecode(content) as Map<String, dynamic>;
          records.add(AIAnalysisRecord.fromJson(json));
        } catch (e) {
          print('⚠️ 读取历史记录失败: ${file.path}, 错误: $e');
        }
      }
      
      // 按时间倒序排序（最新的在前）
      records.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      
      return records;
    } catch (e) {
      print('❌ 获取历史记录失败: $e');
      return [];
    }
  }
  
  /// 删除指定记录
  Future<bool> deleteRecord(AIAnalysisRecord record) async {
    try {
      final historyDir = await getHistoryDirectory();
      final file = File('${historyDir.path}/${record.filename}');
      
      if (await file.exists()) {
        await file.delete();
        print('✅ 已删除记录: ${record.filename}');
        return true;
      }
      
      return false;
    } catch (e) {
      print('❌ 删除记录失败: $e');
      return false;
    }
  }
  
  /// 清空所有历史记录
  Future<bool> clearAllRecords() async {
    try {
      final historyDir = await getHistoryDirectory();
      final files = historyDir.listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.json'))
          .toList();
      
      for (final file in files) {
        await file.delete();
      }
      
      print('✅ 已清空所有历史记录 (${files.length} 条)');
      return true;
    } catch (e) {
      print('❌ 清空历史记录失败: $e');
      return false;
    }
  }
  
  /// 获取历史记录统计
  Future<Map<String, dynamic>> getStatistics() async {
    final records = await getAllRecords();
    
    int totalWords = 0;
    for (final record in records) {
      totalWords += record.wordCount;
    }
    
    return {
      'totalCount': records.length,
      'totalWords': totalWords,
      'oldestDate': records.isEmpty ? null : records.last.timestamp,
      'newestDate': records.isEmpty ? null : records.first.timestamp,
    };
  }
}

