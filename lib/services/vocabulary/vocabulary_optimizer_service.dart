import 'package:flutter/foundation.dart';

import '../../models/vocabulary_database.dart';
import 'vocabulary_database_service.dart';
import 'gemini_vocabulary_analyzer.dart';

/// 智能词库优化服务
/// 负责：
/// - 分析测试数据
/// - 识别难度偏差（AI评估 vs 实际表现）
/// - 重新分类词汇
/// - 生成学习建议
/// - 调整词库优先级
class VocabularyOptimizerService {
  final VocabularyDatabaseService _databaseService =
      VocabularyDatabaseService();
  final GeminiVocabularyAnalyzer _analyzer = GeminiVocabularyAnalyzer();

  /// 优化词库
  /// 基于测试数据重新评估单词难度
  Future<VocabularyDatabase?> optimizeDatabase({
    void Function(String)? onProgress,
  }) async {
    try {
      onProgress?.call('加载词库数据...');

      // 1. 加载当前词库
      final database = await _databaseService.loadDatabase();
      if (database == null) {
        throw Exception('词库不存在');
      }

      onProgress?.call('分析测试数据...');

      // 2. 找出需要重新评估的单词
      final wordsToReanalyze = _identifyWordsNeedingReanalysis(database);

      if (wordsToReanalyze.isEmpty) {
        onProgress?.call('词库已是最优状态');
        return database;
      }

      onProgress?.call('发现 ${wordsToReanalyze.length} 个单词需要重新评估');

      // 3. 重新分析这些单词
      final adjustments = <String, Map<String, dynamic>>{};

      for (int i = 0; i < wordsToReanalyze.length; i++) {
        final wordEntry = wordsToReanalyze[i];

        onProgress?.call(
          '重新分析单词 ${i + 1}/${wordsToReanalyze.length}: ${wordEntry.word}',
        );

        final analysis = await _analyzer.reanalyzeWord(
          word: wordEntry.word,
          currentDifficulty: wordEntry.difficulty.toString().split('.').last,
          userAccuracy: wordEntry.userAccuracy ?? 0,
          testCount: wordEntry.testCount,
        );

        if (analysis != null) {
          adjustments[wordEntry.word] = analysis;
        }

        // 避免API限流
        if (i < wordsToReanalyze.length - 1) {
          await Future.delayed(const Duration(milliseconds: 500));
        }
      }

      onProgress?.call('应用优化结果...');

      // 4. 应用调整
      final optimizedDatabase = _applyAdjustments(database, adjustments);

      // 5. 保存优化后的词库
      await _databaseService.exportToJson(optimizedDatabase);

      onProgress?.call('词库优化完成！调整了 ${adjustments.length} 个单词');

      return optimizedDatabase;
    } catch (e) {
      debugPrint('优化词库失败: $e');
      rethrow;
    }
  }

  /// 识别需要重新分析的单词
  /// 规则：
  /// 1. AI评估为简单，但用户正确率低 (< 50%)
  /// 2. AI评估为困难，但用户正确率高 (> 85%)
  /// 3. 测试次数 >= 3（有足够的数据）
  List<WordEntry> _identifyWordsNeedingReanalysis(
    VocabularyDatabase database,
  ) {
    final needsReanalysis = <WordEntry>[];

    for (final entry in database.words.values) {
      // 需要至少3次测试才能判断
      if (entry.testCount < 3) continue;
      if (entry.userAccuracy == null) continue;

      final accuracy = entry.userAccuracy!;

      // 规则1: AI认为简单但实际困难
      if ((entry.difficulty == DifficultyLevel.elementary ||
              entry.difficulty == DifficultyLevel.intermediate) &&
          accuracy < 50.0) {
        needsReanalysis.add(entry);
        continue;
      }

      // 规则2: AI认为困难但实际简单
      if ((entry.difficulty == DifficultyLevel.advanced ||
              entry.difficulty == DifficultyLevel.proficient ||
              entry.difficulty == DifficultyLevel.expert) &&
          accuracy > 85.0) {
        needsReanalysis.add(entry);
        continue;
      }

      // 规则3: 中等难度但表现极端
      if (entry.difficulty == DifficultyLevel.intermediate) {
        if (accuracy < 40.0 || accuracy > 90.0) {
          needsReanalysis.add(entry);
        }
      }
    }

    return needsReanalysis;
  }

