import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/vocabulary_database.dart';
import '../../domain/entities/lesson_entity.dart';
import '../../domain/entities/word_entity.dart';
import '../storage/local_storage_service.dart';

/// 词库生成服务
/// 负责：
/// - 自动扫描所有课程
/// - 提取所有词汇（去重）
/// - 导出为JSON文件
/// - 版本管理（支持增量更新）
/// - 监听课程变化（自动触发更新）
class VocabularyDatabaseService {
  static const String _prefsKeyVersion = 'vocab_db_version';
  static const String _prefsKeyMetadata = 'vocab_db_metadata';
  static const String _dbFileName = 'vocabulary_database.json';

  LocalStorageService get _storage => LocalStorageService.instance;

  /// 生成完整词库
  /// 扫描所有课程，提取词汇，创建词库
  Future<VocabularyDatabase> generateDatabase({
    void Function(String)? onProgress,
  }) async {
    try {
      onProgress?.call('正在加载课程列表...');

      // 1. 获取所有课程
      final lessons = await _storage.getLessons();
      if (lessons.isEmpty) {
        throw Exception('没有找到任何课程');
      }

      onProgress?.call('找到 ${lessons.length} 个课程，开始提取词汇...');

      // 2. 提取所有词汇
      final wordsMap = <String, WordEntry>{};
      final processedLessons = <int>{};

      for (int i = 0; i < lessons.length; i++) {
        final lesson = lessons[i];
        processedLessons.add(lesson.lesson);

        onProgress?.call(
          '正在处理课程 ${lesson.lesson}: ${lesson.title} '
          '(${i + 1}/${lessons.length})',
        );

        // 提取课程中的词汇
        await _extractVocabularyFromLesson(lesson, wordsMap);
      }

      onProgress?.call('词汇提取完成，共 ${wordsMap.length} 个单词');

      // 3. 创建词库
      final database = VocabularyDatabase.create(
        words: wordsMap,
        processedLessons: processedLessons,
      );

      // 4. 保存词库
      await _saveDatabase(database);
      await _saveMetadata(database);

      onProgress?.call('词库生成完成！');

      return database;
    } catch (e) {
      debugPrint('生成词库失败: $e');
      rethrow;
    }
  }

  /// 增量更新词库
  /// 只处理新添加的课程
  Future<VocabularyDatabase> updateDatabase({
    VocabularyDatabase? currentDatabase,
    void Function(String)? onProgress,
  }) async {
    try {
      // 1. 加载当前词库（如果没有提供）
      currentDatabase ??= await loadDatabase();
      
      if (currentDatabase == null) {
        throw Exception('当前词库不存在，请先生成词库');
      }

      onProgress?.call('正在检查新课程...');

      // 2. 获取所有课程
      final allLessons = await _storage.getLessons();

      // 3. 找出新课程
      final newLessons = allLessons.where(
        (lesson) => !currentDatabase!.processedLessons.contains(lesson.lesson),
      ).toList();

      if (newLessons.isEmpty) {
        onProgress?.call('没有新课程，词库已是最新');
        return currentDatabase;
      }

      onProgress?.call('发现 ${newLessons.length} 个新课程');

      // 4. 复制现有词汇
      final updatedWordsMap = Map<String, WordEntry>.from(currentDatabase.words);
      final updatedLessons = Set<int>.from(currentDatabase.processedLessons);

      // 5. 处理新课程
      for (int i = 0; i < newLessons.length; i++) {
        final lesson = newLessons[i];
        updatedLessons.add(lesson.lesson);

        onProgress?.call(
          '正在处理新课程 ${lesson.lesson}: ${lesson.title} '
          '(${i + 1}/${newLessons.length})',
        );

        await _extractVocabularyFromLesson(lesson, updatedWordsMap);
      }

      onProgress?.call('新词汇提取完成');

      // 6. 创建更新后的词库
      final updatedDatabase = VocabularyDatabase.create(
        words: updatedWordsMap,
        processedLessons: updatedLessons,
      ).copyWith(
        testStats: currentDatabase.testStats, // 保留测试统计
      );

      // 7. 保存更新后的词库
      await _saveDatabase(updatedDatabase);
      await _saveMetadata(updatedDatabase);

      onProgress?.call(
        '词库更新完成！新增 ${updatedWordsMap.length - currentDatabase.words.length} 个单词',
      );

      return updatedDatabase;
    } catch (e) {
      debugPrint('更新词库失败: $e');
      rethrow;
    }
  }

