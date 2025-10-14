import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../../services/gemini_service.dart';
import '../../models/word_memory_card.dart';

/// AI记忆助手服务
/// 
/// 调用Gemini生成记忆辅助内容和个性化学习建议
class AIMemoryAssistant {
  static final AIMemoryAssistant _instance = AIMemoryAssistant._internal();
  factory AIMemoryAssistant() => _instance;
  AIMemoryAssistant._internal();

  final _geminiService = GeminiService();

  /// 生成记忆技巧
  /// 
  /// 为单词生成：词根分析、联想记忆、记忆口诀、关联词汇
  Future<Map<String, dynamic>> generateMemoryTechnique({
    required String word,
    required String meaning,
    String? exampleSentence,
  }) async {
    try {
      debugPrint('🤖 [AI记忆助手] 为 "$word" 生成记忆技巧...');
      
      final prompt = '''
你是一位经验丰富的英语记忆专家。请为单词"$word"（释义：$meaning）设计高效的记忆方法。

要求：
1. 词根词缀分析（如果适用，分析词根、前缀、后缀）
2. 联想记忆法（可使用谐音、形近词、意义关联等）
3. 简短易记的记忆口诀（朗朗上口，不超过20字）
4. 推荐3-5个相关词汇（同根词、近义词或反义词）

以JSON格式返回，格式如下：
{
  "rootAnalysis": "词根分析内容（如无则为null）",
  "association": "联想记忆方法",
  "mnemonic": "记忆口诀",
  "relatedWords": ["相关词1", "相关词2", "相关词3"]
}

注意：
- 回答要简洁实用，适合中国学生
- 如果没有明显的词根词缀，rootAnalysis设为null
- 联想记忆要生动有趣
- 记忆口诀要押韵或有节奏感
''';

      final response = await _geminiService.queryText(
        prompt,
        model: 'gemini-2.5-flash', // 使用快速模型
      );
      
      // 解析JSON响应
      final jsonMatch = RegExp(r'\{[^{}]*(?:\{[^{}]*\}[^{}]*)*\}').firstMatch(response);
      if (jsonMatch != null) {
        final jsonStr = jsonMatch.group(0)!;
        final data = jsonDecode(jsonStr) as Map<String, dynamic>;
        
        debugPrint('✅ [AI记忆助手] 成功生成记忆技巧');
        return data;
      } else {
        debugPrint('⚠️ [AI记忆助手] JSON解析失败，返回默认值');
        return _getDefaultMemoryTechnique(word, meaning);
      }
    } catch (e) {
      debugPrint('❌ [AI记忆助手] 生成记忆技巧失败: $e');
      return _getDefaultMemoryTechnique(word, meaning);
    }
  }

  /// 生成趣味记忆故事
  /// 
  /// 创造性短故事帮助记忆单词
  Future<String> generateMnemonicStory({
    required String word,
    required String meaning,
  }) async {
    try {
      debugPrint('🤖 [AI记忆助手] 为 "$word" 生成记忆故事...');
      
      final prompt = '''
请为英语单词"$word"（释义：$meaning）创作一个有趣的记忆故事。

要求：
1. 故事长度：50-80字
2. 情节生动有趣，易于记忆
3. 故事中要巧妙融入单词的发音或拼写特点
4. 故事结局要与单词意思相关

直接返回故事内容，不要其他说明。
''';

      final response = await _geminiService.queryText(
        prompt,
        model: 'gemini-2.5-flash',
      );
      
      debugPrint('✅ [AI记忆助手] 成功生成记忆故事');
      return response.trim();
    } catch (e) {
      debugPrint('❌ [AI记忆助手] 生成记忆故事失败: $e');
      return '暂无记忆故事';
    }
  }

  /// 批量生成记忆技巧
  /// 
  /// 一次请求为多个单词生成记忆技巧（提高效率）
  Future<Map<String, Map<String, dynamic>>> batchGenerateMemoryTechniques({
    required List<WordMemoryCard> cards,
    int batchSize = 5,
  }) async {
    final results = <String, Map<String, dynamic>>{};
    
    // 分批处理
    for (int i = 0; i < cards.length; i += batchSize) {
      final batch = cards.skip(i).take(batchSize).toList();
      
      try {
        final prompt = _buildBatchPrompt(batch);
        final response = await _geminiService.queryText(
          prompt,
          model: 'gemini-2.5-flash',
        );
        
        final batchResults = _parseBatchResponse(response, batch);
        results.addAll(batchResults);
        
        // 避免API频率限制
        await Future.delayed(const Duration(milliseconds: 500));
      } catch (e) {
        debugPrint('❌ [AI记忆助手] 批量生成失败: $e');
        // 为失败的批次使用默认值
        for (final card in batch) {
          results[card.id] = _getDefaultMemoryTechnique(card.word, card.meaning);
        }
      }
    }
    
    return results;
  }

