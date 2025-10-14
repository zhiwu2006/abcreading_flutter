import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/vocabulary_database.dart';
import '../gemini_service.dart';

/// Gemini词汇分析服务
/// 负责：
/// - 批量词汇难度评估
/// - 词频分析
/// - 词汇分类（学术/日常/专业）
/// - 词根词缀分析
/// - 学习路径推荐
class GeminiVocabularyAnalyzer {
  final GeminiService _geminiService = GeminiService();
  
  static const int _batchSize = 50; // 每批处理50个单词
  static const Duration _batchDelay = Duration(milliseconds: 500);
  static const Duration _cacheExpiration = Duration(days: 30);

  /// 批量分析单词
  /// [words] 单词列表
  /// [onProgress] 进度回调 (current, total)
  /// 返回：单词 → 分析结果
  Future<Map<String, Map<String, dynamic>>> analyzeBatch({
    required List<String> words,
    void Function(int current, int total)? onProgress,
  }) async {
    final results = <String, Map<String, dynamic>>{};
    
    // 分批处理
    final batches = _chunkList(words, _batchSize);
    
    for (int i = 0; i < batches.length; i++) {
      final batch = batches[i];
      
      try {
        // 检查缓存
        final cachedResults = await _getCachedBatch(batch);
        final uncachedWords = <String>[];
        
        for (final word in batch) {
          if (cachedResults.containsKey(word)) {
            results[word] = cachedResults[word]!;
          } else {
            uncachedWords.add(word);
          }
        }
        
        // 如果有未缓存的单词，调用Gemini分析
        if (uncachedWords.isNotEmpty) {
          final batchResults = await _analyzeWithGemini(uncachedWords);
          
          // 缓存结果
          await _cacheBatchResults(batchResults);
          
          results.addAll(batchResults);
        }
        
        // 更新进度
        onProgress?.call(
          (i + 1) * _batchSize,
          words.length,
        );
        
        // 避免API限流
        if (i < batches.length - 1) {
          await Future.delayed(_batchDelay);
        }
      } catch (e) {
        debugPrint('批次 ${i + 1} 分析失败: $e');
        // 对失败的单词使用默认值
        for (final word in batch) {
          if (!results.containsKey(word)) {
            results[word] = _getDefaultAnalysis(word);
          }
        }
      }
    }
    
    return results;
  }

  /// 使用Gemini分析单词
  Future<Map<String, Map<String, dynamic>>> _analyzeWithGemini(
    List<String> words,
  ) async {
    final prompt = _buildAnalysisPrompt(words);
    
    try {
      final response = await _geminiService.queryText(prompt);
      
      // 解析JSON响应
      return _parseAnalysisResponse(response, words);
    } catch (e) {
      debugPrint('Gemini分析失败: $e');
      rethrow;
    }
  }

  /// 构建分析Prompt
  String _buildAnalysisPrompt(List<String> words) {
    return '''
分析以下英语单词，为每个单词评估难度等级和其他属性。

评估标准：
1. elementary（初级）：小学水平（1-3年级），最常用的基础词汇，如 cat, dog, run, happy
2. intermediate（中级）：初中水平（7-9年级），日常常用词汇，如 although, purpose, achieve
3. advanced（高级）：高中水平（10-12年级），较复杂词汇，如 sophisticated, contemplate
4. proficient（精通）：大学水平，学术词汇，如 hypothesis, paradigm, adjacent
5. expert（专家）：研究生及以上，专业术语，如 epistemology, heuristic

词频标准：
- high: 最常用的前3000词
- medium: 3000-10000词范围
- low: 10000词以后的低频词

分类标准：
- academic: 学术、正式场合使用
- daily: 日常生活、口语
- technical: 专业技术领域
- business: 商务领域
- literary: 文学作品

单词列表：
${words.join(', ')}

请以JSON格式返回，格式如下：
{
  "word1": {
    "difficulty": "intermediate",
    "frequency": "high",
    "category": "daily",
    "syllables": 2,
    "root": "词根分析（如适用）"
  },
  "word2": { ... }
}

注意：
1. 必须为所有单词提供分析
2. difficulty必须是: elementary, intermediate, advanced, proficient, expert 之一
3. frequency必须是: high, medium, low 之一
4. category可以有多个，用逗号分隔
5. 只返回JSON，不要其他文字
''';
  }

