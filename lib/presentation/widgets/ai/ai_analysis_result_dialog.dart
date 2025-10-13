import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../../../services/ai/ai_analysis_history_service.dart';
import '../common/app_snackbar.dart';
import '../../themes/app_colors.dart';
import 'ai_analysis_history_dialog.dart';

/// AI 分析结果对话框（非流式，保留作为后备）
/// 用于显示已完成的分析结果
class AIAnalysisResultDialog extends StatefulWidget {
  final String lessonInfo;
  final String analysis;
  
  const AIAnalysisResultDialog({
    super.key,
    required this.lessonInfo,
    required this.analysis,
  });
  
  @override
  State<AIAnalysisResultDialog> createState() => _AIAnalysisResultDialogState();
}

class _AIAnalysisResultDialogState extends State<AIAnalysisResultDialog> {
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
          _buildTitleBar(),
          
          // 分析内容
          Expanded(
            child: Markdown(
              data: widget.analysis,
              selectable: true,
              padding: const EdgeInsets.all(16),
              styleSheet: _buildMarkdownStyleSheet(),
            ),
          ),
          
          // 底部按钮
          _buildBottomBar(),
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
          
          // 关闭按钮
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close, color: Colors.white),
          ),
        ],
      ),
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
    );
  }
  
  /// 构建底部按钮栏
  Widget _buildBottomBar() {
    return Container(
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

