import 'dart:convert';
import 'package:flutter/foundation.dart';

import '../../models/vocabulary_database.dart';
import '../gemini_service.dart';

/// 词汇智能分类服务
/// 利用 Gemini AI 进行多维度词汇分类
class WordClassificationService {
  final GeminiService _geminiService = GeminiService();

  /// 批量分类词汇（支持所有分类维度）
  /// 
  /// 返回更新后的单词条目列表
  Future<List<WordEntry>> classifyWords(
    List<WordEntry> words, {
    void Function(String)? onProgress,
  }) async {
    if (words.isEmpty) {
      return [];
    }

    onProgress?.call('开始使用 AI 分析词汇...');

    // 分批处理，每批50个单词
    const batchSize = 50;
    final result = <WordEntry>[];

    for (int i = 0; i < words.length; i += batchSize) {
      final end = (i + batchSize < words.length) ? i + batchSize : words.length;
      final batch = words.sublist(i, end);

      onProgress?.call(
        '正在分析第 ${i ~/ batchSize + 1} 批单词 (${i + 1}-$end / ${words.length})...',
      );

      try {
        final classifiedBatch = await _classifyBatch(batch);
        result.addAll(classifiedBatch);
        
        // 避免API限流
        if (end < words.length) {
          await Future.delayed(const Duration(seconds: 2));
        }
      } catch (e) {
        debugPrint('批次分类失败: $e, 使用原始数据');
        result.addAll(batch);
      }
    }

    onProgress?.call('AI 分类完成！');
    return result;
  }

  /// 分类单个批次
  Future<List<WordEntry>> _classifyBatch(List<WordEntry> words) async {
    final prompt = _buildClassificationPrompt(words);
    
    try {
      final response = await _geminiService.queryText(prompt);
      return _parseClassificationResponse(response, words);
    } catch (e) {
      debugPrint('AI 分类请求失败: $e');
      rethrow;
    }
  }

  /// 构建分类提示词
  String _buildClassificationPrompt(List<WordEntry> words) {
    final wordList = words
        .map((w) => '${w.word}: ${w.meaning}')
        .join('\n');

    return '''
你是一个专业的英语词汇分类专家。请为以下单词进行多维度分类分析。

单词列表：
$wordList

请为每个单词提供以下分类信息：
1. **词性** (partOfSpeech): noun, verb, adjective, adverb, pronoun, preposition, conjunction, interjection, article, phrase, other
2. **主题分类** (themes): 可多选，如 daily, food, travel, education, work, technology, health, sports, entertainment, nature, business, science, art, emotion, social, time, number, color, clothing, family, animal, plant, weather, geography, other
3. **形近词** (similarWords): 列出3-5个拼写相似的单词
4. **同义词** (synonyms): 列出2-4个同义词
5. **反义词** (antonyms): 如果有，列出1-2个反义词
6. **词根分析** (rootWord): 词根词源分析
7. **词族** (wordFamily): 同根词（如果有）
8. **常用搭配** (collocations): 常用词组搭配
9. **记忆技巧** (mnemonic): 简洁的记忆方法

请以JSON格式返回，格式如下：
{
  "classifications": [
    {
      "word": "单词",
      "partOfSpeech": "词性",
      "themes": ["主题1", "主题2"],
      "memoryAids": {
        "similar": {
          "words": ["形近词1", "形近词2"],
          "explanation": "区分说明"
        },
        "synonym": {
          "words": ["同义词1"],
          "explanation": "用法区别"
        },
        "antonym": {
          "words": ["反义词1"],
          "explanation": null
        },
        "rootWord": {
          "words": ["词根"],
          "explanation": "词根含义和来源"
        },
        "wordFamily": {
          "words": ["同根词1", "同根词2"],
          "explanation": "词族说明"
        },
        "collocation": {
          "words": ["搭配1", "搭配2"],
          "explanation": "常用搭配"
        },
        "mnemonic": {
          "words": [],
          "explanation": "记忆技巧"
        }
      }
    }
  ]
}

注意：
- 如果某个单词的某项信息不适用或无法确定，可以省略该字段
- memoryAids 中如果某个类型不适用，可以不包含
- themes 可以包含多个主题
- 确保返回的JSON格式正确
''';
  }

