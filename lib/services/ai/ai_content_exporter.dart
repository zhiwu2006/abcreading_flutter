import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';
import '../../models/lesson.dart';
import '../../providers/app_provider.dart';

/// AI 内容导出服务
/// 
/// 将学习内容导出为 Markdown 格式，供 Gemini AI 分析
class AIContentExporter {
  /// 导出单个课程内容
  /// 
  /// 包含课程正文、词汇、句子、练习题等完整内容
  Future<String> exportLesson({
    required Lesson lesson,
    bool includeVocabulary = true,
    bool includeSentences = true,
    bool includeQuestions = true,
  }) async {
    final buffer = StringBuffer();
    
    // 标题
    buffer.writeln('# Lesson ${lesson.lesson}: ${lesson.title}');
    buffer.writeln();
    
    // 课程信息
    buffer.writeln('## 📋 课程信息');
    buffer.writeln();
    buffer.writeln('| 属性 | 值 |');
    buffer.writeln('|------|------|');
    buffer.writeln('| 课程编号 | ${lesson.lesson} |');
    buffer.writeln('| 标题 | ${lesson.title} |');
    if (lesson.difficulty.isNotEmpty) {
      buffer.writeln('| 难度 | ${lesson.difficulty} |');
    }
    buffer.writeln('| 词汇数 | ${lesson.vocabulary.length} 个 |');
    buffer.writeln('| 句子数 | ${lesson.sentences.length} 个 |');
    buffer.writeln('| 问题数 | ${lesson.questions.length} 个 |');
    buffer.writeln();
    
    // 课程正文
    buffer.writeln('## 📖 课程正文');
    buffer.writeln();
    buffer.writeln(lesson.content);
    buffer.writeln();
    
    // 重点词汇
    if (includeVocabulary && lesson.vocabulary.isNotEmpty) {
      buffer.writeln('## 📝 重点词汇');
      buffer.writeln();
      
      for (var i = 0; i < lesson.vocabulary.length; i++) {
        final vocab = lesson.vocabulary[i];
        buffer.writeln('### ${i + 1}. **${vocab.word}**');
        buffer.writeln();
        
        if (vocab.pronunciation.isNotEmpty) {
          buffer.writeln('- **发音**: /${vocab.pronunciation}/');
        }
        
        if (vocab.partOfSpeech.isNotEmpty) {
          buffer.writeln('- **词性**: ${vocab.partOfSpeech}');
        }
        
        buffer.writeln('- **释义**: ${vocab.meaning}');
        
        if (vocab.examples.isNotEmpty) {
          buffer.writeln('- **例句**:');
          for (var example in vocab.examples) {
            buffer.writeln('  - $example');
          }
        }
        
        buffer.writeln();
      }
    }
    
    // 重点句子
    if (includeSentences && lesson.sentences.isNotEmpty) {
      buffer.writeln('## 💬 重点句子');
      buffer.writeln();
      
      for (var i = 0; i < lesson.sentences.length; i++) {
        final sentence = lesson.sentences[i];
        buffer.writeln('### ${i + 1}. ${sentence.text}');
        buffer.writeln();
        
        if (sentence.translation.isNotEmpty) {
          buffer.writeln('**翻译**: ${sentence.translation}');
          buffer.writeln();
        }
        
        if (sentence.type.isNotEmpty) {
          buffer.writeln('**类型**: ${sentence.type}');
          buffer.writeln();
        }
        
        if (sentence.explanation.isNotEmpty) {
          buffer.writeln('**解释**: ${sentence.explanation}');
          buffer.writeln();
        }
      }
    }
    
    // 练习题
    if (includeQuestions && lesson.questions.isNotEmpty) {
      buffer.writeln('## ❓ 练习题');
      buffer.writeln();
      
      for (var i = 0; i < lesson.questions.length; i++) {
        final question = lesson.questions[i];
        buffer.writeln('### 题目 ${i + 1}');
        buffer.writeln();
        buffer.writeln('**问题**: ${question.question}');
        buffer.writeln();
        
        if (question.options.isNotEmpty) {
          buffer.writeln('**选项**:');
          for (var option in question.options) {
            buffer.writeln('- $option');
          }
          buffer.writeln();
        }
        
        buffer.writeln('**答案**: ${question.answer}');
        buffer.writeln();
        
        if (question.explanation.isNotEmpty) {
          buffer.writeln('**解析**: ${question.explanation}');
          buffer.writeln();
        }
      }
    }
    
    // 底部信息
    buffer.writeln('---');
    buffer.writeln();
    buffer.writeln('*导出时间: ${DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now())}*');
    buffer.writeln('*导出来源: 英语学习 App*');
    
    return buffer.toString();
  }
  
