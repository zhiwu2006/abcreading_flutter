import 'package:flutter/material.dart';
import '../../../services/memory/memory_card_service.dart';
import '../../../services/memory/review_scheduler_service.dart';
import '../../../services/memory/vocabulary_sync_service.dart';
import '../../../services/memory/familiarity_test_service.dart';
import '../../../services/vocabulary/vocabulary_database_service.dart';
import '../../../presentation/themes/app_colors.dart';
import '../../../presentation/widgets/common/common_widgets.dart';
import 'memory_card_study_page.dart';
import 'memory_statistics_page.dart';
import 'familiarity_test_page.dart';
import '../../pages/enhanced_lesson_list_page.dart';
import '../vocabulary/vocabulary_database_page.dart';

/// 单词记忆系统主页
/// 
/// 展示学习概览、今日任务、AI推荐等
class WordMemoryHomePage extends StatefulWidget {
  const WordMemoryHomePage({super.key});

  @override
  State<WordMemoryHomePage> createState() => _WordMemoryHomePageState();
}

class _WordMemoryHomePageState extends State<WordMemoryHomePage> {
  final _cardService = MemoryCardService();
  final _schedulerService = ReviewSchedulerService();
  final _syncService = VocabularySyncService();
  final _testService = FamiliarityTestService();
  final _vocabService = VocabularyDatabaseService();
  
