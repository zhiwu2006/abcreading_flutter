/// 学习会话模型
/// 
/// 记录每次学习活动的详细信息，用于分析学习模式和生成报告
class StudySession {
  final String id;
  final DateTime startTime;
  final DateTime? endTime;
  final int cardsStudied;                  // 学习卡片数
  final int correctAnswers;                // 正确数
  final int wrongAnswers;                  // 错误数
  final Duration totalDuration;            // 学习时长
  final SessionType type;                  // 会话类型
  final Map<String, dynamic>? aiInsights;  // AI学习洞察
  final List<String> studiedCardIds;      // 学习的卡片ID列表
  final Map<String, int>? cardScores;     // 每个卡片的得分记录

  const StudySession({
    required this.id,
    required this.startTime,
    this.endTime,
    this.cardsStudied = 0,
    this.correctAnswers = 0,
    this.wrongAnswers = 0,
    this.totalDuration = Duration.zero,
    required this.type,
    this.aiInsights,
    this.studiedCardIds = const [],
    this.cardScores,
  });

  /// 创建新的学习会话
  factory StudySession.create({
    required SessionType type,
  }) {
    final now = DateTime.now();
    return StudySession(
      id: now.millisecondsSinceEpoch.toString(),
      startTime: now,
      type: type,
    );
  }

  /// 复制并更新字段
  StudySession copyWith({
    String? id,
    DateTime? startTime,
    DateTime? endTime,
    int? cardsStudied,
    int? correctAnswers,
    int? wrongAnswers,
    Duration? totalDuration,
    SessionType? type,
    Map<String, dynamic>? aiInsights,
    List<String>? studiedCardIds,
    Map<String, int>? cardScores,
  }) {
    return StudySession(
      id: id ?? this.id,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      cardsStudied: cardsStudied ?? this.cardsStudied,
      correctAnswers: correctAnswers ?? this.correctAnswers,
      wrongAnswers: wrongAnswers ?? this.wrongAnswers,
      totalDuration: totalDuration ?? this.totalDuration,
      type: type ?? this.type,
      aiInsights: aiInsights ?? this.aiInsights,
      studiedCardIds: studiedCardIds ?? this.studiedCardIds,
      cardScores: cardScores ?? this.cardScores,
    );
  }

  /// 结束会话
  StudySession end() {
    final now = DateTime.now();
    return copyWith(
      endTime: now,
      totalDuration: now.difference(startTime),
    );
  }

  /// 记录答题结果
  StudySession recordAnswer({
    required String cardId,
    required bool isCorrect,
    int? score,
  }) {
    final newStudiedIds = List<String>.from(studiedCardIds);
    if (!newStudiedIds.contains(cardId)) {
      newStudiedIds.add(cardId);
    }

    final newScores = Map<String, int>.from(cardScores ?? {});
    if (score != null) {
      newScores[cardId] = score;
    }

    return copyWith(
      cardsStudied: cardsStudied + 1,
      correctAnswers: isCorrect ? correctAnswers + 1 : correctAnswers,
      wrongAnswers: isCorrect ? wrongAnswers : wrongAnswers + 1,
      studiedCardIds: newStudiedIds,
      cardScores: newScores,
    );
  }

  /// 从JSON创建
  factory StudySession.fromJson(Map<String, dynamic> json) {
    return StudySession(
      id: json['id'] as String,
      startTime: DateTime.parse(json['startTime'] as String),
      endTime: json['endTime'] != null
          ? DateTime.parse(json['endTime'] as String)
          : null,
      cardsStudied: json['cardsStudied'] as int? ?? 0,
      correctAnswers: json['correctAnswers'] as int? ?? 0,
      wrongAnswers: json['wrongAnswers'] as int? ?? 0,
      totalDuration: Duration(
        milliseconds: json['totalDurationMs'] as int? ?? 0,
      ),
      type: SessionType.values.firstWhere(
        (e) => e.toString() == json['type'],
        orElse: () => SessionType.review,
      ),
      aiInsights: json['aiInsights'] as Map<String, dynamic>?,
      studiedCardIds: (json['studiedCardIds'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ?? [],
      cardScores: (json['cardScores'] as Map<String, dynamic>?)
          ?.map((key, value) => MapEntry(key, value as int)),
    );
  }

  /// 转换为JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'startTime': startTime.toIso8601String(),
      'endTime': endTime?.toIso8601String(),
      'cardsStudied': cardsStudied,
      'correctAnswers': correctAnswers,
      'wrongAnswers': wrongAnswers,
      'totalDurationMs': totalDuration.inMilliseconds,
      'type': type.toString(),
      'aiInsights': aiInsights,
      'studiedCardIds': studiedCardIds,
      'cardScores': cardScores,
    };
  }

  /// 正确率
  double get accuracy {
    if (cardsStudied == 0) return 0.0;
    return (correctAnswers / cardsStudied) * 100;
  }

  /// 是否进行中
  bool get isActive {
    return endTime == null;
  }

  /// 平均每卡用时（秒）
  double get averageTimePerCard {
    if (cardsStudied == 0) return 0.0;
    return totalDuration.inSeconds / cardsStudied;
  }

  @override
  String toString() {
    return 'StudySession(type: $type, cards: $cardsStudied, accuracy: ${accuracy.toStringAsFixed(1)}%)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is StudySession && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

/// 会话类型枚举
enum SessionType {
  newWords,      // 学习新词
  review,        // 复习
  quickTest,     // 快速测试
  aiRecommended, // AI推荐
}

/// 会话类型扩展方法
extension SessionTypeExtension on SessionType {
  String get displayName {
    switch (this) {
      case SessionType.newWords:
        return '学习新词';
      case SessionType.review:
        return '复习';
      case SessionType.quickTest:
        return '快速测试';
      case SessionType.aiRecommended:
        return 'AI推荐';
    }
  }

  String get emoji {
    switch (this) {
      case SessionType.newWords:
        return '🆕';
      case SessionType.review:
        return '🔄';
      case SessionType.quickTest:
        return '⚡';
      case SessionType.aiRecommended:
        return '🤖';
    }
  }
}








