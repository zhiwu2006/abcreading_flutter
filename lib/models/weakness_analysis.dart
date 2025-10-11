/// 学习建议模型
class StudyRecommendation {
  final String title;         // 建议标题
  final String description;   // 详细说明
  final int priority;        // 优先级 (1-5)

  const StudyRecommendation({
    required this.title,
    required this.description,
    required this.priority,
  });

  factory StudyRecommendation.fromJson(Map<String, dynamic> json) {
    return StudyRecommendation(
      title: json['title'] as String,
      description: json['description'] as String,
      priority: json['priority'] as int,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'description': description,
      'priority': priority,
    };
  }
}

/// 薄弱点分析模型
/// 
/// 存储 AI 分析的学习薄弱环节和建议
class WeaknessAnalysis {
  final List<String> weakWords;                  // 薄弱单词列表
  final Map<String, int> categoryWeakness;       // 类别薄弱程度 (词性 -> 错误次数)
  final String aiAnalysis;                       // AI 生成的分析文本
  final List<StudyRecommendation> recommendations;  // 学习建议
  final DateTime generatedAt;                    // 生成时间

  const WeaknessAnalysis({
    required this.weakWords,
    required this.categoryWeakness,
    required this.aiAnalysis,
    required this.recommendations,
    required this.generatedAt,
  });

  /// 获取最薄弱的类别
  String? get weakestCategory {
    if (categoryWeakness.isEmpty) return null;
    
    var maxEntry = categoryWeakness.entries.first;
    for (var entry in categoryWeakness.entries) {
      if (entry.value > maxEntry.value) {
        maxEntry = entry;
      }
    }
    
    return maxEntry.key;
  }

  /// 获取总错误次数
  int get totalErrors {
    return categoryWeakness.values.fold(0, (sum, count) => sum + count);
  }

  /// 从 JSON 创建
  factory WeaknessAnalysis.fromJson(Map<String, dynamic> json) {
    return WeaknessAnalysis(
      weakWords: (json['weakWords'] as List<dynamic>)
          .map((e) => e as String)
          .toList(),
      categoryWeakness: (json['categoryWeakness'] as Map<String, dynamic>)
          .map((key, value) => MapEntry(key, value as int)),
      aiAnalysis: json['aiAnalysis'] as String,
      recommendations: (json['recommendations'] as List<dynamic>)
          .map((e) => StudyRecommendation.fromJson(e as Map<String, dynamic>))
          .toList(),
      generatedAt: DateTime.parse(json['generatedAt'] as String),
    );
  }

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'weakWords': weakWords,
      'categoryWeakness': categoryWeakness,
      'aiAnalysis': aiAnalysis,
      'recommendations': recommendations.map((r) => r.toJson()).toList(),
      'generatedAt': generatedAt.toIso8601String(),
    };
  }
}