  /// 分析学习模式
  /// 
  /// 识别薄弱环节，给出改进建议
  Future<Map<String, dynamic>> analyzeLearningPattern({
    required List<WordMemoryCard> allCards,
    required List<WordMemoryCard> recentCards,
  }) async {
    try {
      debugPrint('🤖 [AI记忆助手] 分析学习模式...');
      
      // 统计数据
      final total = allCards.length;
      final mastered = allCards.where((c) => c.status == MemoryStatus.mastered).length;
      final masteryRate = total > 0 ? (mastered / total * 100).toStringAsFixed(1) : '0';
      
      var totalInterval = 0;
      var totalAccuracy = 0.0;
      for (final card in allCards) {
        totalInterval += card.intervalDays;
        totalAccuracy += card.accuracy;
      }
      final avgInterval = total > 0 ? (totalInterval / total).toStringAsFixed(1) : '0';
      final avgAccuracy = total > 0 ? (totalAccuracy / total).toStringAsFixed(1) : '0';
      
      // 最近错误的词汇
      final recentErrors = recentCards
          .where((c) => c.accuracy < 60)
          .take(5)
          .map((c) => c.word)
          .join('、');
      
      final prompt = '''
请分析用户的英语单词学习数据，给出专业建议：

学习数据：
- 总词汇数：$total
- 已掌握：$mastered ($masteryRate%)
- 平均复习间隔：$avgInterval天
- 平均正确率：$avgAccuracy%
- 最近错误较多的词汇：${recentErrors.isNotEmpty ? recentErrors : '无'}

请提供：
1. 学习模式评价（50字内）
2. 薄弱环节诊断（找出3个主要问题）
3. 具体改进建议（3条，每条20字内）
4. 下周学习计划（简要说明重点和目标）

以JSON格式返回：
{
  "evaluation": "学习模式评价",
  "weaknesses": ["问题1", "问题2", "问题3"],
  "suggestions": ["建议1", "建议2", "建议3"],
  "weeklyPlan": "下周学习计划"
}
''';

      final response = await _geminiService.queryText(
        prompt,
        model: 'gemini-2.5-flash',
      );
      
      // 解析JSON
      final jsonMatch = RegExp(r'\{[^{}]*(?:\{[^{}]*\}[^{}]*)*\}').firstMatch(response);
      if (jsonMatch != null) {
        final jsonStr = jsonMatch.group(0)!;
        final data = jsonDecode(jsonStr) as Map<String, dynamic>;
        
        debugPrint('✅ [AI记忆助手] 成功生成学习分析');
        return data;
      } else {
        return _getDefaultAnalysis();
      }
    } catch (e) {
      debugPrint('❌ [AI记忆助手] 分析学习模式失败: $e');
      return _getDefaultAnalysis();
    }
  }

  /// 创建个性化复习计划
  /// 
  /// 基于历史数据，考虑遗忘曲线，优化复习顺序
  Future<Map<String, dynamic>> createPersonalizedPlan({
    required List<WordMemoryCard> dueCards,
    required int availableMinutes,
  }) async {
    try {
      debugPrint('🤖 [AI记忆助手] 创建个性化复习计划...');
      
      // 按优先级排序
      final urgent = dueCards.where((c) => c.masteryScore < 40).length;
      final important = dueCards.where((c) => 
        c.masteryScore >= 40 && c.masteryScore < 70
      ).length;
      final review = dueCards.where((c) => c.masteryScore >= 70).length;
      
      final prompt = '''
请根据用户的学习情况，制定今日复习计划：

复习数据：
- 待复习总数：${dueCards.length}词
- 薄弱词汇（掌握度<40%）：$urgent词
- 一般词汇（掌握度40-70%）：$important词
- 熟悉词汇（掌握度>70%）：$review词
- 可用时间：$availableMinutes分钟

请提供：
1. 优先复习顺序（薄弱→一般→熟悉）
2. 每类词汇的建议学习时间分配
3. 复习方法建议（针对不同掌握度）
4. 今日目标设定

以JSON格式返回：
{
  "priority": ["先复习类别1", "再复习类别2", "最后复习类别3"],
  "timeAllocation": {
    "weak": "分钟数",
    "medium": "分钟数",
    "strong": "分钟数"
  },
  "methods": ["方法1", "方法2", "方法3"],
  "goal": "今日目标描述"
}
''';

      final response = await _geminiService.queryText(
        prompt,
        model: 'gemini-2.5-flash',
      );
      
      final jsonMatch = RegExp(r'\{[^{}]*(?:\{[^{}]*\}[^{}]*)*\}').firstMatch(response);
      if (jsonMatch != null) {
        final jsonStr = jsonMatch.group(0)!;
        final data = jsonDecode(jsonStr) as Map<String, dynamic>;
        
        debugPrint('✅ [AI记忆助手] 成功创建复习计划');
        return data;
      } else {
        return _getDefaultPlan(dueCards.length);
      }
    } catch (e) {
      debugPrint('❌ [AI记忆助手] 创建复习计划失败: $e');
      return _getDefaultPlan(dueCards.length);
    }
  }

