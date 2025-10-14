import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/word_memory_card.dart';
import '../../models/lesson.dart';

/// 记忆卡片管理服务
/// 
/// 负责卡片的增删改查、状态管理和数据持久化
class MemoryCardService {
  static final MemoryCardService _instance = MemoryCardService._internal();
  factory MemoryCardService() => _instance;
  MemoryCardService._internal();

  static const String _storageKey = 'memory_cards';
  static const int _maxCards = 2000; // 最多保存2000张卡片

  // 内存缓存
  List<WordMemoryCard>? _cachedCards;

  /// 创建记忆卡片
  Future<WordMemoryCard> createCard({
    required String word,
    required String meaning,
    String? pronunciation,
    String? exampleSentence,
    required int lessonNumber,
    String? lessonTitle,
  }) async {
    try {
      final cards = await getAllCards();
      
      // 检查是否已存在该单词
      final existingIndex = cards.indexWhere((c) => c.word == word);
      if (existingIndex >= 0) {
        debugPrint('⚠️ 单词 "$word" 已存在于记忆卡片中');
        return cards[existingIndex];
      }
      
      // 创建新卡片
      final newCard = WordMemoryCard.create(
        word: word,
        meaning: meaning,
        pronunciation: pronunciation,
        exampleSentence: exampleSentence,
        lessonNumber: lessonNumber,
        lessonTitle: lessonTitle,
      );
      
      cards.add(newCard);
      
      // 如果超过上限，删除最旧的已掌握卡片
      if (cards.length > _maxCards) {
        _removeOldestMasteredCards(cards);
      }
      
      await _saveCards(cards);
      debugPrint('✅ 创建记忆卡片: $word (总计 ${cards.length} 张)');
      
      return newCard;
    } catch (e) {
      debugPrint('❌ 创建记忆卡片失败: $e');
      rethrow;
    }
  }

  /// 更新卡片
  Future<void> updateCard(WordMemoryCard card) async {
    try {
      final cards = await getAllCards();
      final index = cards.indexWhere((c) => c.id == card.id);
      
      if (index >= 0) {
        cards[index] = card;
        await _saveCards(cards);
        debugPrint('✅ 更新记忆卡片: ${card.word}');
      } else {
        debugPrint('⚠️ 未找到卡片: ${card.id}');
      }
    } catch (e) {
      debugPrint('❌ 更新记忆卡片失败: $e');
      rethrow;
    }
  }

  /// 删除卡片
  Future<void> deleteCard(String cardId) async {
    try {
      final cards = await getAllCards();
      cards.removeWhere((c) => c.id == cardId);
      await _saveCards(cards);
      debugPrint('✅ 删除记忆卡片: $cardId');
    } catch (e) {
      debugPrint('❌ 删除记忆卡片失败: $e');
      rethrow;
    }
  }

  /// 批量删除卡片
  Future<void> deleteCards(List<String> cardIds) async {
    try {
      final cards = await getAllCards();
      cards.removeWhere((c) => cardIds.contains(c.id));
      await _saveCards(cards);
      debugPrint('✅ 批量删除 ${cardIds.length} 张卡片');
    } catch (e) {
      debugPrint('❌ 批量删除卡片失败: $e');
      rethrow;
    }
  }

