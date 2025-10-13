import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../../../services/gemini_service.dart';
import '../../../services/ai/ai_analysis_history_service.dart';
import '../../../services/ai/ai_prompt_builder.dart';
import '../common/app_snackbar.dart';
import '../../themes/app_colors.dart';
import 'ai_analysis_history_dialog.dart';

/// AI 流式分析结果对话框
/// 支持实时显示分析内容和继续生成功能
class AIAnalysisStreamDialog extends StatefulWidget {
  final String lessonInfo;  // 课程信息描述
  final Stream<String> analysisStream;
  final GeminiService geminiService; // Gemini 服务实例，用于继续请求
  final String originalPrompt; // 原始的分析提示词，用于继续时提供上下文
  
  const AIAnalysisStreamDialog({
    super.key,
    required this.lessonInfo,
    required this.analysisStream,
    required this.geminiService,
    required this.originalPrompt,
  });
  
  @override
  State<AIAnalysisStreamDialog> createState() => _AIAnalysisStreamDialogState();
}

class _AIAnalysisStreamDialogState extends State<AIAnalysisStreamDialog> {
  String _analysis = '';
  bool _isComplete = false;
  bool _hasError = false;
  String? _errorMessage;
  bool _isConnected = false; // 是否已连接并开始接收
  bool _isSaving = false;    // 是否正在保存
  bool _isSaved = false;     // 是否已保存
  bool _isContinuing = false; // 是否正在继续生成
  StreamSubscription<String>? _currentSubscription; // 当前流订阅
  final _stopwatch = Stopwatch(); // 计时器
  final _historyService = AIAnalysisHistoryService();
  
  @override
  void initState() {
    super.initState();
    _stopwatch.start();
    _startListening(widget.analysisStream);
  }
  
  @override
  void dispose() {
    _currentSubscription?.cancel();
    _stopwatch.stop();
    super.dispose();
  }
  
  /// 开始监听流式数据
  void _startListening(Stream<String> stream) {
    // 取消之前的订阅（如果有）
    _currentSubscription?.cancel();
    
    _currentSubscription = stream.listen(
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
            _isContinuing = false;
          });
        }
      },
      onDone: () {
        print('✅ 流式接收完成，总长度: ${_analysis.length}，总耗时: ${_stopwatch.elapsed.inSeconds} 秒');
        if (mounted) {
          setState(() {
            _isComplete = true;
            _isContinuing = false;
          });
        }
      },
    );
  }
  
  /// 继续生成内容
  Future<void> _continueGeneration() async {
    if (_isContinuing) return;
    
    setState(() {
      _isContinuing = true;
      _isComplete = false;
      _hasError = false;
    });
    
    try {
      print('🔄 [继续生成] 发送继续请求...');
      print('📊 [继续生成] 当前内容长度: ${_analysis.length} 字符');
      
      // 提取最后1500字符作为上下文（增加上下文长度以提供更好的连贯性）
      final contextLength = _analysis.length > 1500 ? 1500 : _analysis.length;
      final lastContext = _analysis.substring(_analysis.length - contextLength);
      
      // 使用 AIPromptBuilder 构建继续提示词
      final taskDescription = AIPromptBuilder.extractTaskDescription(widget.originalPrompt);
      final continuePrompt = AIPromptBuilder.buildContinuePrompt(
        lastContext: lastContext,
        originalTaskDescription: taskDescription,
      );
      
      // 获取新的流并开始监听
      final continueStream = widget.geminiService.queryTextStream(
        continuePrompt,
        model: 'gemini-2.5-flash',
      );
      
      print('✅ [继续生成] 开始接收新的流式数据');
      _startListening(continueStream);
      
    } catch (e) {
      print('❌ [继续生成] 失败: $e');
      if (mounted) {
        setState(() {
          _hasError = true;
          _errorMessage = '继续生成失败: $e';
          _isContinuing = false;
        });
      }
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        children: [
          // 标题栏
          _buildTitleBar(),
          
          // 分析内容
          Expanded(
            child: _buildContent(),
          ),
          
          // 底部状态栏
          if (!_hasError) _buildStatusBar(),
        ],
      ),
    );
  }
  
  /// 构建标题栏
  Widget _buildTitleBar() {
    return Container(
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
          _buildDynamicIcon(),
          const SizedBox(width: 12),
          
          // 标题和课程信息
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _getTitleText(),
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
            
          // 关闭按钮
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close, color: Colors.white),
          ),
        ],
      ),
    );
  }
  
  /// 构建动态图标
  Widget _buildDynamicIcon() {
    if (_hasError) {
      return const Icon(Icons.error, color: Colors.white);
    } else if (_isComplete) {
      return const Icon(Icons.check_circle, color: Colors.white);
    } else {
      return const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
        ),
      );
    }
  }
  
  /// 获取标题文本
  String _getTitleText() {
    if (_hasError) return 'AI 分析失败';
    if (_isContinuing) return 'AI 正在继续生成...';
    if (_isComplete) return 'AI 课程分析';
    return 'AI 正在分析中...';
  }
  
  /// 构建内容区域
  Widget _buildContent() {
    if (_hasError) {
      return _buildErrorView();
    } else if (_analysis.isEmpty) {
      return _buildLoadingView();
    } else {
      return _buildAnalysisView();
    }
  }
  
  /// 构建错误视图
  Widget _buildErrorView() {
    return Center(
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
    );
  }
  
  /// 构建加载视图
  Widget _buildLoadingView() {
    return Center(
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
    );
  }
  
  /// 构建分析内容视图
  Widget _buildAnalysisView() {
    return Stack(
      children: [
        // Markdown 内容
        Markdown(
          data: _analysis,
          selectable: true,
          padding: const EdgeInsets.all(16),
          styleSheet: _buildMarkdownStyleSheet(),
        ),
        
        // 悬浮的"继续"按钮（仅在完成且未出错时显示）
        if (_isComplete && !_hasError && !_isContinuing)
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton.extended(
              onPressed: _continueGeneration,
              backgroundColor: AppColors.primary,
              icon: const Icon(Icons.play_arrow, color: Colors.white),
              label: const Text(
                '继续',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              tooltip: '继续生成后续内容',
            ),
          ),
          
        // 正在继续时的加载指示器
        if (_isContinuing)
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton.extended(
              onPressed: null,
              backgroundColor: Colors.grey[400],
              icon: const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
              label: const Text(
                '生成中...',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                ),
              ),
            ),
          ),
      ],
    );
  }
  
  /// 构建 Markdown 样式表
  MarkdownStyleSheet _buildMarkdownStyleSheet() {
    return MarkdownStyleSheet(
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
    );
  }
  
  /// 构建底部状态栏
  Widget _buildStatusBar() {
    return Container(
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