  Map<String, dynamic>? _statistics;
  Map<String, dynamic>? _syncInfo;
  bool _isLoading = true;
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    
    try {
      // 1. 加载统计数据
      final stats = await _cardService.getStatistics();
      final syncInfo = await _syncService.getSyncInfo();
      
      setState(() {
        _statistics = stats;
        _syncInfo = syncInfo;
        _isLoading = false;
      });
      
      // 2. 检查智能词库
      final vocabDatabase = await _vocabService.loadDatabase();
      
      // 3. 检查是否需要熟悉度测试
      final currentTest = await _testService.getCurrentTest();
      final hasCards = stats['total'] > 0;
      
      // 4. 获取同步摘要
      final syncSummary = await _syncService.getSyncInfo();
      final hasSynced = syncSummary['hasSynced'] == true;
      final shouldSync = syncSummary['shouldSync'] == true;
      
      debugPrint('📊 决策信息: hasCards=$hasCards, hasSynced=$hasSynced, shouldSync=$shouldSync');
      
      // 5. 决策流程
      if (vocabDatabase != null && vocabDatabase.totalWords > 0) {
        if (!hasCards && currentTest == null && !hasSynced) {
          // 首次使用：无卡片 + 无测试 + 从未同步过 → 提示进行熟悉度测试
          debugPrint('📍 首次使用，提示熟悉度测试');
          _showFamiliarityTestPrompt(vocabDatabase.totalWords);
        } else if (currentTest != null && !currentTest.isCompleted) {
          // 有未完成的测试 → 提示继续测试
          debugPrint('📍 检测到未完成的测试，提示继续');
          _showContinueTestPrompt(currentTest);
        } else if (hasSynced && shouldSync) {
          // 已同步过但词库有更新 → 提示同步新内容
          debugPrint('📍 词库有更新，提示同步');
          _showSyncPrompt();
        } else if (!hasSynced && shouldSync && hasCards) {
          // 有卡片但从未正式同步（可能是手动导入）→ 提示同步
          debugPrint('📍 有卡片但未正式同步，提示同步');
          _showSyncPrompt();
        } else {
          debugPrint('📍 无需任何提示，显示正常页面');
        }
      }
    } catch (e) {
      debugPrint('❌ 加载数据失败: $e');
      setState(() => _isLoading = false);
    }
  }
  
  /// 显示熟悉度测试提示
  void _showFamiliarityTestPrompt(int wordCount) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      
      AppDialog.showConfirm(
        context,
        title: '发现 $wordCount 个单词',
        message: '为了更高效地学习，建议先进行快速熟悉度测试\n'
            '只需5-10分钟，筛选出需要学习的单词\n\n'
            '测试方式：看到单词，凭记忆判断是否认识\n'
            '• 左滑：认识\n'
            '• 右滑：不认识\n'
            '• 上滑：不确定',
        confirmText: '开始测试',
        cancelText: '全部导入',
      ).then((result) {
        if (result == true) {
          _startFamiliarityTest();
        } else if (result == false) {
          _syncVocabulary();
        }
      });
    });
  }

  /// 显示继续测试提示
  void _showContinueTestPrompt(TestProgress progress) {
    final remaining = progress.totalWords - progress.currentIndex;
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      
      AppDialog.showConfirm(
        context,
        title: '继续测试',
        message: '检测到未完成的熟悉度测试\n'
            '已测试: ${progress.currentIndex} / ${progress.totalWords}\n'
            '剩余: $remaining 个单词\n\n'
            '是否继续？',
        confirmText: '继续测试',
        cancelText: '稍后',
      ).then((confirmed) {
        if (confirmed == true) {
          _continueFamiliarityTest();
        }
      });
    });
  }
  
  /// 显示同步提示
  void _showSyncPrompt() {
    if (_syncInfo == null) return;
    
    final vocabCount = _syncInfo!['vocabTotalWords'] as int;
    if (vocabCount == 0) return;
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      
      AppDialog.showConfirm(
        context,
        title: '发现智能词库',
        message: '检测到智能词库有 $vocabCount 个单词\n是否立即同步到记忆系统？',
        confirmText: '立即同步',
        cancelText: '稍后',
      ).then((confirmed) {
        if (confirmed == true) {
          _syncVocabulary();
        }
      });
    });
  }

  /// 开始熟悉度测试
  Future<void> _startFamiliarityTest() async {
    try {
      // 加载智能词库
      final vocabDatabase = await _vocabService.loadDatabase();
      if (vocabDatabase == null) {
        if (mounted) {
          AppSnackBar.showError(context, '智能词库不存在');
        }
        return;
      }

      // 获取所有单词
      final words = vocabDatabase.words.keys.toList();
      if (words.isEmpty) {
        if (mounted) {
          AppSnackBar.showError(context, '词库中没有单词');
        }
        return;
      }

      // 开始新测试
      await _testService.startNewTest(words);

      // 导航到测试页面
      if (mounted) {
        final result = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) => const FamiliarityTestPage(),
          ),
        );

        // 测试完成后刷新数据
        if (result == true || result == null) {
          await _loadData();
        }
      }
    } catch (e) {
      debugPrint('❌ 启动测试失败: $e');
      if (mounted) {
        AppSnackBar.showError(context, '启动测试失败: $e');
      }
    }
  }

  /// 继续熟悉度测试
  Future<void> _continueFamiliarityTest() async {
    if (mounted) {
      final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => const FamiliarityTestPage(),
        ),
      );

      // 测试完成后刷新数据
      if (result == true || result == null) {
        await _loadData();
      }
    }
  }
  
  /// 执行同步
  Future<void> _syncVocabulary() async {
    setState(() => _isSyncing = true);
    
    try {
      String? progressMessage;
      
      // 显示进度对话框
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: const Text('正在同步'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 16),
                    Text(progressMessage ?? '准备中...'),
                  ],
                ),
              );
            },
          ),
        );
      }
      
      // 执行同步
      final syncedCount = await _syncService.syncVocabularyToMemory(
        onProgress: (message) {
          progressMessage = message;
          debugPrint('同步进度: $message');
        },
      );
      
      // 关闭进度对话框
      if (mounted) {
        Navigator.of(context).pop();
      }
      
      // 刷新数据
      await _loadData();
      
      // 显示成功提示
      if (mounted) {
        AppSnackBar.showSuccess(context, '✅ 成功同步 $syncedCount 个单词');
      }
    } catch (e) {
      debugPrint('❌ 同步失败: $e');
      
      // 关闭进度对话框
      if (mounted) {
        Navigator.of(context).pop();
        AppSnackBar.showError(context, '同步失败: $e');
      }
    } finally {
      setState(() => _isSyncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '单词记忆系统',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadData,
            tooltip: '刷新',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildStatisticsCard(),
                    const SizedBox(height: 16),
                    _buildTodayTasksCard(),
                    const SizedBox(height: 16),
                    _buildQuickActionsCard(),
                  ],
                ),
              ),
            ),
    );
  }

  /// 学习概览卡片
  Widget _buildStatisticsCard() {
    if (_statistics == null) return const SizedBox.shrink();
    
    final total = _statistics!['total'] as int;
    final mastered = _statistics!['mastered'] as int;
    final learning = _statistics!['learning'] as int;
    final reviewing = _statistics!['reviewing'] as int;
    final newWords = _statistics!['new'] as int;
    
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.analytics, color: Colors.white, size: 28),
              SizedBox(width: 8),
              Text(
                '学习概览',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatItem('总词汇', total.toString(), Icons.library_books),
              _buildStatItem('已掌握', mastered.toString(), Icons.check_circle),
              _buildStatItem('学习中', (learning + reviewing).toString(), Icons.school),
              _buildStatItem('新词', newWords.toString(), Icons.fiber_new),
            ],
          ),
          const SizedBox(height: 16),
          LinearProgressIndicator(
            value: total > 0 ? mastered / total : 0.0,
            backgroundColor: Colors.white30,
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
          ),
          const SizedBox(height: 8),
          Text(
            '掌握度: ${total > 0 ? (mastered / total * 100).toStringAsFixed(1) : 0}%',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.white70, size: 24),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }

  /// 今日任务卡片
  Widget _buildTodayTasksCard() {
    if (_statistics == null) return const SizedBox.shrink();
    
    final dueToday = _statistics!['today'] as int;
    final overdue = (_statistics!['due'] as int) - dueToday;
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.today, color: AppColors.primary, size: 28),
              SizedBox(width: 8),
              Text(
                '今日任务',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (dueToday > 0)
            _buildTaskButton(
              icon: Icons.refresh,
              title: '开始今日复习',
              subtitle: '$dueToday 个单词待复习',
              color: AppColors.primary,
              onTap: () => _startReview(dueToday),
            ),
          if (dueToday > 0) const SizedBox(height: 12),
          _buildTaskButton(
            icon: Icons.add_circle,
            title: '学习新词',
            subtitle: '从课程导入新单词',
            color: AppColors.success,
            onTap: _startLearningNew,
          ),
          if (overdue > 0) ...[
            const SizedBox(height: 12),
            _buildTaskButton(
              icon: Icons.warning_amber,
              title: '逾期复习',
              subtitle: '$overdue 个单词需要补习',
              color: AppColors.warning,
              onTap: () => _startReview(overdue, isOverdue: true),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTaskButton({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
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
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: color),
          ],
        ),
      ),
    );
  }

  /// 快捷功能卡片
  Widget _buildQuickActionsCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.dashboard, color: AppColors.primary, size: 24),
              SizedBox(width: 8),
              Text(
                '快捷功能',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildQuickAction(
                  icon: Icons.bar_chart,
                  label: '学习统计',
                  color: Colors.blue,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const MemoryStatisticsPage(),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 10),
                _buildQuickAction(
                  icon: Icons.import_contacts,
                  label: '导入课程',
                  color: Colors.green,
                  onTap: _importFromLessons,
                ),
                const SizedBox(width: 10),
                _buildQuickAction(
                  icon: Icons.storage,
                  label: '智能词库',
                  color: Colors.orange,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const VocabularyDatabasePage(),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 10),
                _buildQuickAction(
                  icon: Icons.sync,
                  label: '词库同步',
                  color: Colors.purple,
                  onTap: _isSyncing ? null : _syncVocabulary,
                  badge: _syncInfo?['shouldSync'] == true ? '!' : null,
                ),
                const SizedBox(width: 10),
                _buildQuickAction(
                  icon: Icons.filter_list,
                  label: '词汇筛选',
                  color: Colors.teal,
                  onTap: _startFamiliarityTest,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickAction({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback? onTap,
    String? badge,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(onTap == null ? 0.05 : 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  color: onTap == null ? color.withOpacity(0.5) : color,
                  size: 28,
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: onTap == null ? color.withOpacity(0.5) : color,
                  ),
                ),
              ],
            ),
            if (badge != null)
              Positioned(
                top: -4,
                right: -4,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ==================== 功能方法 ====================

  /// 开始复习
  Future<void> _startReview(int count, {bool isOverdue = false}) async {
    final cards = isOverdue
        ? await _schedulerService.getOverdueCards()
        : await _cardService.getTodayReviewCards();
    
    if (cards.isEmpty) {
      if (mounted) {
        AppSnackBar.showInfo(context, '暂无需要复习的单词');
      }
      return;
    }
    
    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MemoryCardStudyPage(
            cards: cards,
            isReview: true,
          ),
        ),
      ).then((_) => _loadData());
    }
  }

  /// 学习新词
  Future<void> _startLearningNew() async {
    if (mounted) {
      AppSnackBar.showInfo(context, '请先从课程列表导入单词');
      _importFromLessons();
    }
  }

  /// 从课程导入
  Future<void> _importFromLessons() async {
    if (mounted) {
      final result = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const EnhancedLessonListPage(
            selectMode: true,
          ),
        ),
      );
      
      if (result != null) {
        _loadData();
        if (mounted) {
          AppSnackBar.showSuccess(context, '导入成功！');
        }
      }
    }
  }
}

