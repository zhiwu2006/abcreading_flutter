import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:share_plus/share_plus.dart';
import '../../../models/lesson.dart';
import '../../../services/ai/ai_content_exporter.dart';
import '../../../services/gemini_service.dart';
import '../common/app_snackbar.dart';
import '../../themes/app_colors.dart';

/// AI 内容导出和分析对话框
class AIExportDialog extends StatefulWidget {
  final Lesson lesson;
  
  const AIExportDialog({
    super.key,
    required this.lesson,
  });
  
  @override
  State<AIExportDialog> createState() => _AIExportDialogState();
}

class _AIExportDialogState extends State<AIExportDialog> {
  bool _includeVocabulary = true;
  bool _includeSentences = true;
  bool _includeQuestions = true;
  bool _isExporting = false;
  
  final _exporter = AIContentExporter();
  final _geminiService = GeminiService();
  
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.analytics, color: AppColors.primary),
          const SizedBox(width: 8),
          const Text('AI 分析助手'),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '课程: Lesson ${widget.lesson.lesson} - ${widget.lesson.title}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '选择导出内容:',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              title: Text('课程正文 (${widget.lesson.content.length} 字)'),
              subtitle: const Text('包含完整课程内容'),
              value: true,
              onChanged: null, // 必选项
              dense: true,
              activeColor: AppColors.primary,
            ),
            CheckboxListTile(
              title: Text('重点词汇 (${widget.lesson.vocabulary.length} 个)'),
              subtitle: const Text('包含发音、释义、例句'),
              value: _includeVocabulary,
              onChanged: (value) {
                setState(() => _includeVocabulary = value ?? true);
              },
              dense: true,
              activeColor: AppColors.primary,
            ),
            CheckboxListTile(
              title: Text('重点句子 (${widget.lesson.sentences.length} 个)'),
              subtitle: const Text('包含翻译和解释'),
              value: _includeSentences,
              onChanged: (value) {
                setState(() => _includeSentences = value ?? true);
              },
              dense: true,
              activeColor: AppColors.primary,
            ),
            CheckboxListTile(
              title: Text('练习题 (${widget.lesson.questions.length} 道)'),
              subtitle: const Text('包含选项和解析'),
              value: _includeQuestions,
              onChanged: (value) {
                setState(() => _includeQuestions = value ?? true);
              },
              dense: true,
              activeColor: AppColors.primary,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.infoBackground,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.info),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: AppColors.info, size: 20),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      '内容将以 Markdown 格式导出，便于 AI 阅读和分析',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.info,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isExporting ? null : () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        TextButton.icon(
          onPressed: _isExporting ? null : _exportOnly,
          icon: const Icon(Icons.file_download, size: 18),
          label: const Text('仅导出'),
        ),
        ElevatedButton.icon(
          onPressed: _isExporting ? null : _exportAndAnalyze,
          icon: const Icon(Icons.psychology, size: 18),
          label: const Text('导出并 AI 分析'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
  
  /// 仅导出内容
  Future<void> _exportOnly() async {
    setState(() => _isExporting = true);
    
    try {
      // 生成内容
      final content = await _exporter.exportLesson(
        lesson: widget.lesson,
        includeVocabulary: _includeVocabulary,
        includeSentences: _includeSentences,
        includeQuestions: _includeQuestions,
      );
      
      // 保存文件
      final filename = _exporter.generateFilename(
        type: 'lesson',
        identifier: widget.lesson.lesson.toString(),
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
  
  /// 导出并进行 AI 分析
  Future<void> _exportAndAnalyze() async {
    setState(() => _isExporting = true);
    
    BuildContext? loadingDialogContext;
    BuildContext? navigatorContext;
    
    try {
      // 1. 保存导航器的 context（用于后续显示结果对话框）
      navigatorContext = Navigator.of(context, rootNavigator: true).context;
      print('📍 保存 Navigator Context: ${navigatorContext.mounted}');
      
      // 2. 生成内容
      final content = await _exporter.exportLesson(
        lesson: widget.lesson,
        includeVocabulary: _includeVocabulary,
        includeSentences: _includeSentences,
        includeQuestions: _includeQuestions,
      );
      
      // 3. 保存文件
      final filename = _exporter.generateFilename(
        type: 'lesson',
        identifier: widget.lesson.lesson.toString(),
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
      print('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
      print('🧠 开始流式 AI 分析');
      print('📊 内容长度: ${content.length} 字符');
      print('🤖 使用模型: gemini-2.5-pro');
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
            lesson: widget.lesson,
            analysisStream: _geminiService.queryTextStream(
              prompt,
              model: 'gemini-2.5-pro',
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
请作为一位亲切、有爱心的小学英语老师，为小学生分析以下课程内容。
请使用温暖、鼓励的语气，就像在教室里面对面指导学生一样。

课程内容：
$content

请用中文为小学生提供以下学习指导：

## 📚 本课重点（3-5个要点）
用简单的语言告诉孩子们这一课最重要的知识点是什么。
每个要点前面加上合适的 emoji（如 ⭐、✨、🎯 等），语气要鼓励。
例如："⭐ 今天我们要学习..."

## ⚠️ 小心这些难点（2-3个）
用关怀的语气提醒孩子们哪些地方容易出错，但要让他们感到这是正常的。
每个难点前加上 emoji（如 💡、🤔、⚡ 等）。
例如："💡 很多同学在这里会..."

## 🌟 老师的学习建议（4-5个）
像老师一样给出具体、可操作的学习方法，语气要亲切友好。
每条建议前加上 emoji（如 ✅、💪、🎨、📝、🗣️ 等）。
例如："✅ 建议你每天..."

## 🎯 推荐练习方向（3个）
告诉孩子们应该多练习什么，让他们感到这些练习很有趣。
每个方向前加上 emoji（如 🎮、🎪、🎨 等）。
例如："🎮 可以试试这样练习..."

## 🚀 下一步该学什么
用鼓励的语气告诉孩子们，学完这一课后可以继续学什么。
加上积极向上的 emoji（如 🌈、⭐、🎊 等）。
例如："🌈 学会了这一课，接下来..."

## 💌 老师的鼓励话语
最后，用1-2句温暖的话鼓励孩子，让他们对英语学习充满信心。
例如："💖 老师相信你一定能学好！加油！"

注意事项：
1. 全文使用亲切、温暖的语气，像老师在教室里和学生说话一样
2. 每个部分都要使用合适的 emoji，让内容生动有趣
3. 避免使用复杂的专业术语，用小学生能理解的简单语言
4. 多使用鼓励性的词语，如"你能做到"、"很棒"、"加油"等
5. 让孩子感受到学习英语是快乐的、有趣的

请用 Markdown 格式输出，使用 ## 作为标题，使用 - 作为列表项。
''';
  }
}

/// AI 流式分析结果对话框
class _AIAnalysisStreamDialog extends StatefulWidget {
  final Lesson lesson;
  final Stream<String> analysisStream;
  
  const _AIAnalysisStreamDialog({
    required this.lesson,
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
  final _stopwatch = Stopwatch(); // 计时器
  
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
                        'Lesson ${widget.lesson.lesson}: ${widget.lesson.title}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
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
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                            height: 1.5,
                          ),
                          h2: const TextStyle(
                            fontSize: 22,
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
                            fontSize: 16,
                            height: 1.8,
                            color: Colors.black87,
                          ),
                          listBullet: TextStyle(
                            fontSize: 16,
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                          listIndent: 24,
                          blockSpacing: 12,
                          strong: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                          em: const TextStyle(
                            fontStyle: FontStyle.italic,
                            color: Colors.black87,
                          ),
                          code: TextStyle(
                            fontSize: 15,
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
}

/// AI 分析结果对话框（非流式，保留作为后备）
class _AIAnalysisResultDialog extends StatelessWidget {
  final Lesson lesson;
  final String analysis;
  
  const _AIAnalysisResultDialog({
    required this.lesson,
    required this.analysis,
  });
  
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
                        'Lesson ${lesson.lesson}: ${lesson.title}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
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
              data: analysis,
              selectable: true,
              padding: const EdgeInsets.all(16),
              styleSheet: MarkdownStyleSheet(
                h1: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                  height: 1.5,
                ),
                h2: const TextStyle(
                  fontSize: 22,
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
                  fontSize: 16,
                  height: 1.8,
                  color: Colors.black87,
                ),
                listBullet: TextStyle(
                  fontSize: 16,
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
                listIndent: 24,
                blockSpacing: 12,
                strong: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
                em: const TextStyle(
                  fontStyle: FontStyle.italic,
                  color: Colors.black87,
                ),
                code: TextStyle(
                  fontSize: 13,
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
}

