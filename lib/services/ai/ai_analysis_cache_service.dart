import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../../models/lesson.dart';
import 'ai_content_exporter.dart';
import '../gemini_service.dart';

/// 分析状态枚举
enum AnalysisState {
  idle,       // 空闲
  analyzing,  // 分析中
  completed,  // 已完成
  failed,     // 失败
}

/// 分析缓存数据模型
class AIAnalysisCache {
  final int lessonNumber;
  final String lessonTitle;
  final String analysis;
  final DateTime timestamp;
  final bool includeVocabulary;
  final bool includeSentences;
  
  // 预留字段（用于后续远程同步）
  final String? remoteId;
  final bool isSynced;
  final DateTime? syncedAt;
  
  AIAnalysisCache({
    required this.lessonNumber,
    required this.lessonTitle,
    required this.analysis,
    required this.timestamp,
    this.includeVocabulary = true,
    this.includeSentences = true,
    this.remoteId,
    this.isSynced = false,
    this.syncedAt,
  });
  
  Map<String, dynamic> toJson() {
    return {
      'lessonNumber': lessonNumber,
      'lessonTitle': lessonTitle,
      'analysis': analysis,
      'timestamp': timestamp.toIso8601String(),
      'includeVocabulary': includeVocabulary,
      'includeSentences': includeSentences,
      'remoteId': remoteId,
      'isSynced': isSynced,
      'syncedAt': syncedAt?.toIso8601String(),
    };
  }
  
  factory AIAnalysisCache.fromJson(Map<String, dynamic> json) {
    return AIAnalysisCache(
      lessonNumber: json['lessonNumber'] as int,
      lessonTitle: json['lessonTitle'] as String,
      analysis: json['analysis'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      includeVocabulary: json['includeVocabulary'] as bool? ?? true,
      includeSentences: json['includeSentences'] as bool? ?? true,
      remoteId: json['remoteId'] as String?,
      isSynced: json['isSynced'] as bool? ?? false,
      syncedAt: json['syncedAt'] != null 
          ? DateTime.parse(json['syncedAt'] as String) 
          : null,
    );
  }
}

/// 分析状态信息
class AnalysisCacheStatus {
  final AnalysisState state;
  final String? analysis;
  final String? error;
  final int? currentLessonNumber;
  
  AnalysisCacheStatus({
    required this.state,
    this.analysis,
    this.error,
    this.currentLessonNumber,
  });
}

/// AI 分析缓存服务
/// 
/// 负责管理课程AI分析的缓存，支持后台自动分析和状态管理
class AIAnalysisCacheService {
  static final AIAnalysisCacheService _instance = AIAnalysisCacheService._internal();
  factory AIAnalysisCacheService() => _instance;
  AIAnalysisCacheService._internal();
  
  // 服务实例
  final _exporter = AIContentExporter();
  final _geminiService = GeminiService();
  
  // 状态管理
  AnalysisState _state = AnalysisState.idle;
  String? _currentAnalysis;
  String? _error;
  int? _currentLessonNumber;
  
  // Stream 控制器
  final _statusController = StreamController<AnalysisCacheStatus>.broadcast();
  
  // 用于取消分析
  StreamSubscription? _analysisSubscription;
  
  /// 获取状态流
  Stream<AnalysisCacheStatus> get statusStream => _statusController.stream;
  
  /// 获取当前状态
  AnalysisCacheStatus getCurrentStatus() {
    return AnalysisCacheStatus(
      state: _state,
      analysis: _currentAnalysis,
      error: _error,
      currentLessonNumber: _currentLessonNumber,
    );
  }
  
  /// 获取缓存目录
  Future<Directory> getCacheDirectory() async {
    final directory = await getApplicationDocumentsDirectory();
    final cacheDir = Directory('${directory.path}/ai_analysis_cache');
    
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    
    return cacheDir;
  }
  
  /// 获取缓存文件路径
  Future<String> _getCacheFilePath(int lessonNumber) async {
    final cacheDir = await getCacheDirectory();
    return '${cacheDir.path}/lesson_${lessonNumber}_cache.json';
  }
  