  /// 导出用户学习进度
  /// 
  /// 包含完成情况、测试成绩、学习统计等
  Future<String> exportLearningProgress({
    required AppProvider provider,
  }) async {
    final buffer = StringBuffer();
    
    buffer.writeln('# 📊 学习进度报告');
    buffer.writeln();
    
    // 基本信息
    buffer.writeln('## 基本信息');
    buffer.writeln();
    buffer.writeln('| 属性 | 值 |');
    buffer.writeln('|------|------|');
    buffer.writeln('| 导出时间 | ${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())} |');
    buffer.writeln('| 当前课程 | Lesson ${provider.currentLessonIndex + 1} |');
    buffer.writeln('| 总课程数 | ${provider.lessons.length} |');
    buffer.writeln('| 完成进度 | ${((provider.currentLessonIndex + 1) / provider.lessons.length * 100).toStringAsFixed(1)}% |');
    buffer.writeln();
    
    // 课程完成情况
    buffer.writeln('## 课程完成情况');
    buffer.writeln();
    
    final currentIndex = provider.currentLessonIndex;
    final totalLessons = provider.lessons.length;
    
    if (currentIndex > 0) {
      buffer.writeln('### ✅ 已完成 (Lesson 1-$currentIndex)');
      buffer.writeln();
      for (var i = 0; i < currentIndex && i < provider.lessons.length; i++) {
        final lesson = provider.lessons[i];
        buffer.writeln('- Lesson ${lesson.lesson}: ${lesson.title}');
      }
      buffer.writeln();
    }
    
    if (currentIndex < totalLessons) {
      buffer.writeln('### 🔄 当前学习 (Lesson ${currentIndex + 1})');
      buffer.writeln();
      if (currentIndex < provider.lessons.length) {
        final currentLesson = provider.lessons[currentIndex];
        buffer.writeln('- Lesson ${currentLesson.lesson}: ${currentLesson.title}');
      }
      buffer.writeln();
    }
    
    if (currentIndex + 1 < totalLessons) {
      buffer.writeln('### ⏳ 待学习 (Lesson ${currentIndex + 2}-$totalLessons)');
      buffer.writeln();
      final remaining = totalLessons - currentIndex - 1;
      buffer.writeln('剩余 $remaining 课');
      buffer.writeln();
    }
    
    // 词汇统计
    buffer.writeln('## 词汇掌握情况');
    buffer.writeln();
    
    int totalVocab = 0;
    for (var i = 0; i <= currentIndex && i < provider.lessons.length; i++) {
      totalVocab += provider.lessons[i].vocabulary.length;
    }
    
    buffer.writeln('| 指标 | 数量 |');
    buffer.writeln('|------|------|');
    buffer.writeln('| 总词汇 | $totalVocab 个 |');
    buffer.writeln('| 课程平均 | ${currentIndex > 0 ? (totalVocab / (currentIndex + 1)).toStringAsFixed(1) : 0} 个/课 |');
    buffer.writeln();
    
    // 学习建议区域（供 AI 填充）
    buffer.writeln('## 🤖 AI 分析建议区');
    buffer.writeln();
    buffer.writeln('> 此区域可用于 Gemini AI 填充个性化分析和建议');
    buffer.writeln();
    buffer.writeln('### 学习亮点');
    buffer.writeln('[待 AI 分析]');
    buffer.writeln();
    buffer.writeln('### 需要改进');
    buffer.writeln('[待 AI 分析]');
    buffer.writeln();
    buffer.writeln('### 学习建议');
    buffer.writeln('[待 AI 分析]');
    buffer.writeln();
    
    // 底部信息
    buffer.writeln('---');
    buffer.writeln('*导出时间: ${DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now())}*');
    
    return buffer.toString();
  }
  
