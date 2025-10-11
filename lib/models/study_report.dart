import '../services/ai/gemini_test_generator.dart';

/// 学习报告模型
/// 
/// 存储测试结束后 AI 生成的学习分析报告
class StudyReport {
  final int totalQuestions;         // 总题数
  final int correctAnswers;         // 正确题数
  final Duration testDuration;      // 测试时长
  final DifficultyLevel finalDifficulty;  // 最终难度
  final String summary;             // AI 生成的总结
  final List<String> strengths;     // 学习亮点
  final List<String> improvements;  // 改进建议
  final String nextSteps;           // 下一步计划
  final DateTime generatedAt;       // 生成时间

  const StudyReport({
    required this.totalQuestions,
    required this.correctAnswers,
    required this.testDuration,
    required this.finalDifficulty,
    required this.summary,
    required this.strengths,
    required this.improvements,
    required this.nextSteps,
    required this.generatedAt,
  });

  /// 计算正确率
  double get accuracy => correctAnswers / totalQuestions * 100;

  /// 计算错题数
  int get wrongAnswers => totalQuestions - correctAnswers;

  /// 获取等级评价
  String get grade {
    if (accuracy >= 90) return '优秀';
    if (accuracy >= 80) return '良好';
    if (accuracy >= 70) return '中等';
    if (accuracy >= 60) return '及格';
    return '需努力';
  }

  /// 从 JSON 创建
  factory StudyReport.fromJson(Map<String, dynamic> json) {
    return StudyReport(
      totalQuestions: json['totalQuestions'] as int,
      correctAnswers: json['correctAnswers'] as int,
      testDuration: Duration(seconds: json['testDurationSeconds'] as int),
      finalDifficulty: DifficultyLevel.values[json['finalDifficulty'] as int],
      summary: json['summary'] as String,
      strengths: (json['strengths'] as List<dynamic>)
          .map((e) => e as String)
          .toList(),
      improvements: (json['improvements'] as List<dynamic>)
          .map((e) => e as String)
          .toList(),
      nextSteps: json['nextSteps'] as String,
      generatedAt: DateTime.parse(json['generatedAt'] as String),
    );
  }

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'totalQuestions': totalQuestions,
      'correctAnswers': correctAnswers,
      'testDurationSeconds': testDuration.inSeconds,
      'finalDifficulty': finalDifficulty.index,
      'summary': summary,
      'strengths': strengths,
      'improvements': improvements,
      'nextSteps': nextSteps,
      'generatedAt': generatedAt.toIso8601String(),
    };
  }
}

