import 'package:flutter/material.dart';
import '../../models/wrong_answer_record.dart';
import '../../services/wrong_answer_service.dart';
import '../../services/ai/gemini_test_generator.dart';
import '../../services/memory/memory_integration_service.dart';
import '../widgets/test/wrong_answer_card.dart';
import '../widgets/test/weakness_analysis_dialog.dart';
import '../themes/app_colors.dart';
import '../widgets/common/common_widgets.dart';

/// 错题本页面
class WrongAnswerReviewPage extends StatefulWidget {
  const WrongAnswerReviewPage({super.key});

  @override
  State<WrongAnswerReviewPage> createState() => _WrongAnswerReviewPageState();
}

class _WrongAnswerReviewPageState extends State<WrongAnswerReviewPage> {
  final WrongAnswerService _wrongAnswerService = WrongAnswerService();
  final GeminiTestGenerator _geminiTestGenerator = GeminiTestGenerator();
  final MemoryIntegrationService _integrationService = 
      MemoryIntegrationService();
  
  List<WrongAnswerRecord> _allRecords = [];
  List<WrongAnswerRecord> _filteredRecords = [];
  bool _isLoading = true;
  String _searchKeyword = '';
  String _sortBy = 'time'; // time, count, lesson
  int? _selectedLesson;
  
  @override
  void initState() {
    super.initState();
    _loadRecords();
  }

  Future<void> _loadRecords() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final records = await _wrongAnswerService.getAllRecords();
      