  /// 获取缓存的分析结果
  Future<AIAnalysisCache?> getCachedAnalysis(int lessonNumber) async {
    try {
      final filePath = await _getCacheFilePath(lessonNumber);
      final file = File(filePath);
      
      if (!await file.exists()) {
        return null;
      }
      
      // 检查缓存是否过期（7天）
      final stat = await file.stat();
      final age = DateTime.now().difference(stat.modified);
      if (age.inDays > 7) {
        await file.delete();
        return null;
      }
      
      final content = await file.readAsString();
      final json = jsonDecode(content) as Map<String, dynamic>;
      return AIAnalysisCache.fromJson(json);
    } catch (e) {
      print('❌ 读取缓存失败: $e');
      return null;
    }
  }
  
  /// 保存缓存到本地
  Future<void> saveCacheToLocal(AIAnalysisCache cache) async {
    try {
      final filePath = await _getCacheFilePath(cache.lessonNumber);
      final file = File(filePath);
      await file.writeAsString(jsonEncode(cache.toJson()));
      print('✅ 缓存已保存: lesson_${cache.lessonNumber}_cache.json');
    } catch (e) {
      print('❌ 保存缓存失败: $e');
    }
  }
  
  /// 清除指定课程的缓存
  Future<void> clearCache(int lessonNumber) async {
    try {
      final filePath = await _getCacheFilePath(lessonNumber);
      final file = File(filePath);
      
      if (await file.exists()) {
        await file.delete();
        print('✅ 已清除缓存: lesson_${lessonNumber}');
      }
    } catch (e) {
      print('❌ 清除缓存失败: $e');
    }
  }
  
  /// 清除所有缓存
  Future<void> clearAllCaches() async {
    try {
      final cacheDir = await getCacheDirectory();
      final files = cacheDir.listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.json'))
          .toList();
      
      for (final file in files) {
        await file.delete();
      }
      
      print('✅ 已清除所有缓存 (${files.length} 个文件)');
    } catch (e) {
      print('❌ 清除所有缓存失败: $e');
    }
  }
  
  /// 清理过期缓存
  Future<void> cleanupExpiredCaches() async {
    try {
      final cacheDir = await getCacheDirectory();
      final files = cacheDir.listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.json'))
          .toList();
      
      int deletedCount = 0;
      for (final file in files) {
        final stat = await file.stat();
        final age = DateTime.now().difference(stat.modified);
        
        if (age.inDays > 7) {
          await file.delete();
          deletedCount++;
        }
      }
      
      if (deletedCount > 0) {
        print('✅ 已清理 $deletedCount 个过期缓存');
      }
    } catch (e) {
      print('❌ 清理过期缓存失败: $e');
    }
  }
  
