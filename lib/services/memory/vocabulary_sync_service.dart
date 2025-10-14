import 'package:flutter/foundation.dart';
import '../vocabulary/vocabulary_database_service.dart';
import 'memory_card_service.dart';
import 'sync_state_service.dart';
import 'familiarity_test_service.dart';

/// 智能词库同步服务
/// 
/// 负责将智能词库的单词同步到记忆系统
class VocabularySyncService {
  static final VocabularySyncService _instance = VocabularySyncService._internal();
  factory VocabularySyncService() => _instance;
  VocabularySyncService._internal();

  final _vocabService = VocabularyDatabaseService();
  final _cardService = MemoryCardService();
  final _syncStateService = SyncStateService();

  /// 同步智能词库到记忆系统
  /// 
  /// [forceUpdate] 是否强制更新已存在的单词
  /// [onProgress] 进度回调
  /// 
  /// 返回同步的单词数量
  Future<int> syncVocabularyToMemory({
    bool forceUpdate = false,
    void Function(String)? onProgress,
  }) async {
    try {
      onProgress?.call('正在加载智能词库...');
      
      // 1. 加载智能词库
      final vocabDatabase = await _vocabService.loadDatabase();
      if (vocabDatabase == null) {
        debugPrint('⚠️ 智能词库不存在，跳过同步');
        onProgress?.call('智能词库不存在');
        return 0;
      }

      onProgress?.call('智能词库加载成功，开始同步...');
      debugPrint('📚 智能词库: ${vocabDatabase.totalWords} 个单词');

      // 2. 获取现有记忆卡片
      final existingCards = await _cardService.getAllCards();
      final existingWords = {for (var card in existingCards) card.word};
      
      debugPrint('💾 现有记忆卡片: ${existingCards.length} 张');

      // 3. 批量导入新单词
      int syncedCount = 0;
      int skippedCount = 0;
      int updatedCount = 0;
      final totalWords = vocabDatabase.words.length;

      for (var i = 0; i < totalWords; i++) {
        final entry = vocabDatabase.words.values.elementAt(i);
        
        // 进度更新（每10个单词更新一次）
        if (i % 10 == 0) {
          onProgress?.call('同步中... (${i + 1}/$totalWords)');
        }

        try {
          if (existingWords.contains(entry.word)) {
            if (forceUpdate) {
              // 强制更新模式：更新现有卡片的分类信息
              final existingCard = existingCards.firstWhere(
                (c) => c.word == entry.word,
              );
              
              final updatedCard = existingCard.copyWith(
                meaning: entry.meaning,
                pronunciation: entry.pronunciation,
                exampleSentence: entry.exampleSentence,
                // 注意：保留原有的学习进度和复习数据
              );
              
              await _cardService.updateCard(updatedCard);
              updatedCount++;
            } else {
              // 跳过已存在的单词
              skippedCount++;
            }
          } else {
            // 创建新卡片（带分类信息）
            final newCard = await _cardService.createCard(
              word: entry.word,
              meaning: entry.meaning,
              pronunciation: entry.pronunciation,
              exampleSentence: entry.exampleSentence,
              lessonNumber: entry.lessonNumbers.isNotEmpty 
                  ? entry.lessonNumbers.first 
                  : 0,
              lessonTitle: '智能词库',
            );
            
            // 更新卡片以添加分类信息
            final cardWithClassification = newCard.copyWith(
              partOfSpeech: entry.partOfSpeech,
              themes: entry.themes,
              difficulty: entry.difficulty,
            );
            
            await _cardService.updateCard(cardWithClassification);
            syncedCount++;
          }
        } catch (e) {
          debugPrint('⚠️ 同步单词 "${entry.word}" 失败: $e');
        }
      }

      // 4. 记录同步状态（记录词库的总单词数，不是新增数）
      await _syncStateService.recordSuccessfulSync(
        count: vocabDatabase.totalWords,  // ✅ 修复：记录词库总数
        version: vocabDatabase.version,
      );

      // 5. 总结
      onProgress?.call('同步完成！');
      debugPrint('✅ 同步完成:');
      debugPrint('   - 新增: $syncedCount');
      debugPrint('   - 更新: $updatedCount');
      debugPrint('   - 跳过: $skippedCount');
      debugPrint('   - 总计: ${syncedCount + updatedCount + skippedCount}');
      debugPrint('   - 记录词库总数: ${vocabDatabase.totalWords}');

      return syncedCount;
    } catch (e) {
      debugPrint('❌ 同步失败: $e');
      onProgress?.call('同步失败: $e');
      rethrow;
    }
  }