  /// 应用调整到词库
  VocabularyDatabase _applyAdjustments(
    VocabularyDatabase database,
    Map<String, Map<String, dynamic>> adjustments,
  ) {
    final updatedWords = Map<String, WordEntry>.from(database.words);

    adjustments.forEach((word, adjustment) {
      final wordEntry = updatedWords[word];
      if (wordEntry != null) {
        updatedWords[word] = wordEntry.copyWith(
          difficulty: adjustment['difficulty'] as DifficultyLevel?,
          needsReview: true, // 标记为需要复习
        );
      }
    });

    return VocabularyDatabase.create(
      words: updatedWords,
      processedLessons: database.processedLessons,
    ).copyWith(
      testStats: database.testStats,
    );
  }

  /// 自动调整难度（基于简单规则，无需AI）
  Future<VocabularyDatabase?> autoAdjustDifficulty() async {
    try {
      final database = await _databaseService.loadDatabase();
      if (database == null) return null;

      final updatedWords = Map<String, WordEntry>.from(database.words);
      int adjustedCount = 0;

      for (final entry in database.words.values) {
        if (entry.testCount < 3) continue;
        if (entry.userAccuracy == null) continue;

        final accuracy = entry.userAccuracy!;
        DifficultyLevel? newDifficulty;

        // 自动调整规则
        if (accuracy < 40.0) {
          // 正确率太低，提高难度
          newDifficulty = _increaseDifficulty(entry.difficulty);
        } else if (accuracy > 90.0) {
          // 正确率太高，降低难度
          newDifficulty = _decreaseDifficulty(entry.difficulty);
        }

        if (newDifficulty != null && newDifficulty != entry.difficulty) {
          updatedWords[entry.word] = entry.copyWith(
            difficulty: newDifficulty,
            needsReview: accuracy < 60.0,
          );
          adjustedCount++;
        }
      }

      if (adjustedCount == 0) {
        return database;
      }

      final optimizedDatabase = VocabularyDatabase.create(
        words: updatedWords,
        processedLessons: database.processedLessons,
      ).copyWith(
        testStats: database.testStats,
      );

      await _databaseService.exportToJson(optimizedDatabase);

      debugPrint('自动调整了 $adjustedCount 个单词的难度');

      return optimizedDatabase;
    } catch (e) {
      debugPrint('自动调整难度失败: $e');
      return null;
    }
  }

  /// 提高难度等级
  DifficultyLevel _increaseDifficulty(DifficultyLevel current) {
    switch (current) {
      case DifficultyLevel.elementary:
        return DifficultyLevel.intermediate;
      case DifficultyLevel.intermediate:
        return DifficultyLevel.advanced;
      case DifficultyLevel.advanced:
        return DifficultyLevel.proficient;
      case DifficultyLevel.proficient:
        return DifficultyLevel.expert;
      case DifficultyLevel.expert:
        return DifficultyLevel.expert; // 已是最高
    }
  }

  /// 降低难度等级
  DifficultyLevel _decreaseDifficulty(DifficultyLevel current) {
    switch (current) {
      case DifficultyLevel.elementary:
        return DifficultyLevel.elementary; // 已是最低
      case DifficultyLevel.intermediate:
        return DifficultyLevel.elementary;
      case DifficultyLevel.advanced:
        return DifficultyLevel.intermediate;
      case DifficultyLevel.proficient:
        return DifficultyLevel.advanced;
      case DifficultyLevel.expert:
        return DifficultyLevel.proficient;
    }
  }