  /// 解析AI响应
  List<WordEntry> _parseClassificationResponse(
    String response,
    List<WordEntry> originalWords,
  ) {
    try {
      // 清理响应
      String cleanedResponse = response.trim();
      cleanedResponse = cleanedResponse.replaceAll('```json', '');
      cleanedResponse = cleanedResponse.replaceAll('```', '');
      cleanedResponse = cleanedResponse.trim();

      final jsonData = jsonDecode(cleanedResponse) as Map<String, dynamic>;
      final classifications = jsonData['classifications'] as List<dynamic>;

      // 创建单词映射表
      final wordMap = {
        for (var word in originalWords) word.word.toLowerCase(): word
      };

      final result = <WordEntry>[];

      for (final classification in classifications) {
        final classMap = classification as Map<String, dynamic>;
        final word = (classMap['word'] as String).toLowerCase();
        final originalWord = wordMap[word];

        if (originalWord == null) {
          debugPrint('警告: 找不到单词 $word');
          continue;
        }

        // 解析词性
        PartOfSpeech? partOfSpeech;
        if (classMap['partOfSpeech'] != null) {
          partOfSpeech = PartOfSpeechExtension.fromString(
            classMap['partOfSpeech'] as String,
          );
        }

        // 解析主题
        final themes = <WordTheme>[];
        if (classMap['themes'] != null) {
          for (final theme in classMap['themes'] as List<dynamic>) {
            themes.add(WordThemeExtension.fromString(theme as String));
          }
        }

        // 解析记忆辅助
        final memoryAids = <MemoryAidType, MemoryAid>{};
        if (classMap['memoryAids'] != null) {
          final aidsMap = classMap['memoryAids'] as Map<String, dynamic>;
          
          for (final entry in aidsMap.entries) {
            final type = MemoryAidTypeExtension.fromString(entry.key);
            final aidData = entry.value as Map<String, dynamic>;
            
            memoryAids[type] = MemoryAid(
              type: type,
              words: (aidData['words'] as List<dynamic>).cast<String>(),
              explanation: aidData['explanation'] as String?,
            );
          }
        }

        // 更新单词条目
        result.add(originalWord.copyWith(
          partOfSpeech: partOfSpeech,
          themes: themes.isNotEmpty ? themes : null,
          memoryAids: memoryAids.isNotEmpty ? memoryAids : null,
        ));
      }

      // 添加未分类的单词
      for (final word in originalWords) {
        if (!result.any((w) => w.word.toLowerCase() == word.word.toLowerCase())) {
          result.add(word);
        }
      }

      return result;
    } catch (e) {
      debugPrint('解析分类响应失败: $e');
      debugPrint('响应内容: $response');
      return originalWords;
    }
  }

  /// 快速分类（仅词性和主题）
  /// 适用于大批量单词的快速处理
  Future<List<WordEntry>> quickClassify(
    List<WordEntry> words, {
    void Function(String)? onProgress,
  }) async {
    if (words.isEmpty) {
      return [];
    }

    onProgress?.call('开始快速分类...');

    const batchSize = 100;
    final result = <WordEntry>[];

    for (int i = 0; i < words.length; i += batchSize) {
      final end = (i + batchSize < words.length) ? i + batchSize : words.length;
      final batch = words.sublist(i, end);

      onProgress?.call(
        '正在处理第 ${i ~/ batchSize + 1} 批 (${i + 1}-$end / ${words.length})...',
      );

      try {
        final classifiedBatch = await _quickClassifyBatch(batch);
        result.addAll(classifiedBatch);
        
        if (end < words.length) {
          await Future.delayed(const Duration(seconds: 1));
        }
      } catch (e) {
        debugPrint('快速分类失败: $e');
        result.addAll(batch);
      }
    }

    onProgress?.call('快速分类完成！');
    return result;
  }

  /// 快速分类单个批次
  Future<List<WordEntry>> _quickClassifyBatch(List<WordEntry> words) async {
    final wordList = words.map((w) => '${w.word}: ${w.meaning}').join('\n');

    final prompt = '''
请为以下单词标注词性和主题分类。只需要简单分类，不需要详细分析。

单词列表：
$wordList

词性选项：noun, verb, adjective, adverb, pronoun, preposition, conjunction, phrase, other
主题选项：daily, food, travel, education, work, technology, health, sports, entertainment, nature, business, science, art, emotion, social, time, number, color, clothing, family, animal, plant, weather, geography, other

返回JSON格式：
{
  "words": [
    {
      "word": "单词",
      "partOfSpeech": "词性",
      "themes": ["主题1"]
    }
  ]
}
''';

    try {
      final response = await _geminiService.queryText(prompt);
      return _parseQuickClassificationResponse(response, words);
    } catch (e) {
      debugPrint('快速分类请求失败: $e');
      rethrow;
    }
  }