  /// 检查是否需要同步
  Future<bool> shouldSync() async {
    try {
      // 1. 检查同步状态
      final needsResync = await _syncStateService.needsResync();
      if (needsResync) {
        debugPrint('📌 需要同步：首次同步或标记需要重新同步');
        return true;
      }

      // 2. 检查词库版本是否变化
      final vocabDatabase = await _vocabService.loadDatabase();
      if (vocabDatabase == null) {
        debugPrint('📌 无需同步：智能词库不存在');
        return false;
      }

      final lastVersion = await _syncStateService.getVocabVersion();
      if (lastVersion != vocabDatabase.version) {
        debugPrint('📌 需要同步：词库版本变化 ($lastVersion -> ${vocabDatabase.version})');
        return true;
      }

      // 3. 检查单词数量是否变化
      final lastCount = await _syncStateService.getSyncedCount();
      
      // ✅ 修复旧数据：如果记录的数量明显小于词库总数，自动更新记录
      if (lastCount > 0 && lastCount < vocabDatabase.totalWords * 0.8) {
        debugPrint('⚠️ 检测到旧的同步记录 ($lastCount)，自动更新为词库总数 (${vocabDatabase.totalWords})');
        await _syncStateService.recordSuccessfulSync(
          count: vocabDatabase.totalWords,
          version: vocabDatabase.version,
        );
        return false; // 已自动修复，无需再同步
      }
      
      if (lastCount != vocabDatabase.totalWords) {
        debugPrint('📌 需要同步：单词数量变化 ($lastCount -> ${vocabDatabase.totalWords})');
        return true;
      }

      debugPrint('✅ 无需同步：已是最新状态');
      return false;
    } catch (e) {
      debugPrint('❌ 检查同步状态失败: $e');
      return true; // 出错时默认需要同步
    }
  }

  /// 获取同步信息
  Future<Map<String, dynamic>> getSyncInfo() async {
    try {
      final syncSummary = await _syncStateService.getSyncSummary();
      final vocabDatabase = await _vocabService.loadDatabase();
      final shouldSyncNow = await shouldSync();

      return {
        ...syncSummary,
        'vocabExists': vocabDatabase != null,
        'vocabTotalWords': vocabDatabase?.totalWords ?? 0,
        'shouldSync': shouldSyncNow,
      };
    } catch (e) {
      debugPrint('❌ 获取同步信息失败: $e');
      return {
        'hasSynced': false,
        'vocabExists': false,
        'shouldSync': false,
      };
    }
  }

  /// 标记需要重新同步
  Future<void> markNeedsResync() async {
    await _syncStateService.setNeedsResync(true);
    debugPrint('📌 已标记需要重新同步');
  }

  /// 清除同步数据
  Future<void> clearSyncData() async {
    await _syncStateService.clearSyncState();
    debugPrint('🗑️ 同步数据已清除');
  }

  /// 根据熟悉度测试结果同步
  /// 
  /// 只导入标记为"不确定"和"不认识"的单词
  Future<int> syncByFamiliarityTest({
    required Map<String, FamiliarityLevel> testResults,
    void Function(String)? onProgress,
  }) async {
    try {
      onProgress?.call('正在加载智能词库...');

      // 1. 加载智能词库
      final vocabDatabase = await _vocabService.loadDatabase();
      if (vocabDatabase == null) {
        debugPrint('⚠️ 智能词库不存在');
        return 0;
      }

      debugPrint('📚 智能词库: ${vocabDatabase.totalWords} 个单词');

      // 2. 筛选需要导入的单词
      final wordsToImport = <String>[];
      for (final entry in testResults.entries) {
        final word = entry.key;
        final level = entry.value;

        if (level == FamiliarityLevel.uncertain ||
            level == FamiliarityLevel.unfamiliar) {
          wordsToImport.add(word);
        }
      }

      debugPrint('📋 需要导入: ${wordsToImport.length} 个单词');
      if (wordsToImport.isEmpty) {
        return 0;
      }

      // 3. 批量导入
      int syncedCount = 0;
      final total = wordsToImport.length;

      for (var i = 0; i < total; i++) {
        final word = wordsToImport[i];
        final wordEntry = vocabDatabase.words[word];

        if (wordEntry == null) {
          debugPrint('⚠️ 单词 "$word" 在词库中不存在');
          continue;
        }

        // 进度更新
        if (i % 10 == 0) {
          onProgress?.call('导入中... (${i + 1}/$total)');
        }

        try {
          // 创建记忆卡片
          final newCard = await _cardService.createCard(
            word: wordEntry.word,
            meaning: wordEntry.meaning,
            pronunciation: wordEntry.pronunciation,
            exampleSentence: wordEntry.exampleSentence,
            lessonNumber:
                wordEntry.lessonNumbers.isNotEmpty ? wordEntry.lessonNumbers.first : 0,
            lessonTitle: '智能词库',
          );

          // 添加分类信息
          final cardWithClassification = newCard.copyWith(
            partOfSpeech: wordEntry.partOfSpeech,
            themes: wordEntry.themes,
            difficulty: wordEntry.difficulty,
          );

          await _cardService.updateCard(cardWithClassification);
          syncedCount++;
        } catch (e) {
          debugPrint('⚠️ 导入单词 "$word" 失败: $e');
        }
      }

      // 4. 记录同步状态（记录词库的总单词数）
      await _syncStateService.recordSuccessfulSync(
        count: vocabDatabase.totalWords,  // ✅ 修复：记录词库总数
        version: vocabDatabase.version,
      );

      debugPrint('✅ 基于测试结果同步完成:');
      debugPrint('   - 导入: $syncedCount 个单词');
      debugPrint('   - 记录词库总数: ${vocabDatabase.totalWords}');
      return syncedCount;
    } catch (e) {
      debugPrint('❌ 同步失败: $e');
      rethrow;
    }
  }

