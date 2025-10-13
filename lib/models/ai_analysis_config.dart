import 'lesson.dart';

/// AI 分析配置
/// 用于封装分析所需的课程和选项配置
class AIAnalysisConfig {
  final List<Lesson> lessons;         // 选中的课程列表
  final bool includeVocabulary;       // 是否包含词汇
  final bool includeSentences;        // 是否包含句子
  final String lessonInfo;            // 课程信息描述
  
  const AIAnalysisConfig({
    required this.lessons,
    required this.includeVocabulary,
    required this.includeSentences,
    required this.lessonInfo,
  });
  
  /// 获取课程数量
  int get lessonCount => lessons.length;
  
  /// 是否为单课程
  bool get isSingleLesson => lessons.length == 1;
  
  /// 获取课程标识符（用于文件命名等）
  String get identifier {
    if (isSingleLesson) {
      return lessons.first.lesson.toString();
    }
    return '${lessons.first.lesson}-${lessons.last.lesson}';
  }
  
  /// 获取导出类型
  String get exportType {
    return isSingleLesson ? 'lesson' : 'lessons';
  }
}