  /// 解析Gemini响应
  Map<String, Map<String, dynamic>> _parseAnalysisResponse(
    String response,
    List<String> originalWords,
  ) {
    try {
      // 提取JSON部分
      String jsonStr = response.trim();
      
      // 移除可能的markdown代码块标记
      if (jsonStr.startsWith('```json')) {
        jsonStr = jsonStr.substring(7);
      }
      if (jsonStr.startsWith('```')) {
        jsonStr = jsonStr.substring(3);
      }
      if (jsonStr.endsWith('```')) {
        jsonStr = jsonStr.substring(0, jsonStr.length - 3);
      }
      jsonStr = jsonStr.trim();
      
      final Map<String, dynamic> parsed = jsonDecode(jsonStr);
      final results = <String, Map<String, dynamic>>{};
      
      parsed.forEach((word, analysis) {
        final wordLower = word.toLowerCase();
        final analysisMap = analysis as Map<String, dynamic>;
        
        results[wordLower] = {
          'difficulty': DifficultyLevelExtension.fromString(
            analysisMap['difficulty'] as String? ?? 'intermediate',
          ),
          'frequencyLevel': analysisMap['frequency'] as String?,
          'tags': (analysisMap['category'] as String?)?.split(',').map(
            (s) => s.trim(),
          ).toList(),
          'syllableCount': analysisMap['syllables'] as int? ?? 1,
          'rootAnalysis': analysisMap['root'] as String?,
        };
      });
      
      // 确保所有单词都有结果
      for (final word in originalWords) {
        if (!results.containsKey(word.toLowerCase())) {
          results[word.toLowerCase()] = _getDefaultAnalysis(word);
        }
      }
      
      return results;
    } catch (e) {
      debugPrint('解析分析结果失败: $e\n响应: $response');
      // 返回默认值
      final results = <String, Map<String, dynamic>>{};
      for (final word in originalWords) {
        results[word.toLowerCase()] = _getDefaultAnalysis(word);
      }
      return results;
    }
  }

  /// 获取默认分析结果
  Map<String, dynamic> _getDefaultAnalysis(String word) {
    return {
      'difficulty': DifficultyLevel.intermediate,
      'frequencyLevel': 'medium',
      'tags': <String>['general'],
      'syllableCount': _estimateSyllables(word),
      'rootAnalysis': null,
    };
  }

  /// 估算音节数（简单规则）
  int _estimateSyllables(String word) {
    // 简单估算：元音组的数量
    final vowels = 'aeiouAEIOU';
    int count = 0;
    bool lastWasVowel = false;
    
    for (int i = 0; i < word.length; i++) {
      final isVowel = vowels.contains(word[i]);
      if (isVowel && !lastWasVowel) {
        count++;
      }
      lastWasVowel = isVowel;
    }
    
    return count > 0 ? count : 1;
  }

