import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:share_plus/share_plus.dart';
import '../../../models/lesson.dart';
import '../../../services/ai/ai_content_exporter.dart';
import '../../../services/gemini_service.dart';
import '../../../services/ai/ai_analysis_history_service.dart';
import '../common/app_snackbar.dart';
import '../../themes/app_colors.dart';
import 'ai_analysis_history_dialog.dart';

/// AI 内容导出和分析对话框
/// 支持多课程选择和内容自定义
class AIExportDialog extends StatefulWidget {
  final List<Lesson> allLessons;  // 所有可用课程
  final Lesson currentLesson;     // 当前课程（默认选中）
  
  const AIExportDialog({
    super.key,
    required this.allLessons,
    required this.currentLesson,
  });
  
  @override
  State<AIExportDialog> createState() => _AIExportDialogState();
}

class _AIExportDialogState extends State<AIExportDialog> {
  // 内容选择
  bool _includeVocabulary = true;
  bool _includeSentences = true;
  bool _isExporting = false;
  
  // 课程选择
  late Set<int> _selectedLessonNumbers;  // 选中的课程编号
  bool _showAllLessons = false;          // 是否显示全部课程列表
  
  final _exporter = AIContentExporter();
  final _geminiService = GeminiService();
  
  @override
  void initState() {
    super.initState();
    // 默认选中当前课程
    _selectedLessonNumbers = {widget.currentLesson.lesson};
  }
  
  // 获取选中的课程列表
  List<Lesson> get _selectedLessons {
    return widget.allLessons
        .where((lesson) => _selectedLessonNumbers.contains(lesson.lesson))
        .toList()
      ..sort((a, b) => a.lesson.compareTo(b.lesson));
  }
  
  // 计算总统计
  int get _totalWords {
    return _selectedLessons.fold(0, (sum, lesson) => sum + lesson.content.length);
  }
  
  int get _totalVocabulary {
    return _selectedLessons.fold(0, (sum, lesson) => sum + lesson.vocabulary.length);
  }
  
  int get _totalSentences {
    return _selectedLessons.fold(0, (sum, lesson) => sum + lesson.sentences.length);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.psychology, color: AppColors.primary),
          const SizedBox(width: 8),
          const Text('AI 课程分析助手'),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 课程选择部分
              _buildLessonSelection(),
              
              const SizedBox(height: 16),
              
              // 内容选择部分
              _buildContentSelection(),
              
              const SizedBox(height: 12),
              