  /// 从课程中提取词汇
  Future<void> _extractVocabularyFromLesson(
    LessonEntity lesson,
    Map<String, WordEntry> wordsMap,
  ) async {
    // 合并 words 和 vocabulary 两个字段的词汇
    final allWords = <WordEntity>[
      ...lesson.words,
      ...lesson.vocabulary,
    ];

    debugPrint(
      '课程 ${lesson.lesson}: ${lesson.title} '
      '- words字段: ${lesson.words.length} 词, '
      'vocabulary字段: ${lesson.vocabulary.length} 词, '
      '合并后: ${allWords.length} 词',
    );

    if (allWords.isEmpty) {
      debugPrint('⚠️ 课程 ${lesson.lesson} 没有单词数据！');
      return;
    }

    // 处理所有词汇
    for (final wordEntity in allWords) {
      final word = wordEntity.word.trim().toLowerCase();
      final meaning = wordEntity.meaning;

      if (word.isEmpty) {
        debugPrint('⚠️ 发现空单词，跳过');
        continue;
      }

      // 如果单词已存在，添加课程号；否则创建新条目
      if (wordsMap.containsKey(word)) {
        final existing = wordsMap[word]!;
        if (!existing.lessonNumbers.contains(lesson.lesson)) {
          wordsMap[word] = existing.copyWith(
            lessonNumbers: [...existing.lessonNumbers, lesson.lesson],
          );
        }
        // 如果现有条目没有例句，且新的有例句，则添加
        if (existing.exampleSentence == null &&
            wordEntity.examples.isNotEmpty) {
          wordsMap[word] = existing.copyWith(
            exampleSentence: wordEntity.examples.first,
          );
        }
      } else {
        wordsMap[word] = WordEntry(
          word: word,
          meaning: meaning,
          lessonNumbers: [lesson.lesson],
          pronunciation: wordEntity.pronunciation.isNotEmpty
              ? wordEntity.pronunciation
              : null,
          exampleSentence: wordEntity.examples.isNotEmpty
              ? wordEntity.examples.first
              : null,
          // 初始难度设为中级，等待AI分析
          difficulty: DifficultyLevel.intermediate,
        );
      }
    }

    debugPrint(
      '✅ 课程 ${lesson.lesson} 处理完成，'
      '当前总词汇数: ${wordsMap.length}',
    );
  }

  /// 导出词库到JSON文件
  Future<String> exportToJson(VocabularyDatabase database) async {
    try {
      final file = await _getDatabaseFile();
      final jsonString = database.toJsonString();
      await file.writeAsString(jsonString);
      return file.path;
    } catch (e) {
      debugPrint('导出词库失败: $e');
      rethrow;
    }
  }

  /// 公共保存方法
  Future<void> saveDatabase(VocabularyDatabase database) async {
    await _saveDatabase(database);
    await _saveMetadata(database);
  }

  /// 从JSON文件导入词库
  Future<VocabularyDatabase> importFromJson(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        throw Exception('文件不存在: $filePath');
      }

      final jsonString = await file.readAsString();
      final database = VocabularyDatabase.fromJsonString(jsonString);

      // 保存到本地
      await _saveDatabase(database);
      await _saveMetadata(database);