      if (mounted) {
        setState(() {
          _allRecords = records;
          _applyFilters();
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('❌ 加载错题失败: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _applyFilters() {
    List<WrongAnswerRecord> filtered = List.from(_allRecords);

    // 搜索过滤
    if (_searchKeyword.isNotEmpty) {
      filtered = filtered.where((record) {
        final keyword = _searchKeyword.toLowerCase();
        return record.word.toLowerCase().contains(keyword) ||
               record.correctAnswer.toLowerCase().contains(keyword);
      }).toList();
    }

    // 课程过滤
    if (_selectedLesson != null) {
      filtered = filtered.where((r) => r.lessonNumber == _selectedLesson).toList();
    }

    // 排序
    switch (_sortBy) {
      case 'time':
        filtered.sort((a, b) => b.timestamp.compareTo(a.timestamp));
        break;
      case 'count':
        filtered.sort((a, b) => b.wrongCount.compareTo(a.wrongCount));
        break;
      case 'lesson':
        filtered.sort((a, b) => a.lessonNumber.compareTo(b.lessonNumber));
        break;
    }

    setState(() {
      _filteredRecords = filtered;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '错题本',
          style: TextStyle(
            fontFamily: 'TimesNewRoman',
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppColors.error,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadRecords,
            tooltip: '刷新',
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              if (value == 'export') {
                _exportRecords();
              } else if (value == 'clear') {
                _confirmClearAll();
              } else if (value == 'import_to_memory') {
                _importToMemorySystem();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'import_to_memory',
                child: Row(
                  children: [
                    Icon(Icons.psychology, color: AppColors.primary),
                    SizedBox(width: 8),
                    Text('导入到记忆系统'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'export',
                child: Row(
                  children: [
                    Icon(Icons.file_download, size: 20),
                    SizedBox(width: 8),
                    Text('导出'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'clear',
                child: Row(
                  children: [
                    Icon(Icons.delete_sweep, size: 20, color: Colors.red),
                    SizedBox(width: 8),
                    Text('清空错题本', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFFFF5F5), Color(0xFFFFEBEE)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: _isLoading ? _buildLoading() : _buildContent(),
      ),
      floatingActionButton: _buildFloatingActions(),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: CircularProgressIndicator(),
    );
  }

  Widget _buildContent() {
    if (_allRecords.isEmpty) {
      return _buildEmptyState();
    }

    return Column(
      children: [
        _buildStatistics(),
        _buildFilters(),
        Expanded(
          child: _filteredRecords.isEmpty
              ? _buildNoResults()
              : _buildRecordsList(),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.check_circle_outline,
            size: 80,
            color: Colors.green[300],
          ),
          const SizedBox(height: 16),
          Text(
            '太棒了！还没有错题',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '继续保持，加油！',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatistics() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.red[400]!, Colors.red[600]!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.red.withOpacity(0.3),
            spreadRadius: 0,
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: FutureBuilder<Map<String, dynamic>>(
        future: _wrongAnswerService.getStatistics(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const SizedBox(height: 80);
          }

          final stats = snapshot.data!;
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatItem(
                '总错题',
                '${stats['total']}',
                Icons.error_outline,
              ),
              _buildStatItem(
                '未复习',
                '${stats['unreviewed']}',
                Icons.pending_actions,
              ),
              _buildStatItem(
                '近7天',
                '${stats['recentRecords']}',
                Icons.calendar_today,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.white, size: 28),
        const SizedBox(height: 8),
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
            color: Colors.white,
          ),
        ),
      ],
    );
  }

  Widget _buildFilters() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          // 搜索框
          TextField(
            decoration: InputDecoration(
              hintText: '搜索单词或释义',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
            onChanged: (value) {
              setState(() {
                _searchKeyword = value;
                _applyFilters();
              });
            },
          ),
          const SizedBox(height: 8),
          // 排序和筛选
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _sortBy,
                  decoration: InputDecoration(
                    labelText: '排序',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'time', child: Text('按时间')),
                    DropdownMenuItem(value: 'count', child: Text('按错误次数')),
                    DropdownMenuItem(value: 'lesson', child: Text('按课程')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _sortBy = value;
                        _applyFilters();
                      });
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _selectedLesson == null ? null : () {
                    setState(() {
                      _selectedLesson = null;
                      _applyFilters();
                    });
                  },
                  icon: const Icon(Icons.filter_list_off),
                  label: Text(_selectedLesson == null ? '全部课程' : '清除筛选'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRecordsList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _filteredRecords.length,
      itemBuilder: (context, index) {
        final record = _filteredRecords[index];
        return WrongAnswerCard(
          record: record,
          onDelete: () => _deleteRecord(record),
          onMarkReviewed: () => _markReviewed(record),
          onViewExplanation: () => _viewExplanation(record),
        );
      },
    );
  }

  Widget _buildNoResults() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off,
            size: 64,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            '没有找到匹配的错题',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingActions() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FloatingActionButton(
          heroTag: 'weakness',
          onPressed: _showWeaknessAnalysis,
          backgroundColor: Colors.orange,
          child: const Icon(Icons.analytics),
          tooltip: 'AI 薄弱点分析',
        ),
        const SizedBox(height: 12),
        FloatingActionButton(
          heroTag: 'practice',
          onPressed: _startPractice,
          backgroundColor: AppColors.primary,
          child: const Icon(Icons.school),
          tooltip: '专项练习',
        ),
      ],
    );
  }

  Future<void> _deleteRecord(WrongAnswerRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除"${record.word}"的错题记录吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('删除'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _wrongAnswerService.deleteRecord(record.id);
      _loadRecords();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已删除错题记录')),
        );
      }
    }
  }

  Future<void> _markReviewed(WrongAnswerRecord record) async {
    await _wrongAnswerService.markAsReviewed(record.id);
    _loadRecords();
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已标记为已复习')),
      );
    }
  }

  Future<void> _viewExplanation(WrongAnswerRecord record) async {
    // TODO: 显示解析对话框（可以复用 QuestionFeedbackDialog）
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('查看解析功能开发中')),
    );
  }

  Future<void> _showWeaknessAnalysis() async {
    if (_allRecords.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('还没有错题记录')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (_) => WeaknessAnalysisDialog(
        wrongAnswers: _allRecords,
        geminiTestGenerator: _geminiTestGenerator,
      ),
    );
  }

  void _startPractice() {
    // TODO: 基于错题生成专项练习
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('专项练习功能开发中')),
    );
  }

  Future<void> _exportRecords() async {
    try {
      final json = await _wrongAnswerService.exportToJson();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已导出 ${_allRecords.length} 条记录')),
        );
      }
      
      // TODO: 实现文件保存功能
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('导出失败: $e')),
        );
      }
    }
  }

  /// 导入错题到记忆系统
  Future<void> _importToMemorySystem() async {
    if (_filteredRecords.isEmpty) {
      if (mounted) {
        AppSnackBar.showInfo(context, '暂无错题可导入');
      }
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('导入到记忆系统'),
        content: Text(
          '将当前显示的 ${_filteredRecords.length} 个错题导入到单词记忆系统，'
          '帮助您系统性地复习这些单词。\n\n'
          '已存在的单词将被跳过。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('导入'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    if (mounted) {
      // 显示加载对话框
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    try {
      final syncedCount = await _integrationService.batchSyncFromWrongAnswers(
        _filteredRecords,
      );

      if (mounted) {
        Navigator.of(context).pop(); // 关闭加载对话框
        
        if (syncedCount > 0) {
          AppSnackBar.showSuccess(
            context,
            '✅ 已导入 $syncedCount 个单词到记忆系统',
          );
        } else {
          AppSnackBar.showInfo(
            context,
            'ℹ️ 这些单词已存在于记忆系统中',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(); // 关闭加载对话框
        AppSnackBar.showError(context, '导入失败: $e');
      }
    }
  }

  Future<void> _confirmClearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认清空'),
        content: const Text('确定要清空所有错题记录吗？此操作不可恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('清空'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _wrongAnswerService.clearAllRecords();
      _loadRecords();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已清空所有错题记录')),
        );
      }
    }
  }
}

