/// 题目反馈模型
/// 
/// 存储 AI 生成的答题反馈和解析
class QuestionFeedback {
  final String word;              // 单词
  final String correctAnswer;     // 正确答案
  final String explanation;       // AI 生成的解释
  final bool isCorrect;          // 是否答对
  final List<String> examples;    // 例句列表
  final String? memoryTip;       // 记忆技巧
  final DateTime generatedAt;    // 生成时间

  const QuestionFeedback({
    required this.word,
    required this.correctAnswer,
    required this.explanation,
    required this.isCorrect,
    this.examples = const [],
    this.memoryTip,
    required this.generatedAt,
  });

  /// 从 JSON 创建
  factory QuestionFeedback.fromJson(Map<String, dynamic> json) {
    return QuestionFeedback(
      word: json['word'] as String,
      correctAnswer: json['correctAnswer'] as String,
      explanation: json['explanation'] as String,
      isCorrect: json['isCorrect'] as bool,
      examples: (json['examples'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ?? [],
      memoryTip: json['memoryTip'] as String?,
      generatedAt: DateTime.parse(json['generatedAt'] as String),
    );
  }

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'word': word,
      'correctAnswer': correctAnswer,
      'explanation': explanation,
      'isCorrect': isCorrect,
      'examples': examples,
      'memoryTip': memoryTip,
      'generatedAt': generatedAt.toIso8601String(),
    };
  }
}