  /// 获取所有卡片
  Future<List<WordMemoryCard>> getAllCards() async {
    // 使用缓存
    if (_cachedCards != null) {
      return List.from(_cachedCards!);
    }
    
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString(_storageKey);
      
      if (jsonString == null || jsonString.isEmpty) {
        _cachedCards = [];
        return [];
      }

      final List<dynamic> jsonList = jsonDecode(jsonString);
      final cards = jsonList
          .map((json) => WordMemoryCard.fromJson(json as Map<String, dynamic>))
          .toList();
      
      _cachedCards = cards;
      return List.from(cards);
    } catch (e) {
      debugPrint('❌ 读取记忆卡片失败: $e');
      _cachedCards = [];
      return [];
    }
  }

  /// 获取单张卡片
  Future<WordMemoryCard?> getCard(String cardId) async {
    final cards = await getAllCards();
    try {
      return cards.firstWhere((c) => c.id == cardId);
    } catch (e) {
      return null;
    }
  }

  /// 按状态获取卡片
  Future<List<WordMemoryCard>> getCardsByStatus(MemoryStatus status) async {
    final cards = await getAllCards();
    return cards.where((c) => c.status == status).toList();
  }

  /// 获取到期待复习卡片
  Future<List<WordMemoryCard>> getDueCards() async {
    final cards = await getAllCards();
    final now = DateTime.now();
    return cards.where((c) => c.nextReviewAt.isBefore(now)).toList();
  }

  /// 获取今日需复习卡片
  Future<List<WordMemoryCard>> getTodayReviewCards() async {
    final cards = await getAllCards();
    return cards.where((c) => c.isDueToday).toList();
  }

  /// 获取逾期卡片
  Future<List<WordMemoryCard>> getOverdueCards() async {
    final cards = await getAllCards();
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    return cards.where((c) => c.nextReviewAt.isBefore(yesterday)).toList();
  }

  /// 按课程获取卡片
  Future<List<WordMemoryCard>> getCardsByLesson(int lessonNumber) async {
    final cards = await getAllCards();
    return cards.where((c) => c.lessonNumber == lessonNumber).toList();
  }

  /// 搜索卡片
  Future<List<WordMemoryCard>> searchCards(String keyword) async {
    final cards = await getAllCards();
    final lowerKeyword = keyword.toLowerCase();
    return cards.where((c) =>
      c.word.toLowerCase().contains(lowerKeyword) ||
      c.meaning.toLowerCase().contains(lowerKeyword)
    ).toList();
  }

  /// 从课程导入单词
  Future<List<WordMemoryCard>> importFromLesson(Lesson lesson) async {
    try {
      final createdCards = <WordMemoryCard>[];
      
      for (final vocab in lesson.vocabulary) {
        final card = await createCard(
          word: vocab.word,
          meaning: vocab.meaning,
          lessonNumber: lesson.lesson,
          lessonTitle: lesson.title,
        );
        createdCards.add(card);
      }
      
      debugPrint('✅ 从第${lesson.lesson}课导入 ${createdCards.length} 个单词');
      return createdCards;
    } catch (e) {
      debugPrint('❌ 导入课程单词失败: $e');
      rethrow;
    }
  }

  /// 批量导入多个课程
  Future<int> importFromLessons(List<Lesson> lessons) async {
    var totalImported = 0;
    
    for (final lesson in lessons) {
      final cards = await importFromLesson(lesson);
      totalImported += cards.length;
    }
    
    return totalImported;
  }

  /// 导出卡片数据
  Future<String> exportCards() async {
    try {
      final cards = await getAllCards();
      final jsonList = cards.map((c) => c.toJson()).toList();
      return jsonEncode(jsonList);
    } catch (e) {
      debugPrint('❌ 导出卡片数据失败: $e');
      rethrow;
    }
  }

  /// 导入卡片数据
  Future<int> importCards(String jsonString) async {
    try {
      final List<dynamic> jsonList = jsonDecode(jsonString);
      final importedCards = jsonList
          .map((json) => WordMemoryCard.fromJson(json as Map<String, dynamic>))
          .toList();
      
      final existingCards = await getAllCards();
      
      // 合并卡片（去重）
      for (final importedCard in importedCards) {
        final existingIndex = existingCards.indexWhere(
          (c) => c.word == importedCard.word,
        );
        
        if (existingIndex >= 0) {
          // 已存在，选择更新时间较新的
          if (importedCard.lastReviewedAt != null &&
              (existingCards[existingIndex].lastReviewedAt == null ||
               importedCard.lastReviewedAt!.isAfter(
                 existingCards[existingIndex].lastReviewedAt!
               ))) {
            existingCards[existingIndex] = importedCard;
          }
        } else {
          existingCards.add(importedCard);
        }
      }
      
      await _saveCards(existingCards);
      debugPrint('✅ 导入 ${importedCards.length} 张卡片');
      
      return importedCards.length;
    } catch (e) {
      debugPrint('❌ 导入卡片数据失败: $e');
      rethrow;
    }
  }

  /// 获取统计信息
  Future<Map<String, dynamic>> getStatistics() async {
    final cards = await getAllCards();
    
    final totalCards = cards.length;
    final newCards = cards.where((c) => c.status == MemoryStatus.newWord).length;
    final learningCards = cards.where((c) => c.status == MemoryStatus.learning).length;
    final reviewingCards = cards.where((c) => c.status == MemoryStatus.reviewing).length;
    final masteredCards = cards.where((c) => c.status == MemoryStatus.mastered).length;
    final forgottenCards = cards.where((c) => c.status == MemoryStatus.forgotten).length;
    
    final dueCards = cards.where((c) => c.isDue).length;
    final todayCards = cards.where((c) => c.isDueToday).length;
    
    // 计算总体掌握度
    var totalMastery = 0.0;
    if (cards.isNotEmpty) {
      totalMastery = cards.map((c) => c.masteryScore).reduce((a, b) => a + b) / cards.length;
    }
    
    return {
      'total': totalCards,
      'new': newCards,
      'learning': learningCards,
      'reviewing': reviewingCards,
      'mastered': masteredCards,
      'forgotten': forgottenCards,
      'due': dueCards,
      'today': todayCards,
      'averageMastery': totalMastery,
    };
  }

  /// 清除所有卡片
  Future<void> clearAllCards() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
      _cachedCards = null;
      debugPrint('✅ 已清除所有记忆卡片');
    } catch (e) {
      debugPrint('❌ 清除卡片失败: $e');
      rethrow;
    }
  }

  /// 清除缓存
  void clearCache() {
    _cachedCards = null;
  }

  /// 保存卡片到本地存储
  Future<void> _saveCards(List<WordMemoryCard> cards) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = cards.map((c) => c.toJson()).toList();
      final jsonString = jsonEncode(jsonList);
      await prefs.setString(_storageKey, jsonString);
      
      // 更新缓存
      _cachedCards = List.from(cards);
    } catch (e) {
      debugPrint('❌ 保存卡片失败: $e');
      rethrow;
    }
  }

  /// 删除最旧的已掌握卡片
  void _removeOldestMasteredCards(List<WordMemoryCard> cards) {
    final masteredCards = cards.where((c) => c.status == MemoryStatus.mastered).toList();
    
    if (masteredCards.isEmpty) {
      // 如果没有已掌握的卡片，删除最旧的卡片
      cards.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      final toRemove = cards.length - _maxCards;
      cards.removeRange(0, toRemove);
    } else {
      // 删除已掌握卡片中最旧的
      masteredCards.sort((a, b) => a.lastReviewedAt!.compareTo(b.lastReviewedAt!));
      final toRemove = cards.length - _maxCards;
      
      for (int i = 0; i < toRemove && i < masteredCards.length; i++) {
        cards.remove(masteredCards[i]);
      }
    }
  }

  /// 获取学习趋势数据（最近7天）
  Future<Map<String, int>> getLearningTrend() async {
    final cards = await getAllCards();
    final now = DateTime.now();
    final trend = <String, int>{};
    
    for (int i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final dateKey = '${date.month}-${date.day}';
      
      final studiedCount = cards.where((c) {
        if (c.lastReviewedAt == null) return false;
        final reviewDate = c.lastReviewedAt!;
        return reviewDate.year == date.year &&
               reviewDate.month == date.month &&
               reviewDate.day == date.day;
      }).length;
      
      trend[dateKey] = studiedCount;
    }
    
    return trend;
  }

  /// 获取最薄弱的单词（正确率最低）
  Future<List<WordMemoryCard>> getWeakestWords({int limit = 10}) async {
    final cards = await getAllCards();
    final cardsWithAttempts = cards.where((c) => c.totalAttempts > 0).toList();
    
    cardsWithAttempts.sort((a, b) => a.accuracy.compareTo(b.accuracy));
    
    return cardsWithAttempts.take(limit).toList();
  }

  /// 获取最近学习的单词
  Future<List<WordMemoryCard>> getRecentlyStudied({int limit = 20}) async {
    final cards = await getAllCards();
    final studiedCards = cards.where((c) => c.lastReviewedAt != null).toList();
    
    studiedCards.sort((a, b) => 
      b.lastReviewedAt!.compareTo(a.lastReviewedAt!),
    );
    
    return studiedCards.take(limit).toList();
  }
}








