import 'dart:math' as math;
import '../../models/word_memory_card.dart';

/// 记忆算法服务
/// 
/// 实现混合记忆算法：
/// - 前5次复习：艾宾浩斯遗忘曲线固定间隔
/// - 5次后：SuperMemo SM2动态算法
class MemoryAlgorithmService {
  static final MemoryAlgorithmService _instance = MemoryAlgorithmService._internal();
  factory MemoryAlgorithmService() => _instance;
  MemoryAlgorithmService._internal();

  // 艾宾浩斯遗忘曲线间隔（天）
  static const List<int> _ebbinghausIntervals = [1, 2, 4, 7, 15, 30];
  
  // SM2算法常量
  static const double _minEasinessFactor = 1.3;
  static const double _maxEasinessFactor = 2.5;
  static const int _switchToSM2AfterReviews = 5; // 5次复习后切换到SM2

  /// 计算下次复习时间
  /// 
  /// [card] 当前卡片
  /// [quality] 答题质量 (0-4)
  ///   0: 完全不会
  ///   1: 想起来了但很难
  ///   2: 想起来了有点难
  ///   3: 想起来了比较容易
  ///   4: 完全掌握
  DateTime calculateNextReview(WordMemoryCard card, int quality) {
    final now = DateTime.now();
    
    // 质量检查
    quality = quality.clamp(0, 4);
    
    int nextIntervalDays;
    
    if (card.reviewCount < _switchToSM2AfterReviews) {
      // 使用艾宾浩斯间隔
      nextIntervalDays = _getEbbinghausInterval(card.reviewCount, quality);
    } else {
      // 使用SM2算法
      nextIntervalDays = _getSM2Interval(card, quality);
    }
    
    return now.add(Duration(days: nextIntervalDays));
  }

  /// 根据答题结果更新卡片
  /// 
  /// [card] 当前卡片
  /// [quality] 答题质量 (0-4)
  WordMemoryCard updateCardAfterReview(WordMemoryCard card, int quality) {
    quality = quality.clamp(0, 4);
    final now = DateTime.now();
    
    // 计算新的参数
    final newReviewCount = card.reviewCount + 1;
    final newTotalAttempts = card.totalAttempts + 1;
    final isCorrect = quality >= 2; // 质量>=2视为正确
    final newCorrectAttempts = isCorrect 
        ? card.correctAttempts + 1 
        : card.correctAttempts;
    
    // 更新连续答对次数
    final newCorrectStreak = isCorrect 
        ? card.correctStreak + 1 
        : 0;
    
    // 计算新的难度因子（SM2算法）
    final newEasinessFactor = _calculateEasinessFactor(
      card.easinessFactor,
      quality,
    );
    
    // 计算下次复习间隔
    int nextIntervalDays;
    if (newReviewCount < _switchToSM2AfterReviews) {
      nextIntervalDays = _getEbbinghausInterval(newReviewCount - 1, quality);
    } else {
      nextIntervalDays = _calculateSM2Interval(
        card.intervalDays,
        newEasinessFactor,
        quality,
      );
    }
    
    // 确定新状态
    final newStatus = _determineStatus(
      currentStatus: card.status,
      reviewCount: newReviewCount,
      correctStreak: newCorrectStreak,
      quality: quality,
      masteryScore: _calculateMasteryScore(
        newCorrectAttempts,
        newTotalAttempts,
        newCorrectStreak,
      ),
    );
    
    // 计算掌握度分数
    final newMasteryScore = _calculateMasteryScore(
      newCorrectAttempts,
      newTotalAttempts,
      newCorrectStreak,
    );
    
    return card.copyWith(
      reviewCount: newReviewCount,
      correctStreak: newCorrectStreak,
      easinessFactor: newEasinessFactor,
      intervalDays: nextIntervalDays,
      lastReviewedAt: now,
      nextReviewAt: now.add(Duration(days: nextIntervalDays)),
      status: newStatus,
      totalAttempts: newTotalAttempts,
      correctAttempts: newCorrectAttempts,
      masteryScore: newMasteryScore,
    );
  }

  /// 获取艾宾浩斯间隔
  int _getEbbinghausInterval(int reviewCount, int quality) {
    if (quality == 0) {
      // 完全不会，重新开始
      return _ebbinghausIntervals[0];
    }
    
    // 根据复习次数获取间隔
    final index = math.min(reviewCount, _ebbinghausIntervals.length - 1);
    return _ebbinghausIntervals[index];
  }

  /// 获取SM2算法间隔
  int _getSM2Interval(WordMemoryCard card, int quality) {
    return _calculateSM2Interval(
      card.intervalDays,
      card.easinessFactor,
      quality,
    );
  }

  /// 计算SM2算法间隔
  /// 
  /// SuperMemo SM2算法实现
  int _calculateSM2Interval(
    int currentInterval,
    double easinessFactor,
    int quality,
  ) {
    if (quality < 2) {
      // 答错了，重置间隔
      return 1;
    }
    
    // SM2算法计算新间隔
    int newInterval;
    if (currentInterval == 0) {
      newInterval = 1;
    } else if (currentInterval == 1) {
      newInterval = 6;
    } else {
      newInterval = (currentInterval * easinessFactor).round();
    }
    
    // 限制最大间隔为180天（6个月）
    return math.min(newInterval, 180);
  }

  /// 计算SM2难度因子
  /// 
  /// EF' = EF + (0.1 - (5 - q) * (0.08 + (5 - q) * 0.02))
  double _calculateEasinessFactor(double currentEF, int quality) {
    final newEF = currentEF + (0.1 - (5 - quality) * (0.08 + (5 - quality) * 0.02));
    return newEF.clamp(_minEasinessFactor, _maxEasinessFactor);
  }

