/// 错题记录模型
/// 
/// 记录学生答错的题目信息，用于错题本和薄弱点分析
class WrongAnswerRecord {
  final String id;                  // 唯一标识
  final String word;                // 单词
  final String correctAnswer;       // 正确答案
  final String userAnswer;          // 用户答案
  final DateTime timestamp;         // 答题时间
  final int wrongCount;            // 答错次数
  final String? exampleSentence;   // 例句
  final int lessonNumber;          // 来源课程
  final String? lessonTitle;       // 课程标题
  final String? geminiExplanation; // AI 生成的解释
  final bool isReviewed;           // 是否已复习
  final DateTime? lastReviewedAt;  // 最后复习时间

  const WrongAnswerRecord({
    required this.id,
    required this.word,
    required this.correctAnswer,
    required this.userAnswer,
    required this.timestamp,
    this.wrongCount = 1,
    this.exampleSentence,
    required this.lessonNumber,
    this.lessonTitle,
    this.geminiExplanation,
    this.isReviewed = false,
    this.lastReviewedAt,
  });

  /// 创建副本并更新某些字段
  WrongAnswerRecord copyWith({
    String? id,
    String? word,
    String? correctAnswer,
    String? userAnswer,
    DateTime? timestamp,
    int? wrongCount,
    String? exampleSentence,
    int? lessonNumber,
    String? lessonTitle,
    String? geminiExplanation,
    bool? isReviewed,
    DateTime? lastReviewedAt,
  }) {
    return WrongAnswerRecord(
      id: id ?? this.id,
      word: word ?? this.word,
      correctAnswer: correctAnswer ?? this.correctAnswer,
      userAnswer: userAnswer ?? this.userAnswer,
      timestamp: timestamp ?? this.timestamp,
      wrongCount: wrongCount ?? this.wrongCount,
      exampleSentence: exampleSentence ?? this.exampleSentence,
      lessonNumber: lessonNumber ?? this.lessonNumber,
      lessonTitle: lessonTitle ?? this.lessonTitle,
      geminiExplanation: geminiExplanation ?? this.geminiExplanation,
      isReviewed: isReviewed ?? this.isReviewed,
      lastReviewedAt: lastReviewedAt ?? this.lastReviewedAt,
    );
  }

  /// 增加错误次数
  WrongAnswerRecord incrementWrongCount() {
    return copyWith(
      wrongCount: wrongCount + 1,
      timestamp: DateTime.now(),
    );
  }

  /// 标记为已复习
  WrongAnswerRecord markAsReviewed() {
    return copyWith(
      isReviewed: true,
      lastReviewedAt: DateTime.now(),
    );
  }

  /// 从 JSON 创建
  factory WrongAnswerRecord.fromJson(Map<String, dynamic> json) {
    return WrongAnswerRecord(
      id: json['id'] as String,
      word: json['word'] as String,
      correctAnswer: json['correctAnswer'] as String,
      userAnswer: json['userAnswer'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      wrongCount: json['wrongCount'] as int? ?? 1,
      exampleSentence: json['exampleSentence'] as String?,
      lessonNumber: json['lessonNumber'] as int,
      lessonTitle: json['lessonTitle'] as String?,
      geminiExplanation: json['geminiExplanation'] as String?,
      isReviewed: json['isReviewed'] as bool? ?? false,
      lastReviewedAt: json['lastReviewedAt'] != null
          ? DateTime.parse(json['lastReviewedAt'] as String)
          : null,
    );
  }

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'word': word,
      'correctAnswer': correctAnswer,
      'userAnswer': userAnswer,
      'timestamp': timestamp.toIso8601String(),
      'wrongCount': wrongCount,
      'exampleSentence': exampleSentence,
      'lessonNumber': lessonNumber,
      'lessonTitle': lessonTitle,
      'geminiExplanation': geminiExplanation,
      'isReviewed': isReviewed,
      'lastReviewedAt': lastReviewedAt?.toIso8601String(),
    };
  }

  @override
  String toString() {
    return 'WrongAnswerRecord(word: $word, wrongCount: $wrongCount)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
  
    return other is WrongAnswerRecord &&
      other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