      return database;
    } catch (e) {
      debugPrint('导入词库失败: $e');
      rethrow;
    }
  }

  /// 加载词库
  Future<VocabularyDatabase?> loadDatabase() async {
    try {
      final file = await _getDatabaseFile();
      if (!await file.exists()) {
        return null;
      }

      final jsonString = await file.readAsString();
      return VocabularyDatabase.fromJsonString(jsonString);
    } catch (e) {
      debugPrint('加载词库失败: $e');
      return null;
    }
  }

  /// 保存词库
  Future<void> _saveDatabase(VocabularyDatabase database) async {
    try {
      final file = await _getDatabaseFile();
      final jsonString = database.toJsonString();
      await file.writeAsString(jsonString);
      debugPrint('词库已保存: ${file.path}');
    } catch (e) {
      debugPrint('保存词库失败: $e');
      rethrow;
    }
  }

  /// 保存元数据到SharedPreferences
  Future<void> _saveMetadata(VocabularyDatabase database) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKeyVersion, database.version);
    await prefs.setString(
      _prefsKeyMetadata,
      jsonEncode({
        'version': database.version,
        'generatedAt': database.generatedAt.toIso8601String(),
        'totalWords': database.totalWords,
        'totalLessons': database.totalLessons,
      }),
    );
  }

  /// 获取词库元数据
  Future<Map<String, dynamic>?> getMetadata() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final metadataString = prefs.getString(_prefsKeyMetadata);
      if (metadataString == null) return null;

      return jsonDecode(metadataString) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('获取元数据失败: $e');
      return null;
    }
  }

  /// 获取当前词库版本
  Future<String?> getCurrentVersion() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefsKeyVersion);
  }

  /// 检查是否需要更新
  /// 如果有新课程，返回true
  Future<bool> needsUpdate() async {
    try {
      final database = await loadDatabase();
      if (database == null) return true;

      final allLessons = await _storage.getLessons();
      final newLessons = allLessons.where(
        (lesson) => !database.processedLessons.contains(lesson.lesson),
      ).toList();

      return newLessons.isNotEmpty;
    } catch (e) {
      debugPrint('检查更新失败: $e');
      return false;
    }
  }

  /// 获取数据库文件
  Future<File> _getDatabaseFile() async {
    final directory = await getApplicationDocumentsDirectory();
    final dbDirectory = Directory('${directory.path}/vocabulary');
    
    if (!await dbDirectory.exists()) {
      await dbDirectory.create(recursive: true);
    }

    return File('${dbDirectory.path}/$_dbFileName');
  }

  /// 删除词库
  Future<void> deleteDatabase() async {
    try {
      final file = await _getDatabaseFile();
      if (await file.exists()) {
        await file.delete();
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKeyVersion);
      await prefs.remove(_prefsKeyMetadata);

      debugPrint('词库已删除');
    } catch (e) {
      debugPrint('删除词库失败: $e');
      rethrow;
    }
  }

  /// 获取词库统计信息
  Future<Map<String, dynamic>> getStatistics() async {
    try {
      final database = await loadDatabase();
      if (database == null) {
        return {
          'exists': false,
          'totalWords': 0,
          'totalLessons': 0,
        };
      }

      return {
        'exists': true,
        'version': database.version,
        'generatedAt': database.generatedAt.toIso8601String(),
        'totalWords': database.totalWords,
        'totalLessons': database.totalLessons,
        'distribution': database.distribution.toJson(),
        'untestedWords': database.getUntestedWords().length,
        'weakWords': database.getWeakWords().length,
        'masteredWords': database.getMasteredWords().length,
        'needsReview': database.getWordsNeedingReview().length,
      };
    } catch (e) {
      debugPrint('获取统计信息失败: $e');
      return {
        'exists': false,
        'error': e.toString(),
      };
    }
  }

  /// 更新单词的测试结果
  Future<void> updateWordTestResult({
    required String word,
    required bool isCorrect,
  }) async {
    try {
      final database = await loadDatabase();
      if (database == null) return;

      final wordEntry = database.words[word.toLowerCase()];
      if (wordEntry == null) return;

      // 更新单词的测试结果
      final updatedEntry = wordEntry.updateTestResult(isCorrect: isCorrect);
      final updatedWords = Map<String, WordEntry>.from(database.words);
      updatedWords[word.toLowerCase()] = updatedEntry;

      // 重新计算分布
      final updatedDatabase = VocabularyDatabase.create(
        words: updatedWords,
        processedLessons: database.processedLessons,
      ).copyWith(
        testStats: database.testStats,
      );

      await _saveDatabase(updatedDatabase);
    } catch (e) {
      debugPrint('更新测试结果失败: $e');
      rethrow;
    }
  }

  /// 批量更新单词的AI分析结果
  Future<void> batchUpdateAIAnalysis(
    Map<String, Map<String, dynamic>> analysisResults,
  ) async {
    try {
      final database = await loadDatabase();
      if (database == null) return;

      final updatedWords = Map<String, WordEntry>.from(database.words);

      analysisResults.forEach((word, analysis) {
        final wordEntry = updatedWords[word.toLowerCase()];
        if (wordEntry != null) {
          updatedWords[word.toLowerCase()] = wordEntry.copyWith(
            difficulty: analysis['difficulty'] as DifficultyLevel?,
            frequencyLevel: analysis['frequencyLevel'] as String?,
            tags: analysis['tags'] as List<String>?,
            rootAnalysis: analysis['rootAnalysis'] as String?,
            syllableCount: analysis['syllableCount'] as int?,
          );
        }
      });

      final updatedDatabase = VocabularyDatabase.create(
        words: updatedWords,
        processedLessons: database.processedLessons,
      ).copyWith(
        testStats: database.testStats,
      );

      await _saveDatabase(updatedDatabase);
      await _saveMetadata(updatedDatabase);
    } catch (e) {
      debugPrint('批量更新AI分析失败: $e');
      rethrow;
    }
  }
}

