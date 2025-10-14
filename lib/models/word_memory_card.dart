import 'vocabulary_database.dart';

/// 单词记忆卡片模型
/// 
/// 用于间隔重复学习系统，结合艾宾浩斯遗忘曲线和SM2算法
class WordMemoryCard {
  final String id;                          // 唯一标识
  final String word;                        // 单词
  final String meaning;                     // 释义
  final String? pronunciation;              // 发音
  final String? exampleSentence;           // 例句
  final int lessonNumber;                  // 来源课程
  final String? lessonTitle;               // 课程标题
  
  // 智能分类信息（从智能词库同步）
  final PartOfSpeech? partOfSpeech;        // 词性
  final List<WordTheme> themes;            // 主题分类
  final DifficultyLevel difficulty;        // 难度等级
  
  // 记忆状态
  final MemoryStatus status;               // 新词/学习中/已掌握/已遗忘
  final int reviewCount;                   // 复习次数
  final int correctStreak;                 // 连续答对次数
  final double easinessFactor;             // SM2难度因子 (1.3-2.5)
  final int intervalDays;                  // 当前复习间隔(天)
  
  // 时间戳
  final DateTime createdAt;                // 创建时间
  final DateTime? lastReviewedAt;          // 最后复习时间
  final DateTime nextReviewAt;             // 下次复习时间
  
  // AI 生成内容
  final String? memoryTechnique;           // AI记忆技巧
  final String? rootAnalysis;              // 词根词缀分析
  final List<String>? relatedWords;        // 关联词汇
  final String? mnemonicStory;             // 联想记忆故事
  
  // 统计数据
  final int totalAttempts;                 // 总测试次数
  final int correctAttempts;               // 正确次数
  final double masteryScore;               // 掌握度分数 (0-100)

  const WordMemoryCard({
    required this.id,
    required this.word,
    required this.meaning,
    this.pronunciation,
    this.exampleSentence,
    required this.lessonNumber,
    this.lessonTitle,
    this.partOfSpeech,
    this.themes = const [],
    this.difficulty = DifficultyLevel.intermediate,
    required this.status,
    this.reviewCount = 0,
    this.correctStreak = 0,
    this.easinessFactor = 2.5,  // SM2初始值
    this.intervalDays = 1,
    required this.createdAt,
    this.lastReviewedAt,
    required this.nextReviewAt,
    this.memoryTechnique,
    this.rootAnalysis,
    this.relatedWords,
    this.mnemonicStory,
    this.totalAttempts = 0,
    this.correctAttempts = 0,
    this.masteryScore = 0.0,
  });

  /// 创建新卡片
  factory WordMemoryCard.create({
    required String word,
    required String meaning,
    String? pronunciation,
    String? exampleSentence,
    required int lessonNumber,
    String? lessonTitle,
  }) {
    final now = DateTime.now();
    return WordMemoryCard(
      id: '${now.millisecondsSinceEpoch}_$word',
      word: word,
      meaning: meaning,
      pronunciation: pronunciation,
      exampleSentence: exampleSentence,
      lessonNumber: lessonNumber,
      lessonTitle: lessonTitle,
      status: MemoryStatus.newWord,
      createdAt: now,
      nextReviewAt: now, // 新词立即可学习
    );
  }

  /// 复制并更新字段
  WordMemoryCard copyWith({
    String? id,
    String? word,
    String? meaning,
    String? pronunciation,
    String? exampleSentence,
    int? lessonNumber,
    String? lessonTitle,
    PartOfSpeech? partOfSpeech,
    List<WordTheme>? themes,
    DifficultyLevel? difficulty,
    MemoryStatus? status,
    int? reviewCount,
    int? correctStreak,
    double? easinessFactor,
    int? intervalDays,
    DateTime? createdAt,
    DateTime? lastReviewedAt,
    DateTime? nextReviewAt,
    String? memoryTechnique,
    String? rootAnalysis,
    List<String>? relatedWords,
    String? mnemonicStory,
    int? totalAttempts,
    int? correctAttempts,
    double? masteryScore,
  }) {
    return WordMemoryCard(
      id: id ?? this.id,
      word: word ?? this.word,
      meaning: meaning ?? this.meaning,
      pronunciation: pronunciation ?? this.pronunciation,
      exampleSentence: exampleSentence ?? this.exampleSentence,
      lessonNumber: lessonNumber ?? this.lessonNumber,
      lessonTitle: lessonTitle ?? this.lessonTitle,
      partOfSpeech: partOfSpeech ?? this.partOfSpeech,
      themes: themes ?? this.themes,
      difficulty: difficulty ?? this.difficulty,
      status: status ?? this.status,
      reviewCount: reviewCount ?? this.reviewCount,
      correctStreak: correctStreak ?? this.correctStreak,
      easinessFactor: easinessFactor ?? this.easinessFactor,
      intervalDays: intervalDays ?? this.intervalDays,
      createdAt: createdAt ?? this.createdAt,
      lastReviewedAt: lastReviewedAt ?? this.lastReviewedAt,
      nextReviewAt: nextReviewAt ?? this.nextReviewAt,
      memoryTechnique: memoryTechnique ?? this.memoryTechnique,
      rootAnalysis: rootAnalysis ?? this.rootAnalysis,
      relatedWords: relatedWords ?? this.relatedWords,
      mnemonicStory: mnemonicStory ?? this.mnemonicStory,
      totalAttempts: totalAttempts ?? this.totalAttempts,
      correctAttempts: correctAttempts ?? this.correctAttempts,
      masteryScore: masteryScore ?? this.masteryScore,
    );
  }

