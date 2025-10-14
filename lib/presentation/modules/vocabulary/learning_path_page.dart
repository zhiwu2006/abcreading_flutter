import 'package:flutter/material.dart';

import '../../../models/vocabulary_database.dart';
import '../../../services/vocabulary/learning_path_generator.dart';
import '../../themes/app_colors.dart';
import '../../widgets/common/common_widgets.dart';

/// 学习路径页面
/// 展示个性化学习计划
class LearningPathPage extends StatefulWidget {
  const LearningPathPage({super.key});

  @override
  State<LearningPathPage> createState() => _LearningPathPageState();
}

class _LearningPathPageState extends State<LearningPathPage> {
  final LearningPathGenerator _generator = LearningPathGenerator();

  LearningPath? _currentPath;
  bool _isLoading = true;
  bool _isGenerating = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentPath();
  }

  Future<void> _loadCurrentPath() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final path = await _generator.loadCurrentPath();

      setState(() {
        _currentPath = path;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });

      if (mounted) {
        AppSnackBar.showError(context, '加载学习路径失败: $e');
      }
    }
  }

  Future<void> _generatePath(LearningGoal goal) async {
    setState(() {
      _isGenerating = true;
    });

    try {
      final path = await _generator.generatePath(
        goal: goal,
        onProgress: (message) {
          debugPrint(message);
        },
      );

      setState(() {
        _currentPath = path;
        _isGenerating = false;
      });

      if (mounted) {
        AppSnackBar.showSuccess(context, '学习路径生成成功！');
      }
    } catch (e) {
      setState(() {
        _isGenerating = false;
      });

      if (mounted) {
        AppSnackBar.showError(context, '生成学习路径失败: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('学习路径'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _isGenerating
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      Text('正在生成学习路径...'),
                    ],
                  ),
                )
              : _currentPath == null
                  ? _buildEmptyState()
                  : _buildPathView(),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.map_outlined,
              size: 80,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 24),
            const Text(
              '暂无学习路径',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              '选择学习目标开始生成',
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 32),
            _buildGoalButtons(),
          ],
        ),
      ),
    );
  }

  Widget _buildGoalButtons() {
    return Column(
      children: [
        _buildGoalButton(
          LearningGoal.fast,
          '快速提升',
          '每日20个新词',
          Icons.flash_on,
        ),
        const SizedBox(height: 12),
        _buildGoalButton(
          LearningGoal.steady,
          '稳步学习',
          '每日10个新词',
          Icons.trending_up,
        ),
        const SizedBox(height: 12),
        _buildGoalButton(
          LearningGoal.review,
          '复习为主',
          '每日5个新词',
          Icons.refresh,
        ),
      ],
    );
  }

  Widget _buildGoalButton(
    LearningGoal goal,
    String title,
    String subtitle,
    IconData icon,
  ) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: () => _generatePath(goal),
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.all(16),
        ),
        child: Row(
          children: [
            Icon(icon, size: 32),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPathView() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildPathInfoCard(),
        const SizedBox(height: 16),
        _buildMilestonesCard(),
        const SizedBox(height: 16),
        if (_currentPath!.aiRecommendations != null)
          _buildAIRecommendationsCard(),
      ],
    );
  }

  Widget _buildPathInfoCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '学习计划',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            _buildInfoRow(
              Icons.event,
              '每日新词',
              '${_currentPath!.dailyNewWords} 个',
            ),
            _buildInfoRow(
              Icons.refresh,
              '每日复习',
              '${_currentPath!.dailyReviewWords} 个',
            ),
            _buildInfoRow(
              Icons.calendar_today,
              '预计天数',
              '${_currentPath!.estimatedDays} 天',
            ),
            _buildInfoRow(
              Icons.star,
              '重点难度',
              _currentPath!.focusLevels.map((l) => l.displayName).join(', '),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: const TextStyle(fontSize: 14)),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMilestonesCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '学习里程碑',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            ..._currentPath!.milestones.map(_buildMilestoneItem),
          ],
        ),
      ),
    );
  }

  Widget _buildMilestoneItem(Milestone milestone) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(
            milestone.isCompleted
                ? Icons.check_circle
                : Icons.radio_button_unchecked,
            color: milestone.isCompleted ? AppColors.success : Colors.grey,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              milestone.description,
              style: TextStyle(
                fontSize: 14,
                decoration: milestone.isCompleted
                    ? TextDecoration.lineThrough
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAIRecommendationsCard() {
    final recommendations = _currentPath!.aiRecommendations!;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.lightbulb, color: AppColors.warning),
                SizedBox(width: 8),
                Text(
                  'AI学习建议',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (recommendations['learningStrategy'] != null)
              Text(
                recommendations['learningStrategy'] as String,
                style: const TextStyle(fontSize: 14),
              ),
            if (recommendations['tips'] != null) ...[
              const SizedBox(height: 12),
              const Text(
                '学习提示：',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              ...(recommendations['tips'] as List<dynamic>).map(
                (tip) => Padding(
                  padding: const EdgeInsets.only(left: 16, bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('• '),
                      Expanded(child: Text(tip as String)),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