  /// 解析快速分类响应
  List<WordEntry> _parseQuickClassificationResponse(
    String response,
    List<WordEntry> originalWords,
  ) {
    try {
      String cleanedResponse = response.trim();
      cleanedResponse = cleanedResponse.replaceAll('```json', '');
      cleanedResponse = cleanedResponse.replaceAll('```', '');
      cleanedResponse = cleanedResponse.trim();

      final jsonData = jsonDecode(cleanedResponse) as Map<String, dynamic>;
      final wordsList = jsonData['words'] as List<dynamic>;

      final wordMap = {
        for (var word in originalWords) word.word.toLowerCase(): word
      };

      final result = <WordEntry>[];

      for (final item in wordsList) {
        final itemMap = item as Map<String, dynamic>;
        final word = (itemMap['word'] as String).toLowerCase();
        final originalWord = wordMap[word];

        if (originalWord == null) continue;

        PartOfSpeech? partOfSpeech;
        if (itemMap['partOfSpeech'] != null) {
          partOfSpeech = PartOfSpeechExtension.fromString(
            itemMap['partOfSpeech'] as String,
          );
        }

        final themes = <WordTheme>[];
        if (itemMap['themes'] != null) {
          for (final theme in itemMap['themes'] as List<dynamic>) {
            themes.add(WordThemeExtension.fromString(theme as String));
          }
        }

        result.add(originalWord.copyWith(
          partOfSpeech: partOfSpeech,
          themes: themes.isNotEmpty ? themes : null,
        ));
      }

      for (final word in originalWords) {
        if (!result.any((w) => w.word.toLowerCase() == word.word.toLowerCase())) {
          result.add(word);
        }
      }

      return result;
    } catch (e) {
      debugPrint('解析快速分类响应失败: $e');
      return originalWords;
    }
  }

  /// 查找形近词
  /// 基于拼写相似度算法
  List<String> findSimilarWords(String word, List<String> vocabulary) {
    final similar = <String>[];
    
    for (final candidate in vocabulary) {
      if (candidate.toLowerCase() == word.toLowerCase()) continue;
      
      // 计算相似度
      final similarity = _calculateSimilarity(word.toLowerCase(), candidate.toLowerCase());
      
      // 相似度阈值：0.7
      if (similarity >= 0.7) {
        similar.add(candidate);
      }
    }
    
    // 按相似度排序，取前5个
    similar.sort((a, b) {
      final simA = _calculateSimilarity(word.toLowerCase(), a.toLowerCase());
      final simB = _calculateSimilarity(word.toLowerCase(), b.toLowerCase());
      return simB.compareTo(simA);
    });
    
    return similar.take(5).toList();
  }

  /// 计算两个字符串的相似度（Levenshtein距离）
  double _calculateSimilarity(String s1, String s2) {
    if (s1 == s2) return 1.0;
    if (s1.isEmpty || s2.isEmpty) return 0.0;
    
    final distance = _levenshteinDistance(s1, s2);
    final maxLen = s1.length > s2.length ? s1.length : s2.length;
    
    return 1.0 - (distance / maxLen);
  }

  /// Levenshtein 距离算法
  int _levenshteinDistance(String s1, String s2) {
    final m = s1.length;
    final n = s2.length;
    
    if (m == 0) return n;
    if (n == 0) return m;
    
    final dp = List.generate(m + 1, (_) => List.filled(n + 1, 0));
    
    for (int i = 0; i <= m; i++) {
      dp[i][0] = i;
    }
    for (int j = 0; j <= n; j++) {
      dp[0][j] = j;
    }
    
    for (int i = 1; i <= m; i++) {
      for (int j = 1; j <= n; j++) {
        if (s1[i - 1] == s2[j - 1]) {
          dp[i][j] = dp[i - 1][j - 1];
        } else {
          dp[i][j] = 1 + [
            dp[i - 1][j],     // 删除
            dp[i][j - 1],     // 插入
            dp[i - 1][j - 1], // 替换
          ].reduce((a, b) => a < b ? a : b);
        }
      }
    }
    
    return dp[m][n];
  }
}



