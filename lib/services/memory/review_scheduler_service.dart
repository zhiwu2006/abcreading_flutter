import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/review_schedule.dart';
import '../../models/word_memory_card.dart';
import 'memory_card_service.dart';

/// 复习调度服务
/// 
/// 管理复习计划、任务调度和学习提醒
class ReviewSchedulerService {
  static final ReviewSchedulerService _instance = ReviewSchedulerService._internal();
  factory ReviewSchedulerService() => _instance;
  ReviewSchedulerService._internal();

  final _cardService = MemoryCardService();
  static const String _storageKey = 'review_schedules';

  /// 生成周复习计划
  /// 
  /// 为未来7天生成复习计划
  Future<List<ReviewSchedule>> generateWeeklySchedule() async {
    try {
      debugPrint('📅 [复习调度] 生成周复习计划...');
      
      final allCards = await _cardService.getAllCards();
      final schedules = <ReviewSchedule>[];
      final now = DateTime.now();
      
      for (int i = 0; i < 7; i++) {
        final date = now.add(Duration(days: i));
        final dateOnly = DateTime(date.year, date.month, date.day);
        
        // 获取该日期需要复习的卡片
        final dueCards = allCards.where((card) {
          final reviewDate = DateTime(
            card.nextReviewAt.year,
            card.nextReviewAt.month,
            card.nextReviewAt.day,
          );
          return reviewDate.isAtSameMomentAs(dateOnly) || 
                 reviewDate.isBefore(dateOnly);
        }).toList();
        
        if (dueCards.isNotEmpty) {
          final schedule = ReviewSchedule.create(
            date: dateOnly,
            cardIds: dueCards.map((c) => c.id).toList(),
          );
          schedules.add(schedule);
        }
      }
      
      await _saveSchedules(schedules);
      debugPrint('✅ [复习调度] 生成 ${schedules.length} 个复习计划');
      
      return schedules;
    } catch (e) {
      debugPrint('❌ [复习调度] 生成周计划失败: $e');
      return [];
    }
  }

  /// 获取所有复习计划
  Future<List<ReviewSchedule>> getAllSchedules() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString(_storageKey);
      
      if (jsonString == null || jsonString.isEmpty) {
        return [];
      }

      final List<dynamic> jsonList = jsonDecode(jsonString);
      return jsonList
          .map((json) => ReviewSchedule.fromJson(json as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('❌ [复习调度] 读取计划失败: $e');
      return [];
    }
  }

  /// 获取今日任务
  Future<ReviewSchedule?> getTodayTasks() async {
    final schedules = await getAllSchedules();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    
    try {
      return schedules.firstWhere((s) {
        final scheduleDate = DateTime(s.date.year, s.date.month, s.date.day);
        return scheduleDate.isAtSameMomentAs(today);
      });
    } catch (e) {
      // 如果没有今日计划，创建一个
      return await _createTodaySchedule();
    }
  }

  /// 获取逾期卡片
  Future<List<WordMemoryCard>> getOverdueCards() async {
    final allCards = await _cardService.getAllCards();
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    
    return allCards.where((card) {
      return card.nextReviewAt.isBefore(yesterday) && 
             card.status != MemoryStatus.mastered;
    }).toList();
  }

  /// 获取本周统计
  Future<Map<String, dynamic>> getWeeklyStats() async {
    final schedules = await getAllSchedules();
    final now = DateTime.now();
    final weekStart = now.subtract(Duration(days: now.weekday - 1));
    
    var totalTasks = 0;
    var completedTasks = 0;
    
    for (final schedule in schedules) {
      if (schedule.date.isAfter(weekStart) && 
          schedule.date.isBefore(now.add(const Duration(days: 7)))) {
        totalTasks += schedule.totalCards;
        completedTasks += schedule.completedCards;
      }
    }
    
    return {
      'totalTasks': totalTasks,
      'completedTasks': completedTasks,
      'completionRate': totalTasks > 0 
          ? (completedTasks / totalTasks * 100).toStringAsFixed(1) 
          : '0',
    };
  }

  /// 标记任务完成
  Future<void> markTaskCompleted(String scheduleId) async {
    try {
      final schedules = await getAllSchedules();
      final index = schedules.indexWhere((s) => s.id == scheduleId);
      
      if (index >= 0) {
        schedules[index] = schedules[index].markAsCompleted();
        await _saveSchedules(schedules);
        debugPrint('✅ [复习调度] 任务已完成: $scheduleId');
      }
    } catch (e) {
      debugPrint('❌ [复习调度] 标记完成失败: $e');
    }
  }

  /// 更新任务进度
  Future<void> updateTaskProgress(String scheduleId, int completedCount) async {
    try {
      final schedules = await getAllSchedules();
      final index = schedules.indexWhere((s) => s.id == scheduleId);
      
      if (index >= 0) {
        schedules[index] = schedules[index].updateProgress(completedCount);
        await _saveSchedules(schedules);
        debugPrint('✅ [复习调度] 更新进度: $completedCount/${schedules[index].totalCards}');
      }
    } catch (e) {
      debugPrint('❌ [复习调度] 更新进度失败: $e');
    }
  }