  /// 确定卡片状态
  MemoryStatus _determineStatus({
    required MemoryStatus currentStatus,
    required int reviewCount,
    required int correctStreak,
    required int quality,
    required double masteryScore,
  }) {
    // 完全掌握：连续答对5次以上，掌握度>80
    if (correctStreak >= 5 && masteryScore >= 80) {
      return MemoryStatus.mastered;
    }
    
    // 已遗忘：答题质量为0
    if (quality == 0) {
      return MemoryStatus.forgotten;
    }
    
    // 复习中：复习次数>=5
    if (reviewCount >= 5) {
      return MemoryStatus.reviewing;
    }
    
    // 学习中：复习次数>=1
    if (reviewCount >= 1) {
      return MemoryStatus.learning;
    }
    
    // 新词
    return MemoryStatus.newWord;
  }

  /// 计算掌握度分数 (0-100)
  /// 
  /// 综合考虑：
  /// - 正确率 (40%)
  /// - 连续答对次数 (30%)
  /// - 总复习次数 (30%)
  double _calculateMasteryScore(
    int correctAttempts,
    int totalAttempts,
    int correctStreak,
  ) {
    if (totalAttempts == 0) return 0.0;
    
    // 正确率分数 (0-40)
    final accuracyScore = (correctAttempts / totalAttempts) * 40;
    
    // 连续答对分数 (0-30)，最多计算10次
    final streakScore = math.min(correctStreak / 10, 1.0) * 30;
    
    // 复习次数分数 (0-30)，最多计算15次
    final reviewScore = math.min(totalAttempts / 15, 1.0) * 30;
    
    return (accuracyScore + streakScore + reviewScore).clamp(0.0, 100.0);
  }

  /// 预测遗忘曲线
  /// 
  /// 基于艾宾浩斯遗忘曲线，预测未来7天的记忆保持率
  /// 返回: Map<天数, 保持率%>
  Map<int, double> predictForgettingCurve(WordMemoryCard card) {
    final curve = <int, double>{};
    
    // 基础保持率（根据掌握度）
    final baseRetention = card.masteryScore / 100;
    
    for (int day = 1; day <= 7; day++) {
      // 艾宾浩斯遗忘曲线公式: R = e^(-t/S)
      // R: 记忆保持率, t: 时间, S: 记忆强度
      final memoryStrength = card.easinessFactor * 2; // 记忆强度
      final retention = baseRetention * math.exp(-day / memoryStrength);
      curve[day] = (retention * 100).clamp(0.0, 100.0);
    }
    
    return curve;
  }

  /// 获取推荐复习时间
  /// 
  /// 根据卡片当前状态，返回最佳复习时间点
  String getRecommendedReviewTime(WordMemoryCard card) {
    final now = DateTime.now();
    final nextReview = card.nextReviewAt;
    final difference = nextReview.difference(now);
    
    if (difference.isNegative) {
      return '建议立即复习';
    }
    
    final hours = difference.inHours;
    final days = difference.inDays;
    
    if (hours < 1) {
      return '建议 ${difference.inMinutes} 分钟后复习';
    } else if (hours < 24) {
      return '建议 $hours 小时后复习';
    } else if (days == 1) {
      return '建议明天复习';
    } else if (days < 7) {
      return '建议 $days 天后复习';
    } else {
      return '建议 ${(days / 7).round()} 周后复习';
    }
  }

  /// 批量计算下次复习时间
  /// 
  /// 用于优化批量更新性能
  Map<String, DateTime> batchCalculateNextReview(
    List<WordMemoryCard> cards,
    Map<String, int> qualities,
  ) {
    final results = <String, DateTime>{};
    
    for (final card in cards) {
      final quality = qualities[card.id] ?? 0;
      results[card.id] = calculateNextReview(card, quality);
    }
    
    return results;
  }

  /// 获取学习建议
  /// 
  /// 根据卡片状态给出学习建议
  String getLearningAdvice(WordMemoryCard card) {
    if (card.masteryScore >= 80) {
      return '✅ 掌握很好！继续保持定期复习。';
    } else if (card.masteryScore >= 60) {
      return '👍 掌握不错，建议加强复习巩固。';
    } else if (card.masteryScore >= 40) {
      return '📚 需要更多练习，建议增加复习频率。';
    } else if (card.masteryScore >= 20) {
      return '⚠️ 掌握不够，建议重点学习该单词。';
    } else {
      return '🔴 建议从头学习，使用记忆技巧帮助记忆。';
    }
  }

  /// 计算学习效率
  /// 
  /// 返回最近的学习效率指标
  /// accuracy: 正确率
  /// avgInterval: 平均复习间隔
  /// efficiency: 综合效率分数 (0-100)
  Map<String, double> calculateLearningEfficiency(List<WordMemoryCard> cards) {
    if (cards.isEmpty) {
      return {
        'accuracy': 0.0,
        'avgInterval': 0.0,
        'efficiency': 0.0,
      };
    }
    
    var totalCorrect = 0;
    var totalAttempts = 0;
    var totalInterval = 0;
    
    for (final card in cards) {
      totalCorrect += card.correctAttempts;
      totalAttempts += card.totalAttempts;
      totalInterval += card.intervalDays;
    }
    
    final accuracy = totalAttempts > 0 
        ? (totalCorrect / totalAttempts) * 100 
        : 0.0;
    final avgInterval = totalInterval / cards.length;
    
    // 效率 = 正确率 * (平均间隔/30) * 100
    // 间隔越长说明记忆越牢固
    final efficiency = accuracy * (avgInterval / 30).clamp(0.0, 1.0);
    
    return {
      'accuracy': accuracy,
      'avgInterval': avgInterval,
      'efficiency': efficiency.clamp(0.0, 100.0),
    };
  }
}