  /// 智能同步
  /// 
  /// 根据现有测试结果和记忆卡片，智能处理新词
  /// 返回值：
  /// - >= 0: 同步的单词数
  /// - -1: 需要进行熟悉度测试
  Future<int> smartSync({
    bool skipFamiliarityTest = false,
    void Function(String)? onProgress,
  }) async {
    try {
      // 1. 获取智能词库
      final vocabDatabase = await _vocabService.loadDatabase();
      if (vocabDatabase == null) {
        debugPrint('⚠️ 智能词库不存在');
        return 0;
      }

      // 2. 获取已测试的单词
      final testService = FamiliarityTestService();
      final testResults = await testService.getTestResults();

      // 3. 获取现有记忆卡片
      final existingCards = await _cardService.getAllCards();
      final existingWords = existingCards.map((c) => c.word).toSet();

      // 4. 找出新增单词
      final newWords = <String>[];
      for (final word in vocabDatabase.words.keys) {
        if (!existingWords.contains(word) && !testResults.containsKey(word)) {
          newWords.add(word);
        }
      }

      debugPrint('📋 发现 ${newWords.length} 个新词');

      // 5. 处理策略
      if (newWords.isEmpty) {
        debugPrint('✅ 无新词，无需同步');
        return 0;
      }

      if (skipFamiliarityTest || newWords.length < 50) {
        // 新词少于50个，直接全部导入
        debugPrint('📥 新词较少，直接导入');
        return await _importWordsList(newWords, onProgress);
      } else {
        // 新词较多，建议进行熟悉度测试
        debugPrint('⚠️ 新词较多 (${newWords.length}个)，建议进行熟悉度测试');
        return -1;
      }
    } catch (e) {
      debugPrint('❌ 智能同步失败: $e');
      rethrow;
    }
  }

  /// 导入指定的单词列表
  Future<int> _importWordsList(
    List<String> words,
    void Function(String)? onProgress,
  ) async {
    final vocabDatabase = await _vocabService.loadDatabase();
    if (vocabDatabase == null) return 0;

    int importedCount = 0;
    final total = words.length;

    for (var i = 0; i < total; i++) {
      final word = words[i];
      final wordEntry = vocabDatabase.words[word];

      if (wordEntry == null) continue;

      if (i % 10 == 0) {
        onProgress?.call('导入中... (${i + 1}/$total)');
      }

      try {
        final newCard = await _cardService.createCard(
          word: wordEntry.word,
          meaning: wordEntry.meaning,
          pronunciation: wordEntry.pronunciation,
          exampleSentence: wordEntry.exampleSentence,
          lessonNumber:
              wordEntry.lessonNumbers.isNotEmpty ? wordEntry.lessonNumbers.first : 0,
          lessonTitle: '智能词库',
        );

        final cardWithClassification = newCard.copyWith(
          partOfSpeech: wordEntry.partOfSpeech,
          themes: wordEntry.themes,
          difficulty: wordEntry.difficulty,
        );

        await _cardService.updateCard(cardWithClassification);
        importedCount++;
      } catch (e) {
        debugPrint('⚠️ 导入单词 "$word" 失败: $e');
      }
    }

    return importedCount;
  }
}

