import 'package:flutter/material.dart';

import '../../../models/vocabulary_database.dart';
import '../../../services/vocabulary/vocabulary_database_service.dart';
import '../../../services/vocabulary/gemini_vocabulary_analyzer.dart';
import '../../../services/vocabulary/vocabulary_optimizer_service.dart';
import '../../../services/vocabulary/word_classification_service.dart';
import '../../themes/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'learning_path_page.dart';
import 'vocabulary_browser_page.dart';
import 'word_classification_browser_page.dart';

/// 词库管理页面
/// 展示词库统计、更新状态、AI分析进度等
class VocabularyDatabasePage extends StatefulWidget {
  const VocabularyDatabasePage({super.key});

  @override
  State<VocabularyDatabasePage> createState() =>
      _VocabularyDatabasePageState();
}

class _VocabularyDatabasePageState extends State<VocabularyDatabasePage> {
  final VocabularyDatabaseService _databaseService =
      VocabularyDatabaseService();
  final GeminiVocabularyAnalyzer _analyzer = GeminiVocabularyAnalyzer();
  final VocabularyOptimizerService _optimizer = VocabularyOptimizerService();
  final WordClassificationService _classificationService =
      WordClassificationService();

  VocabularyDatabase? _database;
  Map<String, dynamic>? _statistics;
  bool _isLoading = true;
  bool _isProcessing = false;
  String _processingMessage = '';
  double _processingProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _loadDatabase();
  }

  Future<void> _loadDatabase() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final database = await _databaseService.loadDatabase();
      final stats = await _databaseService.getStatistics();

      setState(() {
        _database = database;
        _statistics = stats;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });

      if (mounted) {
        AppSnackBar.showError(context, '加载词库失败: $e');
      }
    }
  }

  Future<void> _generateDatabase() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('生成词库'),
        content: const Text(
          '将扫描所有课程并生成词库，这可能需要几分钟。\n'
          '如果已有词库，将被覆盖。\n\n'
          '是否继续？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('确定'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _isProcessing = true;
      _processingMessage = '正在生成词库...';
      _processingProgress = 0.0;
    });

    try {
      final database = await _databaseService.generateDatabase(
        onProgress: (message) {
          setState(() {
            _processingMessage = message;
            _processingProgress += 0.1;
            if (_processingProgress > 0.9) _processingProgress = 0.9;
          });
        },
      );

      setState(() {
        _processingProgress = 1.0;
        _processingMessage = '词库生成完成！';
      });

      await Future.delayed(const Duration(seconds: 1));

      setState(() {
        _isProcessing = false;
        _database = database;
      });

      await _loadDatabase();

      if (mounted) {
        AppSnackBar.showSuccess(
          context,
          '词库生成成功！共 ${database.totalWords} 个单词',
        );
      }
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });

      if (mounted) {
        AppSnackBar.showError(context, '生成词库失败: $e');
      }
    }
  }

  Future<void> _analyzeWithGemini() async {
    if (_database == null) {
      AppSnackBar.showError(context, '请先生成词库');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('AI词汇分析'),
        content: Text(
          '将使用Gemini AI分析 ${_database!.totalWords} 个单词的难度和特征。\n'
          '这可能需要较长时间并消耗API配额。\n\n'
          '是否继续？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('确定'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _isProcessing = true;
      _processingMessage = '正在分析单词...';
      _processingProgress = 0.0;
    });

    try {
      final words = _database!.words.keys.toList();

      final analysisResults = await _analyzer.analyzeBatch(
        words: words,
        onProgress: (current, total) {
          setState(() {
            _processingProgress = current / total;
            _processingMessage = '正在分析单词... ($current/$total)';
          });
        },
      );

      setState(() {
        _processingMessage = '正在保存分析结果...';
      });

      await _databaseService.batchUpdateAIAnalysis(analysisResults);

      setState(() {
        _processingProgress = 1.0;
        _processingMessage = 'AI分析完成！';
      });

      await Future.delayed(const Duration(seconds: 1));

      setState(() {
        _isProcessing = false;
      });

      await _loadDatabase();

      if (mounted) {
        AppSnackBar.showSuccess(context, 'AI分析完成！');
      }
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });

      if (mounted) {
        AppSnackBar.showError(context, 'AI分析失败: $e');
      }
    }
  }

  Future<void> _optimizeDatabase() async {
    if (_database == null) {
      AppSnackBar.showError(context, '请先生成词库');
      return;
    }

    setState(() {
      _isProcessing = true;
      _processingMessage = '正在优化词库...';
      _processingProgress = 0.0;
    });

    try {
      final optimized = await _optimizer.optimizeDatabase(
        onProgress: (message) {
          setState(() {
            _processingMessage = message;
            _processingProgress += 0.15;
            if (_processingProgress > 0.9) _processingProgress = 0.9;
          });
        },
      );

      setState(() {
        _processingProgress = 1.0;
        _processingMessage = '优化完成！';
      });

      await Future.delayed(const Duration(seconds: 1));

      setState(() {
        _isProcessing = false;
        _database = optimized;
      });

      await _loadDatabase();

      if (mounted) {
        AppSnackBar.showSuccess(context, '词库优化完成！');
      }
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });

      if (mounted) {
        AppSnackBar.showError(context, '优化失败: $e');
      }
    }
  }

  /// AI 智能分类
  Future<void> _classifyWords() async {
    if (_database == null) {
      AppSnackBar.showError(context, '请先生成词库');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('AI智能分类'),
        content: Text(
          '将使用 Gemini AI 对 ${_database!.totalWords} 个单词进行多维度分类：\n\n'
          '• 词性识别 (名词、动词等)\n'
          '• 主题分类 (日常、食物、旅行等)\n'
          '• 记忆辅助 (形近词、同义词等)\n\n'
          '这可能需要较长时间并消耗 API 配额。\n\n'
          '是否继续？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('开始分类'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _isProcessing = true;
      _processingMessage = '正在分类单词...';
      _processingProgress = 0.0;
    });

    try {
      final wordList = _database!.words.values.toList();

      final classifiedWords = await _classificationService.classifyWords(
        wordList,
        onProgress: (message) {
          setState(() {
            _processingMessage = message;
            _processingProgress += 0.1;
            if (_processingProgress > 0.9) _processingProgress = 0.9;
          });
        },
      );

      setState(() {
        _processingMessage = '正在保存分类结果...';
        _processingProgress = 0.95;
      });

      // 更新词库
      final updatedWordsMap = <String, WordEntry>{};
      for (final word in classifiedWords) {
        updatedWordsMap[word.word] = word;
      }

      final updatedDatabase = _database!.copyWith(words: updatedWordsMap);
      await _databaseService.saveDatabase(updatedDatabase);

      setState(() {
        _processingProgress = 1.0;
        _processingMessage = 'AI分类完成！';
      });

      await Future.delayed(const Duration(seconds: 1));

      setState(() {
        _isProcessing = false;
      });

      await _loadDatabase();

      if (mounted) {
        AppSnackBar.showSuccess(context, 'AI分类完成！现在可以按分类浏览单词了。');
      }
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });

      if (mounted) {
        AppSnackBar.showError(context, '分类失败: $e');
      }
    }
  }

  Future<void> _updateDatabase() async {
    setState(() {
      _isProcessing = true;
      _processingMessage = '检查更新...';
      _processingProgress = 0.0;
    });

    try {
      final needsUpdate = await _databaseService.needsUpdate();

      if (!needsUpdate) {
        setState(() {
          _isProcessing = false;
        });

        if (mounted) {
          AppSnackBar.showInfo(context, '词库已是最新');
        }
        return;
      }

      final updated = await _databaseService.updateDatabase(
        onProgress: (message) {
          setState(() {
            _processingMessage = message;
            _processingProgress += 0.1;
            if (_processingProgress > 0.9) _processingProgress = 0.9;
          });
        },
      );

      setState(() {
        _processingProgress = 1.0;
        _processingMessage = '更新完成！';
      });

      await Future.delayed(const Duration(seconds: 1));

      setState(() {
        _isProcessing = false;
        _database = updated;
      });

      await _loadDatabase();

      if (mounted) {
        AppSnackBar.showSuccess(context, '词库更新完成！');
      }
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });

      if (mounted) {
        AppSnackBar.showError(context, '更新失败: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('智能词库管理'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _isProcessing ? null : _loadDatabase,
            tooltip: '刷新',
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'clear_cache':
                  _analyzer.clearCache();
                  AppSnackBar.showSuccess(context, '缓存已清除');
                  break;
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'clear_cache',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline, color: AppColors.error),
                    SizedBox(width: 8),
                    Text('清除AI缓存'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _isProcessing
              ? _buildProcessingView()
              : _buildContent(),
    );
  }

  Widget _buildProcessingView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 24),
            Text(
              _processingMessage,
              style: const TextStyle(fontSize: 16),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            LinearProgressIndicator(value: _processingProgress),
            const SizedBox(height: 8),
            Text(
              '${(_processingProgress * 100).toStringAsFixed(0)}%',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_database == null) {
      return _buildEmptyState();
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildStatisticsCard(),
        const SizedBox(height: 16),
        _buildDifficultyDistributionCard(),
        const SizedBox(height: 16),
        _buildQuickActionsCard(),
        const SizedBox(height: 16),
        _buildNavigationCard(),
      ],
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
              Icons.storage_outlined,
              size: 80,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 24),
            Text(
              '词库不存在',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.grey[700],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '点击下方按钮生成智能词库',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: _generateDatabase,
              icon: const Icon(Icons.auto_awesome),
              label: const Text('生成词库'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatisticsCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.analytics, color: AppColors.primary),
                SizedBox(width: 8),
                Text(
                  '词库统计',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildStatItem('总词汇量', '${_database!.totalWords}', Icons.book),
            _buildStatItem(
              '涵盖课程',
              '${_database!.totalLessons}',
              Icons.school,
            ),
            _buildStatItem(
              '未测试',
              '${_statistics!['untestedWords']}',
              Icons.new_label,
            ),
            _buildStatItem(
              '已掌握',
              '${_statistics!['masteredWords']}',
              Icons.check_circle,
            ),
            _buildStatItem(
              '薄弱单词',
              '${_statistics!['weakWords']}',
              Icons.warning,
            ),
            _buildStatItem(
              '需要复习',
              '${_statistics!['needsReview']}',
              Icons.refresh,
            ),
            const Divider(height: 24),
            Text(
              '版本: ${_database!.version.substring(0, 10)}...',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
            ),
            Text(
              '生成时间: ${_formatDate(_database!.generatedAt)}',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.primary.withValues(alpha: 0.7)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 14),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDifficultyDistributionCard() {
    final distribution = _database!.distribution;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.bar_chart, color: AppColors.primary),
                SizedBox(width: 8),
                Text(
                  '难度分布',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildDifficultyBar(
              DifficultyLevel.elementary,
              distribution.elementary,
              distribution.total,
              Colors.green,
            ),
            const SizedBox(height: 12),
            _buildDifficultyBar(
              DifficultyLevel.intermediate,
              distribution.intermediate,
              distribution.total,
              Colors.blue,
            ),
            const SizedBox(height: 12),
            _buildDifficultyBar(
              DifficultyLevel.advanced,
              distribution.advanced,
              distribution.total,
              Colors.orange,
            ),
            const SizedBox(height: 12),
            _buildDifficultyBar(
              DifficultyLevel.proficient,
              distribution.proficient,
              distribution.total,
              Colors.purple,
            ),
            const SizedBox(height: 12),
            _buildDifficultyBar(
              DifficultyLevel.expert,
              distribution.expert,
              distribution.total,
              Colors.red,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDifficultyBar(
    DifficultyLevel level,
    int count,
    int total,
    Color color,
  ) {
    final percentage = total > 0 ? (count / total * 100) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              level.displayName,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              '$count (${percentage.toStringAsFixed(1)}%)',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: total > 0 ? count / total : 0,
            backgroundColor: Colors.grey[200],
            valueColor: AlwaysStoppedAnimation<Color>(color),
            minHeight: 8,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActionsCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.flash_on, color: AppColors.primary),
                SizedBox(width: 8),
                Text(
                  '快速操作',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildActionButton(
              icon: Icons.update,
              label: '更新词库',
              description: '检查新课程并更新',
              onTap: _updateDatabase,
            ),
            _buildActionButton(
              icon: Icons.auto_awesome,
              label: 'AI分析',
              description: '使用Gemini评估难度',
              onTap: _analyzeWithGemini,
            ),
            _buildActionButton(
              icon: Icons.category,
              label: 'AI分类',
              description: '词性、主题、记忆辅助分类',
              onTap: _classifyWords,
            ),
            _buildActionButton(
              icon: Icons.tune,
              label: '智能优化',
              description: '基于测试数据优化',
              onTap: _optimizeDatabase,
            ),
            _buildActionButton(
              icon: Icons.refresh,
              label: '重新生成',
              description: '完全重新生成词库',
              onTap: _generateDatabase,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required String description,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.primary),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  Widget _buildNavigationCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.explore, color: AppColors.primary),
                SizedBox(width: 8),
                Text(
                  '浏览与学习',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildNavigationButton(
              icon: Icons.map,
              label: '学习路径',
              description: '查看个性化学习计划',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const LearningPathPage(),
                  ),
                );
              },
            ),
            _buildNavigationButton(
              icon: Icons.book_outlined,
              label: '词汇浏览器',
              description: '按难度浏览所有单词',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const VocabularyBrowserPage(),
                  ),
                );
              },
            ),
            _buildNavigationButton(
              icon: Icons.category_outlined,
              label: '分类浏览',
              description: '按词性、主题、形近词等浏览',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const WordClassificationBrowserPage(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavigationButton({
    required IconData icon,
    required String label,
    required String description,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.success),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }
}

