import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/vocabulary_database.dart';
import '../gemini_service.dart';
import 'vocabulary_database_service.dart';

/// 学习目标
enum LearningGoal {
  fast, // 快速提升
  steady, // 稳步学习
  review, // 复习为主
  mixed, // 混合模式
}

/// 学习路径
class LearningPath {
  final String id;
  final DateTime createdAt;
  final LearningGoal goal;
  final int dailyNewWords; // 每日新词数量
  final int dailyReviewWords; // 每日复习数量
  final List<DifficultyLevel> focusLevels; // 重点难度等级
  final int estimatedDays; // 预计完成天数
  final List<Milestone> milestones; // 里程碑
  final Map<String, dynamic>? aiRecommendations; // AI推荐

  LearningPath({
    required this.id,
    required this.createdAt,
    required this.goal,
    required this.dailyNewWords,
    required this.dailyReviewWords,
    required this.focusLevels,
    required this.estimatedDays,
    required this.milestones,
    this.aiRecommendations,
  });

  factory LearningPath.fromJson(Map<String, dynamic> json) {
    return LearningPath(
      id: json['id'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      goal: LearningGoal.values[json['goal'] as int],
      dailyNewWords: json['dailyNewWords'] as int,
      dailyReviewWords: json['dailyReviewWords'] as int,
      focusLevels: (json['focusLevels'] as List<dynamic>)
          .map((e) => DifficultyLevelExtension.fromString(e as String))
          .toList(),
      estimatedDays: json['estimatedDays'] as int,
      milestones: (json['milestones'] as List<dynamic>)
          .map((e) => Milestone.fromJson(e as Map<String, dynamic>))
          .toList(),
      aiRecommendations: json['aiRecommendations'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'createdAt': createdAt.toIso8601String(),
      'goal': goal.index,
      'dailyNewWords': dailyNewWords,
      'dailyReviewWords': dailyReviewWords,
      'focusLevels': focusLevels.map((e) => e.toString().split('.').last)
          .toList(),
      'estimatedDays': estimatedDays,
      'milestones': milestones.map((e) => e.toJson()).toList(),
      'aiRecommendations': aiRecommendations,
    };
  }
}

/// 里程碑
class Milestone {
  final int wordCount; // 单词数量目标
  final String description; // 描述
  final bool isCompleted; // 是否完成
  final DateTime? completedAt; // 完成时间

  Milestone({
    required this.wordCount,
    required this.description,
    this.isCompleted = false,
    this.completedAt,
  });

  factory Milestone.fromJson(Map<String, dynamic> json) {
    return Milestone(
      wordCount: json['wordCount'] as int,
      description: json['description'] as String,
      isCompleted: json['isCompleted'] as bool? ?? false,
      completedAt: json['completedAt'] != null
          ? DateTime.parse(json['completedAt'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'wordCount': wordCount,
      'description': description,
      'isCompleted': isCompleted,
      'completedAt': completedAt?.toIso8601String(),
    };
  }
}

/// 学习路径生成器
/// 负责：
/// - 个性化学习计划生成
/// - 基于用户水平和目标
/// - AI驱动的学习建议
/// - 自适应难度调整
class LearningPathGenerator {
  final VocabularyDatabaseService _databaseService =
      VocabularyDatabaseService();
  final GeminiService _geminiService = GeminiService();

  static const String _prefsKeyCurrentPath = 'learning_path_current';

  /// 生成学习路径
  Future<LearningPath> generatePath({
    required LearningGoal goal,
    int dailyMinutes = 30, // 每日学习时间（分钟）
    bool useAI = true, // 是否使用AI生成
    void Function(String)? onProgress,
  }) async {
    try {
      onProgress?.call('分析学习数据...');

      // 1. 加载词库和分析数据
      final database = await _databaseService.loadDatabase();
      if (database == null) {
        throw Exception('词库不存在，请先生成词库');
      }

      final analysis = _analyzeUserData(database);

      onProgress?.call('生成学习计划...');

      // 2. 基于规则生成基础路径
      final basePath = _generateBasePath(
        database: database,
        goal: goal,
        dailyMinutes: dailyMinutes,
        analysis: analysis,
      );

      // 3. 如果启用AI，使用Gemini优化
      if (useAI) {
        onProgress?.call('AI正在优化学习路径...');
        final aiPath = await _enhanceWithAI(basePath, database, analysis);
        await _saveCurrentPath(aiPath);
        return aiPath;
      }

      await _saveCurrentPath(basePath);
      return basePath;
    } catch (e) {
      debugPrint('生成学习路径失败: $e');
      rethrow;
    }
  }

  /// 分析用户数据
  Map<String, dynamic> _analyzeUserData(VocabularyDatabase database) {
    final testedWords = database.words.values.where(
      (e) => e.testCount > 0,
    ).toList();

    final masteredWords = database.getMasteredWords();
    final weakWords = database.getWeakWords();
    final untestedWords = database.getUntestedWords();

    // 计算各难度的平均正确率
    final accuracyByDifficulty = <DifficultyLevel, double>{};
    for (final level in DifficultyLevel.values) {
      final levelWords = testedWords.where((e) => e.difficulty == level)
          .toList();
      if (levelWords.isNotEmpty) {
        final avgAccuracy = levelWords
            .where((e) => e.userAccuracy != null)
            .fold<double>(0, (sum, e) => sum + e.userAccuracy!) /
            levelWords.length;
        accuracyByDifficulty[level] = avgAccuracy;
      }
    }

    return {
      'totalWords': database.totalWords,
      'testedWords': testedWords.length,
      'masteredWords': masteredWords.length,
      'weakWords': weakWords.length,
      'untestedWords': untestedWords.length,
      'accuracyByDifficulty': accuracyByDifficulty,
      'averageAccuracy': testedWords.isNotEmpty
          ? testedWords.where((e) => e.userAccuracy != null)
              .fold<double>(0, (sum, e) => sum + e.userAccuracy!) /
              testedWords.length
          : 0.0,
    };
  }

  /// 生成基础路径（基于规则）
  LearningPath _generateBasePath({
    required VocabularyDatabase database,
    required LearningGoal goal,
    required int dailyMinutes,
    required Map<String, dynamic> analysis,
  }) {
    // 根据目标调整学习量
    int dailyNewWords;
    int dailyReviewWords;
    List<DifficultyLevel> focusLevels;

    switch (goal) {
      case LearningGoal.fast:
        dailyNewWords = 20;
        dailyReviewWords = 30;
        focusLevels = [
          DifficultyLevel.elementary,
          DifficultyLevel.intermediate,
        ];
        break;
      case LearningGoal.steady:
        dailyNewWords = 10;
        dailyReviewWords = 20;
        focusLevels = _determineFocusLevels(analysis);
        break;
      case LearningGoal.review:
        dailyNewWords = 5;
        dailyReviewWords = 40;
        focusLevels = _getWeakLevels(analysis);
        break;
      case LearningGoal.mixed:
        dailyNewWords = 15;
        dailyReviewWords = 25;
        focusLevels = DifficultyLevel.values;
        break;
    }

    // 根据每日时间调整
    final timeAdjustment = dailyMinutes / 30.0;
    dailyNewWords = (dailyNewWords * timeAdjustment).round();
    dailyReviewWords = (dailyReviewWords * timeAdjustment).round();

    // 计算预计天数
    final untestedWords = analysis['untestedWords'] as int;
    final estimatedDays = untestedWords > 0
        ? (untestedWords / dailyNewWords).ceil()
        : 30;

    // 生成里程碑
    final milestones = _generateMilestones(analysis['totalWords'] as int);

    return LearningPath(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      createdAt: DateTime.now(),
      goal: goal,
      dailyNewWords: dailyNewWords,
      dailyReviewWords: dailyReviewWords,
      focusLevels: focusLevels,
      estimatedDays: estimatedDays,
      milestones: milestones,
    );
  }

  /// 确定重点难度等级
  List<DifficultyLevel> _determineFocusLevels(Map<String, dynamic> analysis) {
    final accuracyByDifficulty = analysis['accuracyByDifficulty']
        as Map<DifficultyLevel, double>;

    // 如果没有测试数据，从初级开始
    if (accuracyByDifficulty.isEmpty) {
      return [DifficultyLevel.elementary, DifficultyLevel.intermediate];
    }

    // 找出掌握较好的最高难度
    DifficultyLevel currentLevel = DifficultyLevel.elementary;
    for (final level in DifficultyLevel.values) {
      if (accuracyByDifficulty.containsKey(level) &&
          accuracyByDifficulty[level]! > 70.0) {
        currentLevel = level;
      } else {
        break;
      }
    }

    // 重点学习当前级别和下一级别
    final nextLevel = _getNextLevel(currentLevel);
    return [currentLevel, if (nextLevel != null) nextLevel];
  }

  /// 获取薄弱的难度等级
  List<DifficultyLevel> _getWeakLevels(Map<String, dynamic> analysis) {
    final accuracyByDifficulty = analysis['accuracyByDifficulty']
        as Map<DifficultyLevel, double>;

    final weakLevels = <DifficultyLevel>[];
    accuracyByDifficulty.forEach((level, accuracy) {
      if (accuracy < 60.0) {
        weakLevels.add(level);
      }
    });

    return weakLevels.isNotEmpty
        ? weakLevels
        : [DifficultyLevel.intermediate];
  }

  /// 获取下一个难度等级
  DifficultyLevel? _getNextLevel(DifficultyLevel current) {
    final index = DifficultyLevel.values.indexOf(current);
    if (index < DifficultyLevel.values.length - 1) {
      return DifficultyLevel.values[index + 1];
    }
    return null;
  }

  /// 生成里程碑
  List<Milestone> _generateMilestones(int totalWords) {
    final milestones = <Milestone>[];
    final targets = [25, 50, 100, 200, 500, 1000];

    for (final target in targets) {
      if (target <= totalWords) {
        milestones.add(Milestone(
          wordCount: target,
          description: '掌握 $target 个单词',
        ));
      }
    }

    return milestones;
  }

  /// 使用AI增强学习路径
  Future<LearningPath> _enhanceWithAI(
    LearningPath basePath,
    VocabularyDatabase database,
    Map<String, dynamic> analysis,
  ) async {
    try {
      final prompt = _buildAIPrompt(basePath, database, analysis);

      final response = await _geminiService.queryText(prompt);

      final aiRecommendations = _parseAIResponse(response);

      return LearningPath(
        id: basePath.id,
        createdAt: basePath.createdAt,
        goal: basePath.goal,
        dailyNewWords: aiRecommendations['dailyNewWords'] as int? ??
            basePath.dailyNewWords,
        dailyReviewWords: aiRecommendations['dailyReviewWords'] as int? ??
            basePath.dailyReviewWords,
        focusLevels: (aiRecommendations['focusLevels'] as List<dynamic>?)
                ?.map((e) => DifficultyLevelExtension.fromString(e as String))
                .toList() ??
            basePath.focusLevels,
        estimatedDays: aiRecommendations['estimatedDays'] as int? ??
            basePath.estimatedDays,
        milestones: basePath.milestones,
        aiRecommendations: aiRecommendations,
      );
    } catch (e) {
      debugPrint('AI增强失败: $e, 使用基础路径');
      return basePath;
    }
  }

  /// 构建AI Prompt
  String _buildAIPrompt(
    LearningPath basePath,
    VocabularyDatabase database,
    Map<String, dynamic> analysis,
  ) {
    return '''
请为用户生成个性化英语单词学习计划。

用户数据：
- 总词汇量：${analysis['totalWords']}
- 已测试：${analysis['testedWords']}
- 已掌握：${analysis['masteredWords']}（正确率 > 80%）
- 薄弱词汇：${analysis['weakWords']}（正确率 < 50%）
- 未测试：${analysis['untestedWords']}
- 平均正确率：${(analysis['averageAccuracy'] as double).toStringAsFixed(1)}%

学习目标：${basePath.goal}
当前计划：
- 每日新词：${basePath.dailyNewWords}
- 每日复习：${basePath.dailyReviewWords}
- 预计天数：${basePath.estimatedDays}

请基于以上数据优化学习计划，并以JSON格式返回：
{
  "dailyNewWords": 推荐的每日新词数量,
  "dailyReviewWords": 推荐的每日复习数量,
  "focusLevels": ["重点难度等级1", "重点难度等级2"],
  "estimatedDays": 预计完成天数,
  "learningStrategy": "学习策略说明",
  "tips": ["学习建议1", "学习建议2", ...],
  "weeklyPlan": {
    "week1": "第一周学习重点",
    "week2": "第二周学习重点",
    "week3": "第三周学习重点",
    "week4": "第四周学习重点"
  }
}

注意：
1. focusLevels 只能是: elementary, intermediate, advanced, proficient, expert
2. 考虑用户当前水平，不要过于激进或保守
3. 提供具体可行的学习建议
''';
  }

  /// 解析AI响应
  Map<String, dynamic> _parseAIResponse(String response) {
    try {
      String jsonStr = response.trim();

      // 移除markdown代码块标记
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

      return jsonDecode(jsonStr) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('解析AI响应失败: $e\n响应: $response');
      return {};
    }
  }

  /// 保存当前路径
  Future<void> _saveCurrentPath(LearningPath path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKeyCurrentPath, jsonEncode(path.toJson()));
  }

  /// 加载当前路径
  Future<LearningPath?> loadCurrentPath() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pathJson = prefs.getString(_prefsKeyCurrentPath);
      if (pathJson == null) return null;

      return LearningPath.fromJson(jsonDecode(pathJson) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('加载学习路径失败: $e');
      return null;
    }
  }

  /// 获取今日学习任务
  Future<Map<String, List<WordEntry>>> getTodayTasks() async {
    try {
      final database = await _databaseService.loadDatabase();
      final path = await loadCurrentPath();

      if (database == null || path == null) {
        return {'new': [], 'review': []};
      }

      // 获取新词（未测试的）
      final untestedWords = database.getUntestedWords();
      final newWords = untestedWords
          .where((w) => path.focusLevels.contains(w.difficulty))
          .take(path.dailyNewWords)
          .toList();

      // 获取复习词（需要复习的 + 薄弱的）
      final reviewWords = [
        ...database.getWordsNeedingReview(),
        ...database.getWeakWords(),
      ].take(path.dailyReviewWords).toList();

      return {
        'new': newWords,
        'review': reviewWords,
      };
    } catch (e) {
      debugPrint('获取今日任务失败: $e');
      return {'new': [], 'review': []};
    }
  }
}

