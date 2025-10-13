import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../../models/lesson.dart';
import '../../../services/ai/ai_content_exporter.dart';
import '../../../services/gemini_service.dart';
import '../../../services/ai/ai_prompt_builder.dart';
import '../common/app_snackbar.dart';
import '../../themes/app_colors.dart';
import 'ai_analysis_stream_dialog.dart';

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
      final prompt = AIPromptBuilder.buildAnalysisPrompt(content);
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
          builder: (context) => AIAnalysisStreamDialog(
            lessonInfo: lessonInfo,
            analysisStream: _geminiService.queryTextStream(
              prompt,
              model: 'gemini-2.5-flash', // 使用 Flash 模型提升速度
            ),
            geminiService: _geminiService, // 传递服务实例以支持继续生成
            originalPrompt: prompt, // 传递原始提示词，用于继续时提供上下文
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
}