  /// 获取每日推荐学习量
  /// 
  /// 根据用户历史数据和待复习卡片数量，智能推荐每日学习量
  Future<Map<String, int>> getDailyRecommendation() async {
    final dueCards = await _cardService.getDueCards();
    final overdueCards = await getOverdueCards();
    
    // 基础推荐：每天20-30个单词
    var recommendedNew = 10;
    var recommendedReview = 20;
    
    // 如果有逾期，优先复习
    if (overdueCards.isNotEmpty) {
      recommendedReview = (overdueCards.length * 0.5).round().clamp(15, 40);
      recommendedNew = 5; // 减少新词学习
    }
    
    // 如果到期卡片很多，增加复习量
    if (dueCards.length > 50) {
      recommendedReview = 30;
      recommendedNew = 5;
    }
    
    return {
      'newWords': recommendedNew,
      'review': recommendedReview,
      'total': recommendedNew + recommendedReview,
    };
  }

  /// AI调整计划
  /// 
  /// 根据学习表现动态调整复习计划
  Future<void> adjustScheduleWithAI() async {
    try {
      debugPrint('🤖 [复习调度] AI调整计划...');
      
      final allCards = await _cardService.getAllCards();
      final overdueCards = await getOverdueCards();
      
      // 如果逾期卡片过多（>20%），重新生成计划
      if (overdueCards.length > allCards.length * 0.2) {
        debugPrint('⚠️ [复习调度] 逾期过多，重新生成计划');
        await generateWeeklySchedule();
      }
      
      debugPrint('✅ [复习调度] AI调整完成');
    } catch (e) {
      debugPrint('❌ [复习调度] AI调整失败: $e');
    }
  }

  /// 获取复习提醒信息
  Future<String> getReviewReminder() async {
    final todayTasks = await getTodayTasks();
    final overdueCards = await getOverdueCards();
    
    if (overdueCards.isNotEmpty) {
      return '⚠️ 有 ${overdueCards.length} 个单词逾期未复习，建议优先处理！';
    }
    
    if (todayTasks != null && todayTasks.remainingCards > 0) {
      return '📖 今日还有 ${todayTasks.remainingCards} 个单词待复习';
    }
    
    if (todayTasks != null && todayTasks.isCompleted) {
      return '🎉 今日复习任务已完成！';
    }
    
    return '✨ 暂无复习任务';
  }

  /// 获取未来计划概览
  Future<List<Map<String, dynamic>>> getFutureScheduleOverview() async {
    final schedules = await getAllSchedules();
    final now = DateTime.now();
    
    final futureSchedules = schedules.where((s) {
      final today = DateTime(now.year, now.month, now.day);
      final scheduleDate = DateTime(s.date.year, s.date.month, s.date.day);
      return scheduleDate.isAfter(today) || scheduleDate.isAtSameMomentAs(today);
    }).toList();
    
    // 按日期排序
    futureSchedules.sort((a, b) => a.date.compareTo(b.date));
    
    return futureSchedules.map((s) => {
      'date': s.date,
      'totalCards': s.totalCards,
      'priority': s.priority,
      'isCompleted': s.isCompleted,
    }).toList();
  }

  /// 清除历史计划（保留未来7天）
  Future<void> clearOldSchedules() async {
    try {
      final schedules = await getAllSchedules();
      final now = DateTime.now();
      final cutoffDate = now.subtract(const Duration(days: 7));
      
      final activeSchedules = schedules.where((s) {
        return s.date.isAfter(cutoffDate);
      }).toList();
      
      await _saveSchedules(activeSchedules);
      debugPrint('✅ [复习调度] 清理旧计划完成');
    } catch (e) {
      debugPrint('❌ [复习调度] 清理失败: $e');
    }
  }

  /// 导出计划数据
  Future<String> exportSchedules() async {
    try {
      final schedules = await getAllSchedules();
      final jsonList = schedules.map((s) => s.toJson()).toList();
      return jsonEncode(jsonList);
    } catch (e) {
      debugPrint('❌ [复习调度] 导出失败: $e');
      rethrow;
    }
  }

  /// 导入计划数据
  Future<void> importSchedules(String jsonString) async {
    try {
      final List<dynamic> jsonList = jsonDecode(jsonString);
      final importedSchedules = jsonList
          .map((json) => ReviewSchedule.fromJson(json as Map<String, dynamic>))
          .toList();
      
      await _saveSchedules(importedSchedules);
      debugPrint('✅ [复习调度] 导入 ${importedSchedules.length} 个计划');
    } catch (e) {
      debugPrint('❌ [复习调度] 导入失败: $e');
      rethrow;
    }
  }

  // ==================== 私有方法 ====================

  /// 创建今日计划
  Future<ReviewSchedule?> _createTodaySchedule() async {
    final dueCards = await _cardService.getTodayReviewCards();
    
    if (dueCards.isEmpty) {
      return null;
    }
    
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    
    final schedule = ReviewSchedule.create(
      date: today,
      cardIds: dueCards.map((c) => c.id).toList(),
    );
    
    final schedules = await getAllSchedules();
    schedules.add(schedule);
    await _saveSchedules(schedules);
    
    return schedule;
  }

  /// 保存计划到本地存储
  Future<void> _saveSchedules(List<ReviewSchedule> schedules) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = schedules.map((s) => s.toJson()).toList();
      final jsonString = jsonEncode(jsonList);
      await prefs.setString(_storageKey, jsonString);
    } catch (e) {
      debugPrint('❌ [复习调度] 保存失败: $e');
      rethrow;
    }
  }
}








