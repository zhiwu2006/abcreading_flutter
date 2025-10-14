/// 复习计划模型
/// 
/// 用于管理每日复习任务和学习计划
class ReviewSchedule {
  final String id;
  final DateTime date;                     // 复习日期
  final List<String> cardIds;              // 待复习卡片ID列表
  final int totalCards;                    // 总卡片数
  final int completedCards;                // 已完成数
  final ReviewPriority priority;           // 优先级
  final bool isCompleted;                  // 是否完成
  final DateTime createdAt;                // 创建时间
  final DateTime? completedAt;             // 完成时间

  const ReviewSchedule({
    required this.id,
    required this.date,
    required this.cardIds,
    required this.totalCards,
    this.completedCards = 0,
    required this.priority,
    this.isCompleted = false,
    required this.createdAt,
    this.completedAt,
  });

  /// 创建新的复习计划
  factory ReviewSchedule.create({
    required DateTime date,
    required List<String> cardIds,
    ReviewPriority? priority,
  }) {
    final now = DateTime.now();
    return ReviewSchedule(
      id: '${date.millisecondsSinceEpoch}',
      date: date,
      cardIds: cardIds,
      totalCards: cardIds.length,
      priority: priority ?? _calculatePriority(date),
      createdAt: now,
    );
  }

  /// 计算优先级
  static ReviewPriority _calculatePriority(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final scheduleDate = DateTime(date.year, date.month, date.day);
    
    final daysDifference = scheduleDate.difference(today).inDays;
    
    if (daysDifference < 0) {
      return ReviewPriority.urgent; // 已过期
    } else if (daysDifference == 0) {
      return ReviewPriority.high;    // 今天
    } else if (daysDifference == 1) {
      return ReviewPriority.medium;  // 明天
    } else {
      return ReviewPriority.low;     // 未来
    }
  }

  /// 复制并更新字段
  ReviewSchedule copyWith({
    String? id,
    DateTime? date,
    List<String>? cardIds,
    int? totalCards,
    int? completedCards,
    ReviewPriority? priority,
    bool? isCompleted,
    DateTime? createdAt,
    DateTime? completedAt,
  }) {
    return ReviewSchedule(
      id: id ?? this.id,
      date: date ?? this.date,
      cardIds: cardIds ?? this.cardIds,
      totalCards: totalCards ?? this.totalCards,
      completedCards: completedCards ?? this.completedCards,
      priority: priority ?? this.priority,
      isCompleted: isCompleted ?? this.isCompleted,
      createdAt: createdAt ?? this.createdAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  /// 标记为已完成
  ReviewSchedule markAsCompleted() {
    return copyWith(
      isCompleted: true,
      completedCards: totalCards,
      completedAt: DateTime.now(),
    );
  }

  /// 更新完成进度
  ReviewSchedule updateProgress(int completed) {
    return copyWith(
      completedCards: completed,
      isCompleted: completed >= totalCards,
      completedAt: completed >= totalCards ? DateTime.now() : null,
    );
  }

  /// 从JSON创建
  factory ReviewSchedule.fromJson(Map<String, dynamic> json) {
    return ReviewSchedule(
      id: json['id'] as String,
      date: DateTime.parse(json['date'] as String),
      cardIds: (json['cardIds'] as List<dynamic>)
          .map((e) => e as String)
          .toList(),
      totalCards: json['totalCards'] as int,
      completedCards: json['completedCards'] as int? ?? 0,
      priority: ReviewPriority.values.firstWhere(
        (e) => e.toString() == json['priority'],
        orElse: () => ReviewPriority.low,
      ),
      isCompleted: json['isCompleted'] as bool? ?? false,
      createdAt: DateTime.parse(json['createdAt'] as String),
      completedAt: json['completedAt'] != null
          ? DateTime.parse(json['completedAt'] as String)
          : null,
    );
  }

  /// 转换为JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'cardIds': cardIds,
      'totalCards': totalCards,
      'completedCards': completedCards,
      'priority': priority.toString(),
      'isCompleted': isCompleted,
      'createdAt': createdAt.toIso8601String(),
      'completedAt': completedAt?.toIso8601String(),
    };
  }

  /// 完成进度百分比
  double get progressPercentage {
    if (totalCards == 0) return 0.0;
    return (completedCards / totalCards) * 100;
  }

  /// 剩余卡片数
  int get remainingCards {
    return totalCards - completedCards;
  }

  @override
  String toString() {
    return 'ReviewSchedule(date: $date, total: $totalCards, completed: $completedCards)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ReviewSchedule && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

/// 复习优先级枚举
enum ReviewPriority {
  urgent,        // 紧急（已过期）
  high,          // 高（今天）
  medium,        // 中（明天）
  low,           // 低（未来几天）
}

/// 复习优先级扩展方法
extension ReviewPriorityExtension on ReviewPriority {
  String get displayName {
    switch (this) {
      case ReviewPriority.urgent:
        return '紧急';
      case ReviewPriority.high:
        return '今天';
      case ReviewPriority.medium:
        return '明天';
      case ReviewPriority.low:
        return '未来';
    }
  }

  String get emoji {
    switch (this) {
      case ReviewPriority.urgent:
        return '🚨';
      case ReviewPriority.high:
        return '⚡';
      case ReviewPriority.medium:
        return '📅';
      case ReviewPriority.low:
        return '📆';
    }
  }

  int get sortOrder {
    switch (this) {
      case ReviewPriority.urgent:
        return 0;
      case ReviewPriority.high:
        return 1;
      case ReviewPriority.medium:
        return 2;
      case ReviewPriority.low:
        return 3;
    }
  }
}