  /// 预测掌握时间
  /// 
  /// 根据当前进度，预估达到掌握所需时间
  Future<String> predictMasteryTime(WordMemoryCard card) async {
    try {
      final currentMastery = card.masteryScore;
      final reviewCount = card.reviewCount;
      final accuracy = card.accuracy;
      
      final prompt = '''
预测英语单词"${card.word}"达到完全掌握（掌握度>80%）所需时间：

当前数据：
- 当前掌握度：${currentMastery.toStringAsFixed(0)}%
- 已复习次数：$reviewCount
- 正确率：${accuracy.toStringAsFixed(0)}%
- 当前间隔：${card.intervalDays}天

请给出：
1. 预计还需复习次数
2. 预计总天数
3. 加速掌握的建议

用简洁的一句话回答，格式：
"预计还需X次复习，约Y天可完全掌握。建议：Z"
''';

      final response = await _geminiService.queryText(
        prompt,
        model: 'gemini-2.5-flash-lite', // 使用最快模型
      );
      
      return response.trim();
    } catch (e) {
      debugPrint('❌ [AI记忆助手] 预测掌握时间失败: $e');
      return '预计还需${10 - card.reviewCount}次复习，约${(10 - card.reviewCount) * 3}天可完全掌握';
    }
  }

  // ==================== 辅助方法 ====================

  /// 获取默认记忆技巧
  Map<String, dynamic> _getDefaultMemoryTechnique(String word, String meaning) {
    return {
      'rootAnalysis': null,
      'association': '建议多次朗读单词，结合例句记忆',
      'mnemonic': '$word - $meaning',
      'relatedWords': <String>[],
    };
  }

  /// 获取默认学习分析
  Map<String, dynamic> _getDefaultAnalysis() {
    return {
      'evaluation': '学习进度良好，继续保持',
      'weaknesses': ['需要更多练习', '复习频率可以提高', '注意词汇应用'],
      'suggestions': ['每天坚持复习', '增加例句学习', '定期回顾错题'],
      'weeklyPlan': '本周重点巩固已学词汇，每天复习20-30分钟',
    };
  }

  /// 获取默认复习计划
  Map<String, dynamic> _getDefaultPlan(int totalCards) {
    return {
      'priority': ['先复习薄弱词汇', '再复习一般词汇', '最后复习熟悉词汇'],
      'timeAllocation': {
        'weak': '15',
        'medium': '10',
        'strong': '5',
      },
      'methods': ['看词回忆释义', '默写单词', '造句应用'],
      'goal': '今日目标：完成$totalCards个单词的复习',
    };
  }

  /// 构建批量请求的prompt
  String _buildBatchPrompt(List<WordMemoryCard> cards) {
    final wordsInfo = cards.map((c) => '${c.word}（${c.meaning}）').join('、');
    
    return '''
请为以下英语单词批量生成记忆技巧：

单词列表：$wordsInfo

对每个单词，提供：
1. 联想记忆方法
2. 记忆口诀（10字内）

以JSON数组格式返回，每个元素包含word、association、mnemonic字段。
''';
  }

  /// 解析批量响应
  Map<String, Map<String, dynamic>> _parseBatchResponse(
    String response,
    List<WordMemoryCard> cards,
  ) {
    final results = <String, Map<String, dynamic>>{};
    
    try {
      final jsonMatch = RegExp(r'\[.*\]', dotAll: true).firstMatch(response);
      if (jsonMatch != null) {
        final jsonStr = jsonMatch.group(0)!;
        final List<dynamic> dataList = jsonDecode(jsonStr);
        
        for (int i = 0; i < cards.length && i < dataList.length; i++) {
          final data = dataList[i] as Map<String, dynamic>;
          results[cards[i].id] = {
            'rootAnalysis': null,
            'association': data['association'] ?? '',
            'mnemonic': data['mnemonic'] ?? '',
            'relatedWords': <String>[],
          };
        }
      }
    } catch (e) {
      debugPrint('❌ 解析批量响应失败: $e');
    }
    
    // 为未成功解析的卡片添加默认值
    for (final card in cards) {
      if (!results.containsKey(card.id)) {
        results[card.id] = _getDefaultMemoryTechnique(card.word, card.meaning);
      }
    }
    
    return results;
  }
}