  /// 导出词汇表
  /// 
  /// 导出已学习的所有词汇
  Future<String> exportVocabulary({
    required List<Lesson> lessons,
    int? upToLessonIndex,
  }) async {
    final buffer = StringBuffer();
    
    buffer.writeln('# 📚 已学词汇表');
    buffer.writeln();
    
    // 收集词汇
    final allVocabulary = <Vocabulary>[];
    final endIndex = upToLessonIndex ?? lessons.length;
    
    for (var i = 0; i < endIndex && i < lessons.length; i++) {
      allVocabulary.addAll(lessons[i].vocabulary);
    }
    
    // 统计信息
    buffer.writeln('## 统计信息');
    buffer.writeln();
    buffer.writeln('| 指标 | 值 |');
    buffer.writeln('|------|------|');
    buffer.writeln('| 总词汇 | ${allVocabulary.length} 个 |');
    buffer.writeln('| 来源课程 | Lesson 1-$endIndex |');
    buffer.writeln('| 导出时间 | ${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())} |');
    buffer.writeln();
    
    // 按字母分组
    final grouped = <String, List<Vocabulary>>{};
    for (var vocab in allVocabulary) {
      final firstLetter = vocab.word.isNotEmpty 
          ? vocab.word[0].toUpperCase() 
          : '#';
      grouped.putIfAbsent(firstLetter, () => []).add(vocab);
    }
    
    // 排序字母
    final sortedLetters = grouped.keys.toList()..sort();
    
    // 输出词汇
    for (var letter in sortedLetters) {
      buffer.writeln('## $letter');
      buffer.writeln();
      
      final vocabList = grouped[letter]!;
      for (var vocab in vocabList) {
        buffer.writeln('### ${vocab.word}');
        buffer.writeln();
        
        if (vocab.pronunciation.isNotEmpty) {
          buffer.writeln('- **发音**: /${vocab.pronunciation}/');
        }
        
        if (vocab.partOfSpeech.isNotEmpty) {
          buffer.writeln('- **词性**: ${vocab.partOfSpeech}');
        }
        
        buffer.writeln('- **释义**: ${vocab.meaning}');
        
        if (vocab.examples.isNotEmpty) {
          buffer.writeln('- **例句**:');
          for (var example in vocab.examples) {
            buffer.writeln('  - $example');
          }
        }
        
        buffer.writeln();
      }
    }
    
    // 底部信息
    buffer.writeln('---');
    buffer.writeln('*导出时间: ${DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now())}*');
    
    return buffer.toString();
  }
  
  /// 保存内容到文件
  /// 
  /// 返回保存的文件路径
  Future<String> saveToFile({
    required String content,
    required String filename,
  }) async {
    try {
      // 获取文档目录
      final directory = await getApplicationDocumentsDirectory();
      final exportsDir = Directory('${directory.path}/exports');
      
      // 确保目录存在
      if (!await exportsDir.exists()) {
        await exportsDir.create(recursive: true);
      }
      
      // 创建文件
      final file = File('${exportsDir.path}/$filename');
      await file.writeAsString(content);
      
      return file.path;
    } catch (e) {
      throw Exception('保存文件失败: $e');
    }
  }
  
  /// 生成文件名
  String generateFilename({
    required String type,
    String? identifier,
  }) {
    final date = DateTime.now();
    final dateStr = DateFormat('yyyy_MM_dd').format(date);
    final timeStr = DateFormat('HHmmss').format(date);
    
    if (identifier != null && identifier.isNotEmpty) {
      return '${type}_${identifier}_$dateStr.md';
    } else {
      return '${type}_${dateStr}_$timeStr.md';
    }
  }
  
  /// 获取导出目录
  Future<Directory> getExportsDirectory() async {
    final directory = await getApplicationDocumentsDirectory();
    final exportsDir = Directory('${directory.path}/exports');
    
    if (!await exportsDir.exists()) {
      await exportsDir.create(recursive: true);
    }
    
    return exportsDir;
  }
  
  /// 列出所有导出文件
  Future<List<FileSystemEntity>> listExportedFiles() async {
    final exportsDir = await getExportsDirectory();
    final files = exportsDir.listSync();
    
    // 按修改时间倒序排序
    files.sort((a, b) {
      final aStat = a.statSync();
      final bStat = b.statSync();
      return bStat.modified.compareTo(aStat.modified);
    });
    
    return files;
  }
}