  /// 开始自动分析
  Future<void> startAutoAnalysis(Lesson lesson) async {
    // 如果正在分析其他课程，先取消
    if (_state == AnalysisState.analyzing) {
      cancelAnalysis();
    }
    
    _currentLessonNumber = lesson.lesson;
    _error = null;
    
    try {
      // 先检查缓存
      final cached = await getCachedAnalysis(lesson.lesson);
      if (cached != null) {
        print('✅ 使用缓存的分析结果: Lesson ${lesson.lesson}');
        _state = AnalysisState.completed;
        _currentAnalysis = cached.analysis;
        _emitStatus();
        return;
      }
      
      print('🚀 开始后台分析: Lesson ${lesson.lesson}');
      _state = AnalysisState.analyzing;
      _currentAnalysis = '';
      _emitStatus();
      
      // 生成导出内容
      final content = await _exporter.exportLesson(
        lesson: lesson,
        includeVocabulary: true,
        includeSentences: true,
        includeQuestions: false,
      );
      
      // 构建分析提示词
      final prompt = _buildAnalysisPrompt(content);
      
      // 开始流式分析（使用 Flash 模型提升速度）
      final analysisStream = _geminiService.queryTextStream(
        prompt,
        model: 'gemini-2.5-flash',
      );
      
      // 监听分析流
      _analysisSubscription = analysisStream.listen(
        (chunk) {
          _currentAnalysis = (_currentAnalysis ?? '') + chunk;
          _emitStatus();
        },
        onError: (error) {
          print('❌ 分析失败: $error');
          _state = AnalysisState.failed;
          _error = error.toString();
          _emitStatus();
          
          // 显示错误提示
          _showErrorToast();
        },
        onDone: () async {
          print('✅ 分析完成: Lesson ${lesson.lesson}');
          _state = AnalysisState.completed;
          _emitStatus();
          
          // 保存到缓存
          if (_currentAnalysis != null && _currentAnalysis!.isNotEmpty) {
            final cache = AIAnalysisCache(
              lessonNumber: lesson.lesson,
              lessonTitle: lesson.title,
              analysis: _currentAnalysis!,
              timestamp: DateTime.now(),
              includeVocabulary: true,
              includeSentences: true,
            );
            
            await saveCacheToLocal(cache);
          }
        },
        cancelOnError: true,
      );
    } catch (e) {
      print('❌ 启动分析失败: $e');
      _state = AnalysisState.failed;
      _error = e.toString();
      _emitStatus();
      _showErrorToast();
    }
  }
  
  /// 取消当前分析
  void cancelAnalysis() {
    if (_analysisSubscription != null) {
      _analysisSubscription!.cancel();
      _analysisSubscription = null;
      print('🛑 已取消分析');
    }
    
    _state = AnalysisState.idle;
    _currentAnalysis = null;
    _error = null;
    _emitStatus();
  }
  
  /// 发送状态更新
  void _emitStatus() {
    if (!_statusController.isClosed) {
      _statusController.add(getCurrentStatus());
    }
  }
  
  /// 显示错误提示
  void _showErrorToast() {
    // Toast 提示将在 LessonContent 中处理
    // 这里只是标记错误状态
  }
  
  /// 构建分析提示词
  String _buildAnalysisPrompt(String content) {
    return '''
请作为一位专业且富有经验的英语老师，深度分析以下课程内容，提供详细、系统的教学指导。

课程内容：
$content

---

请按照以下结构进行详细分析：

## 📖 第一部分：全文内容详解

请逐段详细讲解课文内容，要求：

1. **逐段解析**：按照课文的段落顺序，详细讲解每段的意思
2. **标注重点词汇**：在讲解过程中，把重点词汇用括号标注，格式：**单词**（中文释义）
3. **语境说明**：说明每个重点词汇在当前语境下的具体含义
4. **连贯性**：确保讲解流畅自然，像给学生面对面讲课一样

## 📚 第二部分：重点词汇深度解析

现在对第一部分中标注的重点词汇进行详细展开，每个词汇包含：
- 词性、音标、基本释义
- 文中用法和具体含义
- 常见搭配（3-5个）
- 实用例句（2-3个）
- 易错点说明

## 🎯 第三部分：重点句型与语法解析

深入分析课文中的重要句型和语法结构：
- 引用原句
- 结构分析和语法要点
- 详细讲解和使用场景
- 类似句型例句
- 常见错误对比

## 💡 第四部分：学习建议与易错提醒

提供学习顺序、记忆方法、练习重点和易错提醒。

请开始详细分析：
''';
  }
  
  /// 释放资源
  void dispose() {
    _analysisSubscription?.cancel();
    _statusController.close();
  }
  
  // 预留方法：远程同步（后续实现）
  
  /// 同步到远程数据库
  Future<void> syncToRemote(AIAnalysisCache cache) async {
    // TODO: 实现 Supabase 同步
    throw UnimplementedError('远程同步功能尚未实现');
  }
  
  /// 从远程获取
  Future<AIAnalysisCache?> fetchFromRemote(int lessonNumber) async {
    // TODO: 实现从 Supabase 获取
    throw UnimplementedError('远程获取功能尚未实现');
  }
}