  /// 从JSON创建
  factory WordMemoryCard.fromJson(Map<String, dynamic> json) {
    return WordMemoryCard(
      id: json['id'] as String,
      word: json['word'] as String,
      meaning: json['meaning'] as String,
      pronunciation: json['pronunciation'] as String?,
      exampleSentence: json['exampleSentence'] as String?,
      lessonNumber: json['lessonNumber'] as int,
      lessonTitle: json['lessonTitle'] as String?,
      partOfSpeech: json['partOfSpeech'] != null
          ? PartOfSpeechExtension.fromString(json['partOfSpeech'] as String)
          : null,
      themes: (json['themes'] as List<dynamic>?)
              ?.map((e) => WordThemeExtension.fromString(e as String))
              .toList() ??
          const [],
      difficulty: json['difficulty'] != null
          ? DifficultyLevelExtension.fromString(json['difficulty'] as String)
          : DifficultyLevel.intermediate,
      status: MemoryStatus.values.firstWhere(
        (e) => e.toString() == json['status'],
        orElse: () => MemoryStatus.newWord,
      ),
      reviewCount: json['reviewCount'] as int? ?? 0,
      correctStreak: json['correctStreak'] as int? ?? 0,
      easinessFactor: (json['easinessFactor'] as num?)?.toDouble() ?? 2.5,
      intervalDays: json['intervalDays'] as int? ?? 1,
      createdAt: DateTime.parse(json['createdAt'] as String),
      lastReviewedAt: json['lastReviewedAt'] != null
          ? DateTime.parse(json['lastReviewedAt'] as String)
          : null,
      nextReviewAt: DateTime.parse(json['nextReviewAt'] as String),
      memoryTechnique: json['memoryTechnique'] as String?,
      rootAnalysis: json['rootAnalysis'] as String?,
      relatedWords: (json['relatedWords'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList(),
      mnemonicStory: json['mnemonicStory'] as String?,
      totalAttempts: json['totalAttempts'] as int? ?? 0,
      correctAttempts: json['correctAttempts'] as int? ?? 0,
      masteryScore: (json['masteryScore'] as num?)?.toDouble() ?? 0.0,
    );
  }

  /// 转换为JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'word': word,
      'meaning': meaning,
      'pronunciation': pronunciation,
      'exampleSentence': exampleSentence,
      'lessonNumber': lessonNumber,
      'lessonTitle': lessonTitle,
      'partOfSpeech': partOfSpeech?.toString().split('.').last,
      'themes': themes.map((t) => t.toString().split('.').last).toList(),
      'difficulty': difficulty.toString().split('.').last,
      'status': status.toString(),
      'reviewCount': reviewCount,
      'correctStreak': correctStreak,
      'easinessFactor': easinessFactor,
      'intervalDays': intervalDays,
      'createdAt': createdAt.toIso8601String(),
      'lastReviewedAt': lastReviewedAt?.toIso8601String(),
      'nextReviewAt': nextReviewAt.toIso8601String(),
      'memoryTechnique': memoryTechnique,
      'rootAnalysis': rootAnalysis,
      'relatedWords': relatedWords,
      'mnemonicStory': mnemonicStory,
      'totalAttempts': totalAttempts,
      'correctAttempts': correctAttempts,
      'masteryScore': masteryScore,
    };
  }

  /// 是否到期需要复习
  bool get isDue {
    return DateTime.now().isAfter(nextReviewAt);
  }

  /// 是否今天需要复习
  bool get isDueToday {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final reviewDate = DateTime(
      nextReviewAt.year,
      nextReviewAt.month,
      nextReviewAt.day,
    );
    return reviewDate.isBefore(today.add(const Duration(days: 1)));
  }

  /// 正确率
  double get accuracy {
    if (totalAttempts == 0) return 0.0;
    return (correctAttempts / totalAttempts) * 100;
  }

  @override
  String toString() {
    return 'WordMemoryCard(word: $word, status: $status, nextReview: $nextReviewAt)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is WordMemoryCard && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

/// 记忆状态枚举
enum MemoryStatus {
  newWord,      // 新词
  learning,     // 学习中
  reviewing,    // 复习中
  mastered,     // 已掌握
  forgotten,    // 已遗忘
}

/// 记忆状态扩展方法
extension MemoryStatusExtension on MemoryStatus {
  String get displayName {
    switch (this) {
      case MemoryStatus.newWord:
        return '新词';
      case MemoryStatus.learning:
        return '学习中';
      case MemoryStatus.reviewing:
        return '复习中';
      case MemoryStatus.mastered:
        return '已掌握';
      case MemoryStatus.forgotten:
        return '已遗忘';
    }
  }

  String get emoji {
    switch (this) {
      case MemoryStatus.newWord:
        return '🆕';
      case MemoryStatus.learning:
        return '📖';
      case MemoryStatus.reviewing:
        return '🔄';
      case MemoryStatus.mastered:
        return '⭐';
      case MemoryStatus.forgotten:
        return '❌';
    }
  }
}