  /// 缓存批量结果
  Future<void> _cacheBatchResults(
    Map<String, Map<String, dynamic>> results,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final expiry = DateTime.now().add(_cacheExpiration).toIso8601String();
      
      for (final entry in results.entries) {
        final cacheKey = 'gemini_analysis_${entry.key}';
        final cacheData = {
          'result': _serializeAnalysis(entry.value),
          'expiry': expiry,
        };
        await prefs.setString(cacheKey, jsonEncode(cacheData));
      }
    } catch (e) {
      debugPrint('缓存结果失败: $e');
    }
  }

  /// 获取缓存的批量结果
  Future<Map<String, Map<String, dynamic>>> _getCachedBatch(
    List<String> words,
  ) async {
    final results = <String, Map<String, dynamic>>{};
    
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      
      for (final word in words) {
        final cacheKey = 'gemini_analysis_${word.toLowerCase()}';
        final cached = prefs.getString(cacheKey);
        
        if (cached != null) {
          final cacheData = jsonDecode(cached) as Map<String, dynamic>;
          final expiry = DateTime.parse(cacheData['expiry'] as String);
          
          if (now.isBefore(expiry)) {
            results[word.toLowerCase()] = _deserializeAnalysis(
              cacheData['result'] as Map<String, dynamic>,
            );
          }
        }
      }
    } catch (e) {
      debugPrint('获取缓存失败: $e');
    }
    
    return results;
  }

  /// 序列化分析结果（用于缓存）
  Map<String, dynamic> _serializeAnalysis(Map<String, dynamic> analysis) {
    return {
      'difficulty': (analysis['difficulty'] as DifficultyLevel)
          .toString()
          .split('.')
          .last,
      'frequencyLevel': analysis['frequencyLevel'],
      'tags': analysis['tags'],
      'syllableCount': analysis['syllableCount'],
      'rootAnalysis': analysis['rootAnalysis'],
    };
  }

  /// 反序列化分析结果（从缓存）
  Map<String, dynamic> _deserializeAnalysis(Map<String, dynamic> data) {
    return {
      'difficulty': DifficultyLevelExtension.fromString(
        data['difficulty'] as String,
      ),
      'frequencyLevel': data['frequencyLevel'] as String?,
      'tags': (data['tags'] as List<dynamic>?)?.map((e) => e as String)
          .toList(),
      'syllableCount': data['syllableCount'] as int,
      'rootAnalysis': data['rootAnalysis'] as String?,
    };
  }

  /// 分割列表为批次
  List<List<T>> _chunkList<T>(List<T> list, int chunkSize) {
    final chunks = <List<T>>[];
    for (int i = 0; i < list.length; i += chunkSize) {
      final end = (i + chunkSize < list.length) ? i + chunkSize : list.length;
      chunks.add(list.sublist(i, end));
    }
    return chunks;
  }

  /// 清除所有缓存
  Future<void> clearCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys();
      
      for (final key in keys) {
        if (key.startsWith('gemini_analysis_')) {
          await prefs.remove(key);
        }
      }
      
      debugPrint('Gemini分析缓存已清除');
    } catch (e) {
      debugPrint('清除缓存失败: $e');
    }
  }

  /// 重新分析单个单词（基于测试反馈）
  Future<Map<String, dynamic>?> reanalyzeWord({
    required String word,
    required String currentDifficulty,
    required double userAccuracy,
    required int testCount,
  }) async {
    final prompt = '''
基于用户测试数据，重新评估单词 "$word" 的难度。

当前评估：
- AI评估难度: $currentDifficulty
- 用户正确率: ${userAccuracy.toStringAsFixed(1)}%
- 测试次数: $testCount

请分析：
1. 难度评估是否准确？
2. 为什么用户表现与预期不符？
3. 建议的新难度等级（elementary/intermediate/advanced/proficient/expert）
4. 针对性学习建议

请以JSON格式返回：
{
  "newDifficulty": "难度等级",
  "reason": "分析原因",
  "suggestion": "学习建议"
}
''';

    try {
      final response = await _geminiService.queryText(prompt);

      // 解析响应
      String jsonStr = response.trim();
      if (jsonStr.startsWith('```json')) {
        jsonStr = jsonStr.substring(7);
      }
      if (jsonStr.startsWith('```')) {
        jsonStr = jsonStr.substring(3);
      }
      if (jsonStr.endsWith('```')) {
        jsonStr = jsonStr.substring(0, jsonStr.length - 3);
      }
      jsonStr = jsonStr.trim();

      final parsed = jsonDecode(jsonStr) as Map<String, dynamic>;

      return {
        'difficulty': DifficultyLevelExtension.fromString(
          parsed['newDifficulty'] as String? ?? currentDifficulty,
        ),
        'reason': parsed['reason'] as String?,
        'suggestion': parsed['suggestion'] as String?,
      };
    } catch (e) {
      debugPrint('重新分析失败: $e');
      return null;
    }
  }
}

