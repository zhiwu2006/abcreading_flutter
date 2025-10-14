import 'package:flutter/material.dart';
import '../../../services/memory/familiarity_test_service.dart';
import '../../../services/memory/vocabulary_sync_service.dart';
import '../../themes/app_colors.dart';
import '../../widgets/common/common_widgets.dart';

/// 测试结果页面
/// 
/// 显示熟悉度测试结果和统计信息
class TestResultPage extends StatefulWidget {
  final Map<FamiliarityLevel, List<String>> results;

  const TestResultPage({
    super.key,
    required this.results,
  });

  @override
  State<TestResultPage> createState() => _TestResultPageState();
}

class _TestResultPageState extends State<TestResultPage> {
  final _syncService = VocabularySyncService();
  bool _isImporting = false;

  /// 开始学习（导入单词）
  Future<void> _startLearning() async {
    setState(() => _isImporting = true);

    try {
      // 准备需要导入的单词（不确定 + 不认识）
      final wordsToImport = [
        ...widget.results[FamiliarityLevel.uncertain] ?? [],
        ...widget.results[FamiliarityLevel.unfamiliar] ?? [],
      ];

      if (wordsToImport.isEmpty) {
        if (mounted) {
          AppSnackBar.showInfo(context, '没有需要导入的单词');
          Navigator.popUntil(context, (route) => route.isFirst);
        }
        return;
      }

      // 显示导入进度
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const AlertDialog(
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('正在导入单词...'),
              ],
            ),
          ),
        );
      }

      // 获取测试结果并执行同步
      final testService = FamiliarityTestService();
      final testResults = await testService.getTestResults();
      
      // 执行基于测试结果的选择性同步
      await _syncService.syncByFamiliarityTest(
        testResults: testResults,
        onProgress: (message) {
          debugPrint('导入进度: $message');
        },
      );

      // 关闭进度对话框
      if (mounted) {
        Navigator.pop(context);
      }

      // 清除测试数据
      await FamiliarityTestService().clearTest();

      // 显示成功提示并返回首页
      if (mounted) {
        AppSnackBar.showSuccess(
          context,
          '✅ 成功导入 ${wordsToImport.length} 个单词',
        );

        // 返回到首页
        Navigator.popUntil(context, (route) => route.isFirst);
      }
    } catch (e) {
      debugPrint('❌ 导入失败: $e');

      if (mounted) {
        // 关闭可能存在的进度对话框
        Navigator.of(context, rootNavigator: true).pop();

        AppSnackBar.showError(context, '导入失败: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isImporting = false);
      }
    }
  }

  /// 查看详情
  void _viewDetails(FamiliarityLevel level) {
    final words = widget.results[level] ?? [];

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WordListPage(
          title: level.displayName,
          words: words,
          color: _getLevelColor(level),
        ),
      ),
    );
  }

  /// 获取等级颜色
  Color _getLevelColor(FamiliarityLevel level) {
    switch (level) {
      case FamiliarityLevel.familiar:
        return Colors.green;
      case FamiliarityLevel.uncertain:
        return Colors.orange;
      case FamiliarityLevel.unfamiliar:
        return Colors.red;
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalWords = widget.results.values
        .fold<int>(0, (sum, list) => sum + list.length);
    final familiar = widget.results[FamiliarityLevel.familiar]?.length ?? 0;
    final uncertain = widget.results[FamiliarityLevel.uncertain]?.length ?? 0;
    final unfamiliar =
        widget.results[FamiliarityLevel.unfamiliar]?.length ?? 0;
    final toImport = uncertain + unfamiliar;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '测试结果',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 庆祝图标
          const Icon(
            Icons.celebration,
            size: 80,
            color: AppColors.primary,
          ),
          const SizedBox(height: 16),

          // 标题
          const Text(
            '🎉 测试完成！',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 32),

          // 统计卡片
          _buildStatsCard(totalWords, familiar, uncertain, unfamiliar),
          const SizedBox(height: 24),

          // 导入信息
          _buildImportInfo(toImport),
          const SizedBox(height: 24),

          // 详细分类
          _buildCategoryList(familiar, uncertain, unfamiliar),
          const SizedBox(height: 32),

          // 操作按钮
          _buildActionButtons(toImport),
        ],
      ),
    );
  }

  /// 统计卡片
  Widget _buildStatsCard(
    int total,
    int familiar,
    int uncertain,
    int unfamiliar,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: AppColors.gradientPrimary,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          const Text(
            '测试统计',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildStatColumn(
                '总单词数',
                total.toString(),
                Colors.white,
              ),
              _buildStatColumn(
                '认识',
                '$familiar (${_percentage(familiar, total)}%)',
                Colors.white,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildStatColumn(
                '不确定',
                '$uncertain (${_percentage(uncertain, total)}%)',
                Colors.white,
              ),
              _buildStatColumn(
                '不认识',
                '$unfamiliar (${_percentage(unfamiliar, total)}%)',
                Colors.white,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatColumn(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            color: color.withOpacity(0.9),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  /// 导入信息卡片
  Widget _buildImportInfo(int toImport) {
    final estimatedDays = (toImport / 20).ceil();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.infoBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.info.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.library_books,
            size: 40,
            color: AppColors.info,
          ),
          const SizedBox(height: 12),
          const Text(
            '📚 将导入记忆系统',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '不确定 + 不认识 = $toImport 个单词',
            style: const TextStyle(
              fontSize: 16,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '预计学习时间: 约 $estimatedDays 天',
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          const Text(
            '(每天20个新词)',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  /// 分类列表
  Widget _buildCategoryList(int familiar, int uncertain, int unfamiliar) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '详细分类',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        _buildCategoryItem(
          FamiliarityLevel.familiar,
          familiar,
          Colors.green,
          Icons.check_circle,
        ),
        const SizedBox(height: 8),
        _buildCategoryItem(
          FamiliarityLevel.uncertain,
          uncertain,
          Colors.orange,
          Icons.help,
        ),
        const SizedBox(height: 8),
        _buildCategoryItem(
          FamiliarityLevel.unfamiliar,
          unfamiliar,
          Colors.red,
          Icons.cancel,
        ),
      ],
    );
  }

  Widget _buildCategoryItem(
    FamiliarityLevel level,
    int count,
    Color color,
    IconData icon,
  ) {
    return InkWell(
      onTap: count > 0 ? () => _viewDetails(level) : null,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                level.displayName,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: color,
                ),
              ),
            ),
            Text(
              count.toString(),
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.arrow_forward_ios, color: color, size: 16),
          ],
        ),
      ),
    );
  }

  /// 操作按钮
  Widget _buildActionButtons(int toImport) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _isImporting ? null : _startLearning,
            icon: _isImporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Icon(Icons.play_arrow),
            label: Text(
              _isImporting ? '导入中...' : '开始学习 ($toImport个词)',
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () {
              // 返回首页
              Navigator.popUntil(context, (route) => route.isFirst);
            },
            child: const Text('稍后再说'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ),
      ],
    );
  }

  /// 计算百分比
  String _percentage(int value, int total) {
    if (total == 0) return '0.0';
    return (value / total * 100).toStringAsFixed(1);
  }
}

/// 单词列表页面
class WordListPage extends StatelessWidget {
  final String title;
  final List<String> words;
  final Color color;

  const WordListPage({
    super.key,
    required this.title,
    required this.words,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '$title (${words.length}个)',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: color,
        foregroundColor: Colors.white,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: words.length,
        itemBuilder: (context, index) {
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: color.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    words[index],
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