              // 统计信息
              _buildStatistics(),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isExporting ? null : () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        TextButton.icon(
          onPressed: _isExporting || _selectedLessonNumbers.isEmpty ? null : _exportOnly,
          icon: const Icon(Icons.file_download, size: 18),
          label: const Text('仅导出'),
        ),
        ElevatedButton.icon(
          onPressed: _isExporting || _selectedLessonNumbers.isEmpty ? null : _exportAndAnalyze,
          icon: const Icon(Icons.auto_awesome, size: 18),
          label: const Text('AI 分析'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
  
  /// 构建课程选择区域
  Widget _buildLessonSelection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              '📚 选择课程',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: Colors.black87,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '(已选 ${_selectedLessonNumbers.length} 课)',
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey[600],
              ),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () {
                setState(() => _showAllLessons = !_showAllLessons);
              },
              icon: Icon(
                _showAllLessons ? Icons.expand_less : Icons.expand_more,
                size: 18,
              ),
              label: Text(_showAllLessons ? '收起' : '展开'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
            ),
          ],
        ),
        
        const SizedBox(height: 8),
        
        // 当前选中的课程摘要
        if (!_showAllLessons) _buildSelectedLessonsSummary(),
        
        // 完整课程列表
        if (_showAllLessons) _buildAllLessonsList(),
        
        // 快速操作按钮
        if (_showAllLessons) _buildQuickActions(),
      ],
    );
  }
  
  /// 构建选中课程摘要
  Widget _buildSelectedLessonsSummary() {
    if (_selectedLessonNumbers.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Text(
          '请选择至少一个课程',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }
    
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blue[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.blue[200]!),
      ),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: _selectedLessons.map((lesson) {
          return Chip(
            label: Text(
              'Lesson ${lesson.lesson}',
              style: const TextStyle(fontSize: 12),
            ),
            deleteIcon: const Icon(Icons.close, size: 16),
            onDeleted: () {
              setState(() {
                _selectedLessonNumbers.remove(lesson.lesson);
              });
            },
            backgroundColor: Colors.blue[100],
            padding: const EdgeInsets.symmetric(horizontal: 4),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          );
        }).toList(),
      ),
    );
  }
  
  /// 构建完整课程列表
  Widget _buildAllLessonsList() {
    return Container(
      constraints: const BoxConstraints(maxHeight: 300),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey[300]!),
        borderRadius: BorderRadius.circular(8),
      ),
      child: ListView.builder(
        shrinkWrap: true,
        itemCount: widget.allLessons.length,
        itemBuilder: (context, index) {
          final lesson = widget.allLessons[index];
          final isSelected = _selectedLessonNumbers.contains(lesson.lesson);
          final isCurrent = lesson.lesson == widget.currentLesson.lesson;
          
          return CheckboxListTile(
            title: Row(
              children: [
                Text(
                  'Lesson ${lesson.lesson}',
                  style: TextStyle(
                    fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                    color: isCurrent ? AppColors.primary : null,
                  ),
                ),
                if (isCurrent) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      '当前',
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            subtitle: Text(
              lesson.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
            value: isSelected,
            onChanged: (value) {
              setState(() {
                if (value == true) {
                  _selectedLessonNumbers.add(lesson.lesson);
                } else {
                  _selectedLessonNumbers.remove(lesson.lesson);
                }
              });
            },
            dense: true,
            activeColor: AppColors.primary,
            controlAffinity: ListTileControlAffinity.leading,
          );
        },
      ),
    );
  }
  
  /// 构建快速操作按钮
  Widget _buildQuickActions() {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _selectedLessonNumbers = widget.allLessons
                      .map((lesson) => lesson.lesson)
                      .toSet();
                });
              },
              icon: const Icon(Icons.select_all, size: 16),
              label: const Text('全选', style: TextStyle(fontSize: 12)),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _selectedLessonNumbers.clear();
                });
              },
              icon: const Icon(Icons.clear_all, size: 16),
              label: const Text('清空', style: TextStyle(fontSize: 12)),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _selectedLessonNumbers = {widget.currentLesson.lesson};
                });
              },
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('重置', style: TextStyle(fontSize: 12)),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  /// 构建内容选择区域
  Widget _buildContentSelection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '📝 选择内容',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 8),
        CheckboxListTile(
          title: const Text('课程正文'),
          subtitle: const Text('包含完整课程内容（必选）'),
          value: true,
          onChanged: null, // 必选项
          dense: true,
          activeColor: AppColors.primary,
          controlAffinity: ListTileControlAffinity.leading,
        ),
        CheckboxListTile(
          title: const Text('重点词汇'),
          subtitle: const Text('包含词性、释义和用法'),
          value: _includeVocabulary,
          onChanged: (value) {
            setState(() => _includeVocabulary = value ?? true);
          },
          dense: true,
          activeColor: AppColors.primary,
          controlAffinity: ListTileControlAffinity.leading,
        ),
        CheckboxListTile(
          title: const Text('重点句子'),
          subtitle: const Text('包含句子和解释说明'),
          value: _includeSentences,
          onChanged: (value) {
            setState(() => _includeSentences = value ?? true);
          },
          dense: true,
          activeColor: AppColors.primary,
          controlAffinity: ListTileControlAffinity.leading,
        ),
      ],
    );
  }
  
  /// 构建统计信息
  Widget _buildStatistics() {
    if (_selectedLessonNumbers.isEmpty) {
      return const SizedBox.shrink();
    }
    
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.green[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.analytics, size: 16, color: Colors.green[700]),
              const SizedBox(width: 6),
              Text(
                '提交内容统计',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: Colors.green[700],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatItem('课程', '${_selectedLessonNumbers.length}课', Icons.menu_book),
              _buildStatItem('正文', '$_totalWords字', Icons.article),
              if (_includeVocabulary)
                _buildStatItem('词汇', '$_totalVocabulary个', Icons.bookmark),
              if (_includeSentences)
                _buildStatItem('句子', '$_totalSentences个', Icons.format_quote),
            ],
          ),
        ],
      ),
    );
  }
  
  Widget _buildStatItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, size: 16, color: Colors.green[700]),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
            color: Colors.green[900],
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.green[700],
          ),
        ),
      ],
    );
  }
  
  /// 仅导出内容
  Future<void> _exportOnly() async {
    setState(() => _isExporting = true);
    
    try {
      // 生成内容（支持多课程）
      final content = await _exportMultipleLessons();
      
      // 保存文件
      final identifier = _selectedLessonNumbers.length == 1
          ? _selectedLessons.first.lesson.toString()
          : '${_selectedLessons.first.lesson}-${_selectedLessons.last.lesson}';
      final filename = _exporter.generateFilename(
        type: _selectedLessonNumbers.length == 1 ? 'lesson' : 'lessons',
        identifier: identifier,
      );
      final filepath = await _exporter.saveToFile(
        content: content,
        filename: filename,
      );
      
      if (!mounted) return;
      
      // 显示成功消息
      Navigator.pop(context);
      AppSnackBar.showSuccess(
        context,
        '已导出到: $filename',
        duration: const Duration(seconds: 3),
      );
      
      // 询问是否分享
      final shouldShare = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('导出成功'),
          content: Text('文件已保存到:\n$filepath\n\n是否要分享此文件？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('稍后'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('分享'),
            ),
          ],
        ),
      );
      
      if (shouldShare == true) {
        await Share.shareXFiles([XFile(filepath)]);
      }
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      AppSnackBar.showError(context, '导出失败: $e');
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }
  
  /// 导出多个课程内容
  Future<String> _exportMultipleLessons() async {
    final buffer = StringBuffer();
    
    // 添加总标题
    if (_selectedLessonNumbers.length > 1) {
      buffer.writeln('# 📚 多课程联合内容');
      buffer.writeln();
      buffer.writeln('## 📋 总体信息');
      buffer.writeln();
      buffer.writeln('| 属性 | 值 |');
      buffer.writeln('|------|------|');
      buffer.writeln('| 课程数量 | ${_selectedLessons.length} 课 |');
      buffer.writeln('| 课程范围 | Lesson ${_selectedLessons.first.lesson} - ${_selectedLessons.last.lesson} |');
      buffer.writeln('| 总词汇数 | $_totalVocabulary 个 |');
      buffer.writeln('| 总句子数 | $_totalSentences 个 |');
      buffer.writeln();
      buffer.writeln('---');
      buffer.writeln();
    }
    
    // 逐个导出每个课程
    for (var i = 0; i < _selectedLessons.length; i++) {
      final lesson = _selectedLessons[i];
      
      if (i > 0) {
        buffer.writeln();
        buffer.writeln('---');
        buffer.writeln();
      }
      
      final lessonContent = await _exporter.exportLesson(
        lesson: lesson,
        includeVocabulary: _includeVocabulary,
        includeSentences: _includeSentences,
        includeQuestions: false,  // 不包含练习题
      );
      
      buffer.write(lessonContent);
    }
    
    return buffer.toString();
  }
  
  /// 导出并进行 AI 分析
  Future<void> _exportAndAnalyze() async {
    setState(() => _isExporting = true);
    
    BuildContext? loadingDialogContext;
    BuildContext? navigatorContext;
    
    try {
      // 1. 保存导航器的 context（用于后续显示结果对话框）
      navigatorContext = Navigator.of(context, rootNavigator: true).context;
      print('📍 保存 Navigator Context: ${navigatorContext.mounted}');
      
      // 2. 生成内容（支持多课程）
      final content = await _exportMultipleLessons();
      
      // 3. 保存文件
      final identifier = _selectedLessonNumbers.length == 1
          ? _selectedLessons.first.lesson.toString()
          : '${_selectedLessons.first.lesson}-${_selectedLessons.last.lesson}';
      final filename = _exporter.generateFilename(
        type: _selectedLessonNumbers.length == 1 ? 'lesson' : 'lessons',
        identifier: identifier,
      );
      await _exporter.saveToFile(
        content: content,
        filename: filename,
      );
      
      if (!mounted) return;
      
      // 4. 关闭导出选项对话框
      Navigator.pop(context);
      print('✅ 导出选项对话框已关闭');
      
      // 等待一帧，确保对话框完全关闭
      await Future.delayed(const Duration(milliseconds: 100));
      
      // 5. 准备流式分析提示词
      final prompt = _buildAnalysisPrompt(content);
      final lessonInfo = _selectedLessonNumbers.length == 1
          ? 'Lesson ${_selectedLessons.first.lesson}: ${_selectedLessons.first.title}'
          : 'Lesson ${_selectedLessons.first.lesson}-${_selectedLessons.last.lesson} (共${_selectedLessons.length}课)';
      
      print('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
      print('🧠 开始流式 AI 分析');
      print('📚 分析课程: $lessonInfo');
      print('📊 内容长度: ${content.length} 字符');
      print('🤖 使用模型: gemini-2.5-flash (速度优化版)');
      print('🎬 实时显示分析结果');
      print('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
      
      // 6. 直接显示流式分析结果对话框
      print('🔍 准备显示流式分析对话框，navigatorContext 状态: ${navigatorContext?.mounted}');
      
      if (navigatorContext == null || !navigatorContext!.mounted) {
        print('❌ Navigator Context 无效，无法显示对话框');
        return;
      }
      
      try {
        showDialog(
          context: navigatorContext!,
          barrierDismissible: false,
          builder: (context) => _AIAnalysisStreamDialog(
            lessonInfo: lessonInfo,
            analysisStream: _geminiService.queryTextStream(
              prompt,
              model: 'gemini-2.5-flash', // 使用 Flash 模型提升速度
            ),
          ),
        );
        print('✅ 流式分析对话框已显示');
      } catch (e) {
        print('❌ 显示流式分析对话框失败: $e');
      }
    } catch (e, stackTrace) {
      print('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
      print('❌ AI 分析错误');
      print('错误信息: $e');
      print('堆栈追踪:');
      print(stackTrace);
      print('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
      
      // 关闭加载对话框（如果还在显示）
      if (loadingDialogContext != null && loadingDialogContext!.mounted) {
        try {
          Navigator.of(loadingDialogContext!).pop();
        } catch (popError) {
          print('关闭加载对话框失败: $popError');
        }
      }
      
      // 显示错误信息（使用 navigatorContext 如果可用）
      String errorMessage = 'AI 分析失败';
      if (e.toString().contains('API Key')) {
        errorMessage = '请先在设置中配置 Gemini API Key';
      } else if (e.toString().contains('网络')) {
        errorMessage = '网络连接失败，请检查网络设置';
      } else if (e.toString().contains('超时')) {
        errorMessage = '请求超时，请稍后重试';
      } else if (e.toString().contains('API 请求失败')) {
        errorMessage = 'API 调用失败，请检查 API Key 是否正确';
      } else {
        errorMessage = 'AI 分析失败: ${e.toString()}';
      }
      
      // 优先使用 navigatorContext，如果不可用则尝试 widget context
      if (navigatorContext != null && navigatorContext!.mounted) {
        print('✅ 使用 navigatorContext 显示错误');
        AppSnackBar.showError(navigatorContext!, errorMessage);
      } else if (mounted && context.mounted) {
        print('✅ 使用 widget context 显示错误');
        AppSnackBar.showError(context, errorMessage);
      } else {
        print('❌ 无可用的 Context 显示错误信息');
      }
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }
  
  /// 构建 AI 分析的 Prompt
  String _buildAnalysisPrompt(String content) {
    return '''
请作为一位专业且富有经验的英语老师，深度分析以下课程内容，提供详细、系统、易读的教学指导。

课程内容：
$content

---

请按照以下结构进行详细分析：

## 📖 第一部分：全文内容详解

请逐段详细讲解课文内容，要求：

1. **逐段解析**：按照课文的段落顺序，详细讲解每段的意思
2. **段落缩进**：每个段落的正文内容开头必须添加两个全角空格（　　）作为首行缩进
3. **标注重点词汇**：在讲解过程中，把重点词汇用加粗+括号标注，格式：**单词**（中文释义）
4. **语境说明**：说明每个重点词汇在当前语境下的具体含义
5. **连贯性**：确保讲解流畅自然，像给学生面对面讲课一样
6. **增加emoji**：适当使用emoji（💡、✨、🎯、📌、🔍、🌟等）让内容更生动

**示例格式**：

### 📝 第一段
　　课文开篇介绍了主人公的 **background**（背景）💡。他出生在一个 **rural**（乡村的）地区的小 **village**（村庄）里。从小他就对 **nature**（自然）充满了好奇✨。这段主要通过描写环境来 **establish**（建立）人物的基本信息。

📌 **注意**：**rural** 这个词强调的是"乡村特征"，与 urban（城市的）相对。**establish** 在这里不是"建立机构"的意思，而是"确立、奠定"。

### 📝 第二段
　　随着时间的推移，主人公开始 **explore**（探索）周围的世界...

**要求**：
- ✅ 每段都要详细讲解，不要遗漏
- ✅ 每个段落正文的开头必须添加两个全角空格（　　）进行首行缩进
- ✅ 重点词汇必须用 **加粗** 并附上（中文释义）
- ✅ 适当使用emoji让内容更生动（如：💡、✨、🎯、📌、🔍、🌟等）
- ✅ 适当补充语境说明和注意事项
- ✅ 使用自然流畅的语言，像老师在课堂上讲解一样

---

## 📚 第二部分：重点词汇深度解析

现在对第一部分中标注的重点词汇进行详细展开，每个词汇包含：

**格式要求**：

### ⭐ 词汇1：**单词** 
- 📖 **词性**：n./v./adj./adv. 等
- 🔊 **音标**：/音标/ （如果重要的话）
- 💡 **基本释义**：中英文对照
- 📝 **文中用法**：引用原句 "..."，说明在本课中的具体含义
- 🔗 **常见搭配**：列举 3-5 个常用搭配
- ✍️ **例句**：给出 2-3 个实用例句（中英对照）
- ⚠️ **易错点**：如果有容易混淆或误用的情况，特别说明

### ⭐ 词汇2：**单词**
...（同上格式）

**示例**：

### ⭐ 词汇：**explore** 🔍
- 📖 **词性**：v. 动词
- 🔊 **音标**：/ɪkˈsplɔːr/
- 💡 **基本释义**：探索、探险、考察
- 📝 **文中用法**："He began to **explore** the surrounding areas."（他开始探索周围的地区。）在本课中强调的是"主动探索未知领域"的意思。
- 🔗 **常见搭配**：
  • explore opportunities（探索机会）✨
  • explore possibilities（探索可能性）✨
  • explore the city（探索城市）✨
  • explore new ideas（探索新想法）✨
- ✍️ **例句**：
  1. "Scientists are exploring ways to reduce pollution."（科学家们正在探索减少污染的方法。）
  2. "We spent the day exploring the old town."（我们花了一天时间探索老城区。）
- ⚠️ **易错点**：不要与 explode（爆炸）混淆，注意拼写差异

**要求**：
- ✅ 选择 10-20 个最重要的词汇进行深度解析
- ✅ 每个词汇的讲解要详细、实用
- ✅ 提供的例句要贴近实际使用场景
- ✅ 标注易错点和学习建议
- ✅ 为每个词汇添加合适的emoji让内容更生动

---

## 🎯 第三部分：重点句型与语法解析

深入分析课文中的重要句型和语法结构：

**格式要求**：

### 📝 句型/语法点 1：【句型名称】🔥

**📌 原句引用**：
"引用课文中的完整句子"

**🔍 结构分析**：
- 句型结构：主语 + 谓语 + ...（标注句子成分）
- 语法要点：说明使用了什么语法（时态、语态、从句等）
- 功能说明：这个句型在交流中的作用

**💡 详细讲解**：
　　（详细解释这个句型/语法的用法、规则、注意事项。记得段落开头添加两个全角空格缩进）

**✨ 类似句型**：
1. 例句1（中英对照）
2. 例句2（中英对照）
3. 例句3（中英对照）

**⚠️ 常见错误**：
❌ 错误示例
✅ 正确示例
说明：...

### 📝 句型/语法点 2：【句型名称】🔥
...（同上格式）

**示例**：

### 📝 句型 1：【现在完成进行时】⏰

**📌 原句引用**：
"He has been exploring the forest for three years."

**🔍 结构分析**：
- 句型结构：主语(He) + have/has been + 动词-ing(exploring) + 其他成分
- 语法要点：现在完成进行时，强调动作从过去开始，一直持续到现在，并可能继续
- 功能说明：表达长时间持续的动作和状态

**💡 详细讲解**：
　　现在完成进行时由 "have/has been + 动词-ing" 构成，用于：
1. 强调动作的持续性（一直在做某事）⏳
2. 说明动作的时间跨度（for/since）📅
3. 暗示动作可能继续进行 🔄

　　与现在完成时的区别：
- 现在完成时强调结果："I have read the book."（我读过这本书 - 强调读完了）✅
- 现在完成进行时强调过程："I have been reading the book."（我一直在读这本书 - 强调持续的阅读过程）🔄

**✨ 类似句型**：
1. "She has been studying English for five years."（她学英语已经五年了。）
2. "They have been working on this project since January."（他们从一月份就开始做这个项目了。）
3. "I have been waiting for you for an hour."（我已经等你一个小时了。）

**⚠️ 常见错误**：
❌ He has been explore the forest...
✅ He has been exploring the forest...
说明：动词必须用 -ing 形式

❌ He is exploring the forest for three years.
✅ He has been exploring the forest for three years.
说明：有明确时间跨度（for three years）时，要用完成进行时，不能用现在进行时

**要求**：
- ✅ 选择 5-10 个最重要的句型和语法点
- ✅ 每个语法点都要引用原句并详细讲解
- ✅ 讲解部分的段落也要添加两个全角空格（　　）进行首行缩进
- ✅ 提供足够的例句和错误示例
- ✅ 说明实际应用场景
- ✅ 使用emoji让内容更生动（🔥、⏰、💡、🔍、✨等）

---

## 💡 第四部分：学习建议与易错提醒

### 🎓 学习建议
　　为帮助学生更有效地掌握本课内容，提供以下学习策略：

1. **学习顺序** 📋：建议先...，然后...
2. **记忆方法** 🧠：重点词汇可以通过...方法记忆
3. **练习重点** 🎯：重点练习...句型/语法
4. **应用场景** 💬：本课内容适用于...场合
5. **复习计划** 📅：建议第1天、第3天、第7天进行复习

### ⚠️ 易错提醒
　　列出学习本课时需要特别注意的易错点：

- ⚡ **易混淆词汇**：列出容易混淆的词汇对比
  - 词汇A vs 词汇B：区别是...
  - 词汇C vs 词汇D：区别是...

- ⚡ **发音难点** 🔊：指出容易读错的单词
  - **单词1**：注意...
  - **单词2**：注意...

- ⚡ **语法陷阱** 📐：说明容易出错的语法点
  - 时态使用：注意...
  - 介词搭配：注意...

- ⚡ **文化差异** 🌍：提醒文化背景知识
  - 文化点1：...
  - 文化点2：...

---

## ✨ 输出格式总要求

1. ✅ 使用清晰的 Markdown 格式
2. ✅ **重点词汇用加粗标注**，格式：**单词**（中文释义）
3. ✅ **正文段落首行必须缩进**：使用两个全角空格（　　）
4. ✅ **大量使用emoji**让内容更生动易读：
   - 📖 学习相关
   - ⭐ 重点标注
   - 🎯 目标/要点
   - 📝 笔记/记录
   - 💡 提示/建议
   - ⚠️ 警告/注意
   - ✅ 正确示例
   - ❌ 错误示例
   - 🔍 分析
   - ✨ 强调
   - 🔊 发音
   - 🌍 文化
   - 等等...
5. ✅ 引用句子使用 "引号" 或代码块格式
6. ✅ 保持专业性和可读性的平衡
7. ✅ 内容要详细、具体、可操作

请开始详细分析：
''';
  }
}

/// AI 流式分析结果对话框
class _AIAnalysisStreamDialog extends StatefulWidget {
  final String lessonInfo;  // 课程信息描述
  final Stream<String> analysisStream;
  
  const _AIAnalysisStreamDialog({
    required this.lessonInfo,
    required this.analysisStream,
  });
  
  @override
  State<_AIAnalysisStreamDialog> createState() => _AIAnalysisStreamDialogState();
}

class _AIAnalysisStreamDialogState extends State<_AIAnalysisStreamDialog> {
  String _analysis = '';
  bool _isComplete = false;
  bool _hasError = false;
  String? _errorMessage;
  bool _isConnected = false; // 是否已连接并开始接收
  bool _isSaving = false;    // 是否正在保存
  bool _isSaved = false;     // 是否已保存
  final _stopwatch = Stopwatch(); // 计时器
  final _historyService = AIAnalysisHistoryService();
  
  @override
  void initState() {
    super.initState();
    _stopwatch.start();
    _startListening();
  }
  
  void _startListening() {
    widget.analysisStream.listen(
      (chunk) {
        if (mounted) {
          setState(() {
            if (!_isConnected) {
              _isConnected = true;
              print('✅ [UI] 首次接收数据，连接耗时: ${_stopwatch.elapsed.inSeconds} 秒');
            }
            _analysis += chunk;
          });
        }
      },
      onError: (error) {
        print('❌ 流式接收错误: $error');
        if (mounted) {
          setState(() {
            _hasError = true;
            _errorMessage = error.toString();
          });
        }
      },
      onDone: () {
        print('✅ 流式接收完成，总长度: ${_analysis.length}，总耗时: ${_stopwatch.elapsed.inSeconds} 秒');
        _stopwatch.stop();
        if (mounted) {
          setState(() {
            _isComplete = true;
          });
        }
      },
    );
  }
  
  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        children: [
          // 标题栏
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: AppColors.gradientPrimary,
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(4),
              ),
            ),
            child: Row(
              children: [
                // 动态图标
                _hasError
                    ? const Icon(Icons.error, color: Colors.white)
                    : _isComplete
                        ? const Icon(Icons.check_circle, color: Colors.white)
                        : const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _hasError
                            ? 'AI 分析失败'
                            : _isComplete
                                ? 'AI 课程分析'
                                : 'AI 正在分析中...',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        widget.lessonInfo,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                // 查看历史按钮
                IconButton(
                  onPressed: _showHistory,
                  icon: const Icon(Icons.history, color: Colors.white),
                  tooltip: '查看历史记录',
                ),
                // 保存按钮（分析完成后才显示）
                if (_isComplete && !_hasError)
                  IconButton(
                    onPressed: _isSaving ? null : _saveAnalysis,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : Icon(
                            _isSaved ? Icons.check : Icons.save,
                            color: Colors.white,
                          ),
                    tooltip: _isSaved ? '已保存' : '保存',
                  ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ],
            ),
          ),
          // 分析内容
          Expanded(
            child: _hasError
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline,
                            size: 64,
                            color: Colors.red,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _errorMessage ?? 'AI 分析失败',
                            style: const TextStyle(
                              fontSize: 16,
                              color: Colors.red,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                : _analysis.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 50,
                                height: 50,
                                child: CircularProgressIndicator(strokeWidth: 3),
                              ),
                              const SizedBox(height: 20),
                              Text(
                                _isConnected ? 'AI 正在思考中...' : '正在连接 Gemini AI...',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _isConnected 
                                    ? '马上就好，请稍候...' 
                                    : '建立连接通常需要 3-8 秒',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                              // 显示等待时间
                              StreamBuilder(
                                stream: Stream.periodic(const Duration(seconds: 1)),
                                builder: (context, snapshot) {
                                  final seconds = _stopwatch.elapsed.inSeconds;
                                  return Text(
                                    '已等待 $seconds 秒',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: seconds > 10 ? Colors.orange : Colors.blue,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      )
                    : Markdown(
                        data: _analysis,
                        selectable: true,
                        padding: const EdgeInsets.all(16),
                        styleSheet: MarkdownStyleSheet(
                          h1: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                            height: 1.5,
                          ),
                          h2: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                            height: 1.5,
                          ),
                          h3: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                            height: 1.5,
                          ),
                          p: const TextStyle(
                            fontSize: 18,
                            height: 1.8,
                            color: Colors.black87,
                          ),
                          listBullet: TextStyle(
                            fontSize: 18,
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                          listIndent: 24,
                          blockSpacing: 12,
                          strong: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                          em: const TextStyle(
                            fontSize: 18,
                            fontStyle: FontStyle.italic,
                            color: Colors.black87,
                          ),
                          code: TextStyle(
                            fontSize: 16,
                            backgroundColor: Colors.grey[100],
                            color: AppColors.primary,
                            fontFamily: 'monospace',
                          ),
                          codeblockDecoration: BoxDecoration(
                            color: Colors.grey[50],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey[300]!),
                          ),
                          blockquote: TextStyle(
                            fontSize: 15,
                            color: Colors.grey[700],
                            fontStyle: FontStyle.italic,
                          ),
                          blockquoteDecoration: BoxDecoration(
                            color: Colors.blue[50],
                            borderRadius: BorderRadius.circular(4),
                            border: Border(
                              left: BorderSide(
                                color: AppColors.primary,
                                width: 4,
                              ),
                            ),
                          ),
                        ),
                      ),
          ),
          // 底部状态栏
          if (!_hasError)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _isComplete ? Colors.green[50] : Colors.blue[50],
                border: Border(
                  top: BorderSide(color: Colors.grey[300]!),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _isComplete ? Icons.check_circle : Icons.autorenew,
                    size: 16,
                    color: _isComplete ? Colors.green : Colors.blue,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _isComplete
                          ? '✨ 分析完成！共 ${_analysis.length} 字符'
                          : '🎬 正在接收分析结果... (${_analysis.length} 字符)',
                      style: TextStyle(
                        fontSize: 12,
                        color: _isComplete ? Colors.green[700] : Colors.blue[700],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
  
  /// 保存分析结果
  Future<void> _saveAnalysis() async {
    if (_analysis.isEmpty) {
      AppSnackBar.showWarning(context, '分析内容为空，无法保存');
      return;
    }
    
    setState(() => _isSaving = true);
    
    try {
      await _historyService.saveAnalysis(
        lessonInfo: widget.lessonInfo,
        analysis: _analysis,
      );
      
      if (mounted) {
        setState(() {
          _isSaving = false;
          _isSaved = true;
        });
        AppSnackBar.showSuccess(context, '分析记录已保存');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        AppSnackBar.showError(context, '保存失败: $e');
      }
    }
  }
  
  /// 查看历史记录
  void _showHistory() {
    showDialog(
      context: context,
      builder: (context) => const AIAnalysisHistoryDialog(),
    );
  }
}

/// AI 分析结果对话框（非流式，保留作为后备）
class _AIAnalysisResultDialog extends StatefulWidget {
  final String lessonInfo;
  final String analysis;
  
  const _AIAnalysisResultDialog({
    required this.lessonInfo,
    required this.analysis,
  });
  
  @override
  State<_AIAnalysisResultDialog> createState() => _AIAnalysisResultDialogState();
}

class _AIAnalysisResultDialogState extends State<_AIAnalysisResultDialog> {
  bool _isSaving = false;
  bool _isSaved = false;
  final _historyService = AIAnalysisHistoryService();
  
  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        children: [
          // 标题栏
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: AppColors.gradientPrimary,
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(4),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.psychology, color: Colors.white),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'AI 课程分析',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        widget.lessonInfo,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                // 查看历史按钮
                IconButton(
                  onPressed: _showHistory,
                  icon: const Icon(Icons.history, color: Colors.white),
                  tooltip: '查看历史记录',
                ),
                // 保存按钮
                IconButton(
                  onPressed: _isSaving ? null : _saveAnalysis,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : Icon(
                          _isSaved ? Icons.check : Icons.save,
                          color: Colors.white,
                        ),
                  tooltip: _isSaved ? '已保存' : '保存',
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ],
            ),
          ),
          // 分析内容
          Expanded(
            child: Markdown(
              data: widget.analysis,
              selectable: true,
              padding: const EdgeInsets.all(16),
              styleSheet: MarkdownStyleSheet(
                h1: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                  height: 1.5,
                ),
                h2: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                  height: 1.5,
                ),
                h3: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                  height: 1.5,
                ),
                p: const TextStyle(
                  fontSize: 18,
                  height: 1.8,
                  color: Colors.black87,
                ),
                listBullet: TextStyle(
                  fontSize: 18,
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
                listIndent: 24,
                blockSpacing: 12,
                strong: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
                em: const TextStyle(
                  fontSize: 18,
                  fontStyle: FontStyle.italic,
                  color: Colors.black87,
                ),
                code: TextStyle(
                  fontSize: 16,
                  backgroundColor: Colors.grey[100],
                  color: AppColors.primary,
                  fontFamily: 'monospace',
                ),
                codeblockDecoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                blockquote: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[700],
                  fontStyle: FontStyle.italic,
                ),
                blockquoteDecoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(4),
                  border: Border(
                    left: BorderSide(
                      color: AppColors.primary,
                      width: 4,
                    ),
                  ),
                ),
              ),
            ),
          ),
          // 底部按钮
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              border: Border(
                top: BorderSide(color: Colors.grey[300]!),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () {
                    // 复制到剪贴板
                    // TODO: 实现复制功能
                    AppSnackBar.showSuccess(context, '已复制到剪贴板');
                  },
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('复制'),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.check, size: 18),
                  label: const Text('确定'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  /// 保存分析结果
  Future<void> _saveAnalysis() async {
    if (widget.analysis.isEmpty) {
      AppSnackBar.showWarning(context, '分析内容为空，无法保存');
      return;
    }
    
    setState(() => _isSaving = true);
    
    try {
      await _historyService.saveAnalysis(
        lessonInfo: widget.lessonInfo,
        analysis: widget.analysis,
      );
      
      if (mounted) {
        setState(() {
          _isSaving = false;
          _isSaved = true;
        });
        AppSnackBar.showSuccess(context, '分析记录已保存');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        AppSnackBar.showError(context, '保存失败: $e');
      }
    }
  }
  
  /// 查看历史记录
  void _showHistory() {
    showDialog(
      context: context,
      builder: (context) => const AIAnalysisHistoryDialog(),
    );
  }
}

