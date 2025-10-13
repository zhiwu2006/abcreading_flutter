import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../../models/lesson.dart';
import '../../models/question_feedback.dart';
import '../../models/study_report.dart';
import '../../models/weakness_analysis.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// 难度等级枚举
enum DifficultyLevel {
  easy,     // 简单：随机干扰项
  medium,   // 中等：语义相关干扰项
  hard,     // 困难：近义词/形近词
  expert,   // 专家：细微差别辨析
}

/// Gemini AI 测试生成服务
/// 
/// 负责生成智能测试题目、反馈、报告等
class GeminiTestGenerator {
  static final GeminiTestGenerator _instance = GeminiTestGenerator._internal();
  factory GeminiTestGenerator() => _instance;
  GeminiTestGenerator._internal();

  static const String _baseUrl = 'https://generativelanguage.googleapis.com/v1beta/models';
  static const String _apiKeyKey = 'gemini_api_key';
  static const String _model = 'gemini-2.5-flash'; // 默认模型：智能干扰项生成、报告等
  static const String _feedbackModel = 'gemini-2.5-flash-lite'; // 答题反馈专用模型：快速响应
  static const Duration _timeout = Duration(seconds: 30);

  /// 获取 API Key
  Future<String?> _getApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_apiKeyKey);
  }

  /// 检查是否配置了 API Key
  Future<bool> hasApiKey() async {
    final apiKey = await _getApiKey();
    return apiKey != null && apiKey.isNotEmpty;
  }

  /// 生成智能干扰项
  /// 
  /// [word] 目标单词
  /// [correctAnswer] 正确答案
  /// [allVocabulary] 所有可用词汇（用于生成相关干扰项）
  /// [difficulty] 难度等级
  /// [context] 上下文（例句）
  Future<List<String>> generateSmartDistractors({
    required String word,
    required String correctAnswer,
    required List<Vocabulary> allVocabulary,
    required DifficultyLevel difficulty,
    String? context,
  }) async {
    try {
      final apiKey = await _getApiKey();
      if (apiKey == null || apiKey.isEmpty) {
        // 降级到传统方法
        return _generateTraditionalDistractors(correctAnswer, allVocabulary);
      }

      final prompt = _buildDistractorPrompt(
        word: word,
        correctAnswer: correctAnswer,
        difficulty: difficulty,
        context: context,
      );

      final response = await _callGemini(apiKey, prompt);
      
      if (response != null) {
        final distractors = _parseDistractors(response);
        if (distractors.isNotEmpty) {
          return distractors;
        }
      }

      // 如果 AI 生成失败，降级到传统方法
      return _generateTraditionalDistractors(correctAnswer, allVocabulary);
    } catch (e) {
      debugPrint('❌ 生成智能干扰项失败: $e');
      return _generateTraditionalDistractors(correctAnswer, allVocabulary);
    }
  }

  /// 生成答题反馈
  /// 
  /// [word] 单词
  /// [correctAnswer] 正确答案
  /// [userAnswer] 用户选择的答案
  /// [isCorrect] 是否答对
  /// [context] 上下文（例句）
  Future<QuestionFeedback?> generateQuestionFeedback({
    required String word,
    required String correctAnswer,
    required String userAnswer,
    required bool isCorrect,
    String? context,
  }) async {
    try {
      final apiKey = await _getApiKey();
      if (apiKey == null || apiKey.isEmpty) {
        return null;
      }

      final prompt = _buildFeedbackPrompt(
        word: word,
        correctAnswer: correctAnswer,
        userAnswer: userAnswer,
        isCorrect: isCorrect,
        context: context,
      );

      debugPrint('🚀 使用 Flash-Lite 模型生成答题反馈（快速响应）');
      final response = await _callGemini(apiKey, prompt, model: _feedbackModel);
      
      if (response != null) {
        return _parseFeedback(response, word, correctAnswer, isCorrect);
      }

      return null;
    } catch (e) {
      debugPrint('❌ 生成答题反馈失败: $e');
      return null;
    }
  }

  /// 生成学习报告
  /// 
  /// [totalQuestions] 总题数
  /// [correctAnswers] 正确题数
  /// [wrongAnswers] 错题列表
  /// [testDuration] 测试时长
  /// [difficulty] 最终难度
  Future<StudyReport?> generateStudyReport({
    required int totalQuestions,
    required int correctAnswers,
    required List<Map<String, String>> wrongAnswers,
    required Duration testDuration,
    required DifficultyLevel difficulty,
  }) async {
    try {
      final apiKey = await _getApiKey();
      if (apiKey == null || apiKey.isEmpty) {
        return null;
      }

      final prompt = _buildReportPrompt(
        totalQuestions: totalQuestions,
        correctAnswers: correctAnswers,
        wrongAnswers: wrongAnswers,
        testDuration: testDuration,
        difficulty: difficulty,
      );

      final response = await _callGemini(apiKey, prompt);
      
      if (response != null) {
        return _parseStudyReport(
          response,
          totalQuestions,
          correctAnswers,
          testDuration,
          difficulty,
        );
      }

      return null;
    } catch (e) {
      debugPrint('❌ 生成学习报告失败: $e');
      return null;
    }
  }

  /// 分析薄弱点
  /// 
  /// [wrongWords] 错题单词列表
  /// [wrongAnswerRecords] 详细错题记录
  Future<WeaknessAnalysis?> analyzeWeakness({
    required List<String> wrongWords,
    required List<Map<String, dynamic>> wrongAnswerRecords,
  }) async {
    try {
      final apiKey = await _getApiKey();
      if (apiKey == null || apiKey.isEmpty) {
        return null;
      }

      final prompt = _buildWeaknessPrompt(
        wrongWords: wrongWords,
        wrongAnswerRecords: wrongAnswerRecords,
      );

      final response = await _callGemini(apiKey, prompt);
      
      if (response != null) {
        return _parseWeaknessAnalysis(response, wrongWords);
      }

      return null;
    } catch (e) {
      debugPrint('❌ 分析薄弱点失败: $e');
      return null;
    }
  }

  /// 生成快速配对测试总结
  /// 
  /// [words] 本次测试的所有单词
  Future<String?> generateQuickMatchSummary({
    required List<Map<String, String>> words,
  }) async {
    try {
      debugPrint('📊 [GeminiTestGenerator] 开始生成快速配对总结');
      
      final apiKey = await _getApiKey();
      if (apiKey == null || apiKey.isEmpty) {
        debugPrint('⚠️ [GeminiTestGenerator] API Key 未配置（从 SharedPreferences 读取为空）');
        return null;
      }

      debugPrint('✓ [GeminiTestGenerator] API Key 已配置');
      debugPrint('📝 [GeminiTestGenerator] 使用模型: $_feedbackModel');
      debugPrint('📦 [GeminiTestGenerator] 待分析单词数: ${words.length}');

      final prompt = _buildQuickMatchSummaryPrompt(words: words);

      debugPrint('🚀 [GeminiTestGenerator] 开始调用 Gemini API...');
      final response = await _callGemini(apiKey, prompt, model: _feedbackModel);
      
      if (response != null) {
        debugPrint('✅ [GeminiTestGenerator] API 调用成功，返回内容长度: ${response.length}');
      } else {
        debugPrint('⚠️ [GeminiTestGenerator] API 调用返回空结果');
      }
      
      return response;
    } catch (e) {
      debugPrint('❌ [GeminiTestGenerator] 生成快速配对总结失败: $e');
      return null;
    }
  }

  // ============================================================================
  // 私有方法：Prompt 构建
  // ============================================================================

  String _buildDistractorPrompt({
    required String word,
    required String correctAnswer,
    required DifficultyLevel difficulty,
    String? context,
  }) {
    final difficultyDesc = _getDifficultyDescription(difficulty);
    
    return '''
你是一位经验丰富的英语测试专家。请为以下单词生成 3 个高质量的干扰项（错误选项）。

**单词**: $word
**正确答案**: $correctAnswer
${context != null ? '**例句**: $context' : ''}
**难度**: $difficultyDesc

**要求**:
1. 生成 3 个干扰项，每个独占一行
2. 干扰项应该${_getDifficultyRequirement(difficulty)}
3. 不要包含正确答案
4. 保持简洁，只输出干扰项文本，不要编号或其他格式
5. 每行一个干扰项

输出格式示例：
选项1
选项2
选项3

请开始生成：
''';
  }

  String _getDifficultyDescription(DifficultyLevel difficulty) {
    switch (difficulty) {
      case DifficultyLevel.easy:
        return '简单（随机相关词汇）';
      case DifficultyLevel.medium:
        return '中等（语义相关词汇）';
      case DifficultyLevel.hard:
        return '困难（近义词或形近词）';
      case DifficultyLevel.expert:
        return '专家（细微差别辨析）';
    }
  }

  String _getDifficultyRequirement(DifficultyLevel difficulty) {
    switch (difficulty) {
      case DifficultyLevel.easy:
        return '与主题相关，但明显不同';
      case DifficultyLevel.medium:
        return '在意义上相近，但有明确区别';
      case DifficultyLevel.hard:
        return '是近义词或拼写相似的词，需要仔细辨别';
      case DifficultyLevel.expert:
        return '只有细微差别，需要深入理解才能区分';
    }
  }

  String _buildFeedbackPrompt({
    required String word,
    required String correctAnswer,
    required String userAnswer,
    required bool isCorrect,
    String? context,
  }) {
    if (isCorrect) {
      return '''
学生答对了！请生成简短的鼓励和补充说明。

**单词**: $word
**正确答案**: $correctAnswer
${context != null ? '**例句**: $context' : ''}

**要求**:
1. 一句鼓励的话（20字以内）
2. 补充1-2个该词的实用例句
3. 提供1个记忆技巧或用法提示

请用简洁、友好的语气回答。
''';
    } else {
      return '''
学生答错了，请提供详细的解析和指导。

**单词**: $word
**正确答案**: $correctAnswer
**错误答案**: $userAnswer
${context != null ? '**例句**: $context' : ''}

**要求**:
1. 解释为什么正确答案是对的（50字以内）
2. 分析错误答案的问题（30字以内）
3. 提供2-3个实用例句
4. 给出1个记忆技巧

请用耐心、鼓励的语气，帮助学生理解错误并掌握正确用法。
''';
    }
  }

  String _buildReportPrompt({
    required int totalQuestions,
    required int correctAnswers,
    required List<Map<String, String>> wrongAnswers,
    required Duration testDuration,
    required DifficultyLevel difficulty,
  }) {
    final accuracy = (correctAnswers / totalQuestions * 100).toStringAsFixed(1);
    final wrongCount = totalQuestions - correctAnswers;
    
    String wrongWordsStr = '';
    if (wrongAnswers.isNotEmpty) {
      wrongWordsStr = wrongAnswers
          .map((w) => '${w['word']} (你选了: ${w['userAnswer']}, 正确是: ${w['correctAnswer']})')
          .join('\n');
    }

    return '''
请为这次英语单词测试生成一份详细的学习报告。

**测试数据**:
- 总题数: $totalQuestions
- 答对: $correctAnswers 题
- 答错: $wrongCount 题
- 正确率: $accuracy%
- 用时: ${testDuration.inMinutes} 分 ${testDuration.inSeconds % 60} 秒
- 最终难度: ${_getDifficultyDescription(difficulty)}

${wrongCount > 0 ? '**错题列表**:\n$wrongWordsStr' : ''}

**请生成以下内容**（用中文，友好鼓励的语气）:

1. **总体评价** (50字): 对本次测试表现的总结性评价
2. **学习亮点** (列出2-3条，每条15字): 做得好的地方
3. **改进建议** (列出3-5条，每条20字): 具体可行的改进方法
4. **下一步计划** (30字): 后续学习建议

**格式要求**:
- 使用清晰的段落分隔
- 用数字序号标记列表项
- 语言要鼓励但客观
- 避免空泛的赞美，给出具体建议

请开始生成报告：
''';
  }

  String _buildWeaknessPrompt({
    required List<String> wrongWords,
    required List<Map<String, dynamic>> wrongAnswerRecords,
  }) {
    String recordsStr = wrongAnswerRecords
        .map((r) => '${r['word']} - 错误 ${r['count']} 次')
        .join('\n');

    return '''
请分析学生的薄弱环节，并提供针对性的学习建议。

**错题统计**:
$recordsStr

**请分析以下内容**:
1. 识别最薄弱的3-5个单词
2. 分析可能的共性问题（词性混淆？拼写相似？语义相近？）
3. 提供3条针对性的学习建议

请用简洁、专业的语言回答。
''';
  }

  String _buildQuickMatchSummaryPrompt({
    required List<Map<String, String>> words,
  }) {
    String wordsStr = words
        .map((w) => '${w['word']} - ${w['meaning']}')
        .join('\n');

    return '''
你是一位经验丰富的英语教学专家。学生刚完成了一次快速配对练习，成功配对了以下单词和释义：

$wordsStr

请提供简洁、实用的学习分析和建议，包括：

1. **词汇特点分析**（30-50字）
   - 这些单词的共同特点或主题
   - 词汇难度水平

2. **学习建议**（3-4条，每条15-25字）
   - 记忆技巧或方法
   - 应用场景建议
   - 进一步学习方向

3. **鼓励总结**（20-30字）
   - 肯定学习成果
   - 激励继续学习

请用友好、专业的语气，保持简洁明了。使用 Markdown 格式，适当使用 emoji 增强可读性。
''';
  }

  // ============================================================================
  // 私有方法：API 调用
  // ============================================================================

  Future<String?> _callGemini(String apiKey, String prompt, {String? model}) async {
    try {
      final modelToUse = model ?? _model;
      final url = Uri.parse('$_baseUrl/$modelToUse:generateContent?key=$apiKey');
      
      debugPrint('🌐 [_callGemini] 请求 URL: $_baseUrl/$modelToUse:generateContent');
      debugPrint('📤 [_callGemini] Prompt 长度: ${prompt.length} 字符');
      
      final response = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {
                  'parts': [
                    {'text': prompt}
                  ]
                }
              ],
              'generationConfig': {
                'temperature': 0.7,
                'maxOutputTokens': 1000,
              }
            }),
          )
          .timeout(_timeout);

      debugPrint('📥 [_callGemini] 响应状态码: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final text = data['candidates']?[0]?['content']?['parts']?[0]?['text'];
        
        if (text != null) {
          debugPrint('✅ [_callGemini] 成功获取响应，内容长度: ${text.length}');
        } else {
          debugPrint('⚠️ [_callGemini] 响应数据格式异常，无法提取文本');
          debugPrint('响应体: ${response.body.substring(0, response.body.length > 200 ? 200 : response.body.length)}...');
        }
        
        return text;
      } else {
        debugPrint('❌ [_callGemini] API 错误 - 状态码: ${response.statusCode}');
        debugPrint('错误响应: ${response.body}');
        return null;
      }
    } on TimeoutException catch (e) {
      debugPrint('⏱️ [_callGemini] 请求超时: $e');
      return null;
    } catch (e) {
      debugPrint('❌ [_callGemini] 调用失败: $e');
      return null;
    }
  }

  // ============================================================================
  // 私有方法：响应解析
  // ============================================================================

  List<String> _parseDistractors(String response) {
    final lines = response.split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    
    // 移除可能的编号
    final distractors = lines.map((line) {
      return line.replaceFirst(RegExp(r'^\d+\.\s*'), '')
                 .replaceFirst(RegExp(r'^[A-D]\)\s*'), '');
    }).toList();

    return distractors.take(3).toList();
  }

  QuestionFeedback _parseFeedback(
    String response,
    String word,
    String correctAnswer,
    bool isCorrect,
  ) {
    return QuestionFeedback(
      word: word,
      correctAnswer: correctAnswer,
      explanation: response,
      isCorrect: isCorrect,
      generatedAt: DateTime.now(),
    );
  }

  StudyReport _parseStudyReport(
    String response,
    int totalQuestions,
    int correctAnswers,
    Duration testDuration,
    DifficultyLevel difficulty,
  ) {
    // 简单解析，将整个响应作为摘要
    // 可以后续优化为更精细的解析
    final sections = response.split('\n\n');
    
    return StudyReport(
      totalQuestions: totalQuestions,
      correctAnswers: correctAnswers,
      testDuration: testDuration,
      finalDifficulty: difficulty,
      summary: sections.isNotEmpty ? sections[0] : response,
      strengths: _extractListItems(response, '亮点'),
      improvements: _extractListItems(response, '改进'),
      nextSteps: _extractSection(response, '下一步') ?? '继续练习，巩固所学',
      generatedAt: DateTime.now(),
    );
  }

  WeaknessAnalysis _parseWeaknessAnalysis(
    String response,
    List<String> wrongWords,
  ) {
    return WeaknessAnalysis(
      weakWords: wrongWords.take(5).toList(),
      categoryWeakness: {},
      aiAnalysis: response,
      recommendations: [],
      generatedAt: DateTime.now(),
    );
  }

  List<String> _extractListItems(String text, String keyword) {
    final lines = text.split('\n');
    final items = <String>[];
    
    bool inSection = false;
    for (final line in lines) {
      if (line.contains(keyword)) {
        inSection = true;
        continue;
      }
      
      if (inSection) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) {
          break;
        }
        
        // 提取列表项（去除序号）
        final cleaned = trimmed
            .replaceFirst(RegExp(r'^\d+\.\s*'), '')
            .replaceFirst(RegExp(r'^[-•]\s*'), '');
        
        if (cleaned.isNotEmpty) {
          items.add(cleaned);
        }
      }
    }
    
    return items;
  }

  String? _extractSection(String text, String keyword) {
    final lines = text.split('\n');
    
    for (int i = 0; i < lines.length; i++) {
      if (lines[i].contains(keyword)) {
        if (i + 1 < lines.length) {
          return lines[i + 1].trim();
        }
      }
    }
    
    return null;
  }

  // ============================================================================
  // 私有方法：传统干扰项生成（降级方案）
  // ============================================================================

  List<String> _generateTraditionalDistractors(
    String correctAnswer,
    List<Vocabulary> allVocabulary,
  ) {
    final distractors = <String>[];
    final otherVocabs = allVocabulary.where((v) {
      final meaning = _extractChineseMeaning(v.meaning);
      return meaning != correctAnswer;
    }).toList();

    otherVocabs.shuffle();

    for (final vocab in otherVocabs) {
      if (distractors.length >= 3) break;
      
      final meaning = _extractChineseMeaning(vocab.meaning);
      if (!distractors.contains(meaning)) {
        distractors.add(meaning);
      }
    }

    // 补齐到3个
    while (distractors.length < 3) {
      distractors.add('选项${distractors.length + 1}');
    }

    return distractors;
  }

  String _extractChineseMeaning(String meaning) {
    if (meaning.contains('|')) {
      return meaning.split('|').last.trim();
    }
    return meaning;
  }
}