  /// 生成优化报告
  Future<Map<String, dynamic>> generateOptimizationReport() async {
    try {
      final database = await _databaseService.loadDatabase();
      if (database == null) {
        return {
          'exists': false,
          'message': '词库不存在',
        };
      }

      final wordsToReanalyze = _identifyWordsNeedingReanalysis(database);

      // 分析偏差分布
      final difficultyMismatches = <String, List<String>>{
        'tooEasy': [],
        'tooHard': [],
      };

      for (final entry in wordsToReanalyze) {
        if (entry.userAccuracy! < 50.0) {
          difficultyMismatches['tooHard']!.add(entry.word);
        } else if (entry.userAccuracy! > 85.0) {
          difficultyMismatches['tooEasy']!.add(entry.word);
        }
      }

      return {
        'exists': true,
        'totalWords': database.totalWords,
        'testedWords': database.words.values.where(
          (e) => e.testCount > 0,
        ).length,
        'wordsNeedingReanalysis': wordsToReanalyze.length,
        'difficultyMismatches': {
          'tooEasy': difficultyMismatches['tooEasy']!.length,
          'tooHard': difficultyMismatches['tooHard']!.length,
        },
        'weakWords': database.getWeakWords().length,
        'masteredWords': database.getMasteredWords().length,
        'averageAccuracy': _calculateAverageAccuracy(database),
      };
    } catch (e) {
      debugPrint('生成优化报告失败: $e');
      return {
        'exists': false,
        'error': e.toString(),
      };
    }
  }

  /// 计算平均正确率
  double _calculateAverageAccuracy(VocabularyDatabase database) {
    final testedWords = database.words.values.where(
      (e) => e.testCount > 0 && e.userAccuracy != null,
    ).toList();

    if (testedWords.isEmpty) return 0.0;

    final totalAccuracy = testedWords.fold<double>(
      0.0,
      (sum, word) => sum + word.userAccuracy!,
    );

    return totalAccuracy / testedWords.length;
  }

  /// 获取学习建议
  Future<List<String>> getStudySuggestions() async {
    try {
      final database = await _databaseService.loadDatabase();
      if (database == null) return [];

      final suggestions = <String>[];

      // 分析薄弱领域
      final weakWords = database.getWeakWords();
      if (weakWords.isNotEmpty) {
        // 按难度分组
        final byDifficulty = <DifficultyLevel, List<WordEntry>>{};
        for (final word in weakWords) {
          byDifficulty.putIfAbsent(word.difficulty, () => []).add(word);
        }

        // 找出薄弱的难度等级
        for (final entry in byDifficulty.entries) {
          if (entry.value.length >= 3) {
            suggestions.add(
              '建议加强 ${entry.key.displayName} 难度单词的学习，'
              '当前有 ${entry.value.length} 个薄弱单词',
            );
          }
        }
      }

      // 分析掌握情况
      final masteredWords = database.getMasteredWords();
      final testedWords = database.words.values.where(
        (e) => e.testCount > 0,
      ).toList();

      if (testedWords.isNotEmpty) {
        final masteryRate = (masteredWords.length / testedWords.length) * 100;

        if (masteryRate < 30) {
          suggestions.add('当前掌握率较低 (${masteryRate.toStringAsFixed(1)}%)，'
              '建议增加复习频率');
        } else if (masteryRate > 70) {
          suggestions.add('掌握率很好 (${masteryRate.toStringAsFixed(1)}%)！'
              '可以尝试学习更高难度的单词');
        }
      }

      // 检查未测试的单词
      final untestedWords = database.getUntestedWords();
      if (untestedWords.isNotEmpty) {
        suggestions.add('还有 ${untestedWords.length} 个单词未测试，'
            '建议每天学习 10-20 个新单词');
      }

      return suggestions;
    } catch (e) {
      debugPrint('获取学习建议失败: $e');
      return [];
    }
  }
}




