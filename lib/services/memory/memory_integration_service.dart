import 'package:flutter/foundation.dart';
import '../../models/wrong_answer_record.dart';
import '../../models/lesson.dart';
import 'memory_card_service.dart';

/// 记忆系统整合服务
/// 
/// 负责与现有系统（错题本、单词测试）的数据整合
class MemoryIntegrationService {
  static final MemoryIntegrationService _instance = 
      MemoryIntegrationService._internal();
  factory MemoryIntegrationService() => _instance;
  MemoryIntegrationService._internal();

  final _cardService = MemoryCardService();

  /// 从错题记录同步到记忆系统
  /// 
  /// 当用户答错单词时，自动加入记忆卡片
  Future<void> syncFromWrongAnswer(WrongAnswerRecord record) async {
    try {
      debugPrint('🔄 [记忆整合] 从错题同步: ${record.word}');
      
      // 检查是否已存在该单词的记忆卡片
      final existingCards = await _cardService.searchCards(record.word);
      
      if (existingCards.any((c) => c.word == record.word)) {
        debugPrint('ℹ️ [记忆整合] 单词 "${record.word}" 已存在于记忆系统');
        return;
      }
      
      // 创建新的记忆卡片
      await _cardService.createCard(
        word: record.word,
        meaning: record.correctAnswer,
        exampleSentence: record.exampleSentence,
        lessonNumber: record.lessonNumber,
        lessonTitle: record.lessonTitle,
      );
      
      debugPrint('✅ [记忆整合] 已将错题添加到记忆系统');
    } catch (e) {
      debugPrint('❌ [记忆整合] 同步错题失败: $e');
    }
  }

  /// 批量从错题记录同步
  Future<int> batchSyncFromWrongAnswers(
    List<WrongAnswerRecord> records,
  ) async {
    var syncedCount = 0;
    
    for (final record in records) {
      try {
        await syncFromWrongAnswer(record);
        syncedCount++;
      } catch (e) {
        debugPrint('❌ [记忆整合] 批量同步失败: ${record.word}');
      }
    }
    
    debugPrint('✅ [记忆整合] 批量同步完成: $syncedCount/${records.length}');
    return syncedCount;
  }

  /// 从单词测试结果同步
  /// 
  /// 测试完成后，将错误的单词加入记忆系统
  Future<void> syncFromTestResult({
    required String word,
    required String correctAnswer,
    required String? exampleSentence,
    required int lessonNumber,
    String? lessonTitle,
    required bool isCorrect,
  }) async {
    // 只同步错误的单词
    if (isCorrect) return;
    
    try {
      debugPrint('🔄 [记忆整合] 从测试结果同步: $word');
      
      final existingCards = await _cardService.searchCards(word);
      
      if (existingCards.any((c) => c.word == word)) {
        debugPrint('ℹ️ [记忆整合] 单词 "$word" 已存在');
        return;
      }
      
      await _cardService.createCard(
        word: word,
        meaning: correctAnswer,
        exampleSentence: exampleSentence,
        lessonNumber: lessonNumber,
        lessonTitle: lessonTitle,
      );
      
      debugPrint('✅ [记忆整合] 已将测试错题添加到记忆系统');
    } catch (e) {
      debugPrint('❌ [记忆整合] 同步测试结果失败: $e');
    }
  }

  /// 获取需要加强记忆的单词
  /// 
  /// 返回在记忆系统中掌握度较低的单词
  Future<List<String>> getWordsNeedingPractice({int limit = 20}) async {
    try {
      final weakCards = await _cardService.getWeakestWords(limit: limit);
      return weakCards.map((c) => c.word).toList();
    } catch (e) {
      debugPrint('❌ [记忆整合] 获取薄弱单词失败: $e');
      return [];
    }
  }

  /// 检查单词是否在记忆系统中
  Future<bool> isWordInMemorySystem(String word) async {
    try {
      final cards = await _cardService.searchCards(word);
      return cards.any((c) => c.word == word);
    } catch (e) {
      return false;
    }
  }

  /// 获取记忆系统中的单词数量
  Future<int> getMemoryCardCount() async {
    try {
      final stats = await _cardService.getStatistics();
      return stats['total'] as int;
    } catch (e) {
      return 0;
    }
  }

  /// 从课程批量导入高频错误单词
  /// 
  /// 根据错题记录，优先导入经常出错的课程单词
  Future<int> importFrequentlyWrongWords({
    required List<WrongAnswerRecord> wrongAnswers,
    required List<Lesson> lessons,
    int limit = 50,
  }) async {
    try {
      // 统计错误频率
      final wordFrequency = <String, int>{};
      for (final record in wrongAnswers) {
        wordFrequency[record.word] = (wordFrequency[record.word] ?? 0) + 1;
      }
      
      // 按错误次数排序
      final sortedWords = wordFrequency.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      
      var importedCount = 0;
      
      // 导入前N个高频错误单词
      for (final entry in sortedWords.take(limit)) {
        final word = entry.key;
        
        // 在课程中查找该单词
        for (final lesson in lessons) {
          final vocab = lesson.vocabulary.firstWhere(
            (v) => v.word == word,
            orElse: () => const Vocabulary(word: '', meaning: ''),
          );
          
          if (vocab.word.isNotEmpty) {
            final existingCards = await _cardService.searchCards(word);
            if (!existingCards.any((c) => c.word == word)) {
              await _cardService.createCard(
                word: vocab.word,
                meaning: vocab.meaning,
                lessonNumber: lesson.lesson,
                lessonTitle: lesson.title,
              );
              importedCount++;
            }
            break;
          }
        }
      }
      
      debugPrint('✅ [记忆整合] 导入高频错误单词: $importedCount 个');
      return importedCount;
    } catch (e) {
      debugPrint('❌ [记忆整合] 导入高频错误单词失败: $e');
      return 0;
    }
  }
}





