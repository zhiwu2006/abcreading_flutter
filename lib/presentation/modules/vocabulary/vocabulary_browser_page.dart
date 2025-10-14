import 'package:flutter/material.dart';

import '../../../models/vocabulary_database.dart';
import '../../../services/vocabulary/vocabulary_database_service.dart';
import '../../themes/app_colors.dart';
import '../../widgets/common/common_widgets.dart';

/// 词汇浏览器页面
/// 按难度、标签浏览和搜索单词
class VocabularyBrowserPage extends StatefulWidget {
  const VocabularyBrowserPage({super.key});

  @override
  State<VocabularyBrowserPage> createState() => _VocabularyBrowserPageState();
}

class _VocabularyBrowserPageState extends State<VocabularyBrowserPage> {
  final VocabularyDatabaseService _databaseService =
      VocabularyDatabaseService();
  final TextEditingController _searchController = TextEditingController();

  VocabularyDatabase? _database;
  List<WordEntry> _filteredWords = [];
  DifficultyLevel? _selectedDifficulty;
  String _sortBy = 'word'; // word, difficulty, accuracy
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDatabase();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadDatabase() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final database = await _databaseService.loadDatabase();

      setState(() {
        _database = database;
        _filteredWords = database?.words.values.toList() ?? [];
        _isLoading = false;
      });

      _applyFilters();
    } catch (e) {
      setState(() {
        _isLoading = false;
      });

      if (mounted) {
        AppSnackBar.showError(context, '加载词库失败: $e');
      }
    }
  }

  void _applyFilters() {
    if (_database == null) return;

    List<WordEntry> words = _database!.words.values.toList();

    // 按难度筛选
    if (_selectedDifficulty != null) {
      words = words.where((w) => w.difficulty == _selectedDifficulty).toList();
    }

    // 按搜索关键词筛选
    final searchTerm = _searchController.text.toLowerCase();
    if (searchTerm.isNotEmpty) {
      words = words.where((w) {
        return w.word.toLowerCase().contains(searchTerm) ||
            w.meaning.toLowerCase().contains(searchTerm);
      }).toList();
    }

    // 排序
    switch (_sortBy) {
      case 'word':
        words.sort((a, b) => a.word.compareTo(b.word));
        break;
      case 'difficulty':
        words.sort((a, b) => a.difficulty.index.compareTo(b.difficulty.index));
        break;
      case 'accuracy':
        words.sort((a, b) {
          final aAcc = a.userAccuracy ?? -1;
          final bAcc = b.userAccuracy ?? -1;
          return aAcc.compareTo(bAcc);
        });
        break;
    }

    setState(() {
      _filteredWords = words;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('词汇浏览器'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort),
            onSelected: (value) {
              setState(() {
                _sortBy = value;
              });
              _applyFilters();
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'word',
                child: Text('按单词排序'),
              ),
              const PopupMenuItem(
                value: 'difficulty',
                child: Text('按难度排序'),
              ),
              const PopupMenuItem(
                value: 'accuracy',
                child: Text('按正确率排序'),
              ),
            ],
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _database == null
              ? _buildEmptyState()
              : Column(
                  children: [
                    _buildSearchBar(),
                    _buildDifficultyFilter(),
                    Expanded(child: _buildWordList()),
                  ],
                ),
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
              Icons.book_outlined,
              size: 80,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 24),
            const Text(
              '词库不存在',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              '请先在词库管理页面生成词库',
              style: TextStyle(fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: '搜索单词或释义...',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchController.clear();
                    _applyFilters();
                  },
                )
              : null,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        onChanged: (_) => _applyFilters(),
      ),
    );
  }

  Widget _buildDifficultyFilter() {
    return SizedBox(
      height: 50,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          _buildDifficultyChip(null, '全部'),
          const SizedBox(width: 8),
          ...DifficultyLevel.values.map(
            (level) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _buildDifficultyChip(level, level.displayName),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDifficultyChip(DifficultyLevel? level, String label) {
    final isSelected = _selectedDifficulty == level;

    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _selectedDifficulty = selected ? level : null;
        });
        _applyFilters();
      },
      backgroundColor: Colors.grey[200],
      selectedColor: AppColors.primary.withValues(alpha: 0.2),
      checkmarkColor: AppColors.primary,
    );
  }

  Widget _buildWordList() {
    if (_filteredWords.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            const Text(
              '没有找到匹配的单词',
              style: TextStyle(fontSize: 16),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: _filteredWords.length,
      padding: const EdgeInsets.all(16),
      itemBuilder: (context, index) {
        return _buildWordCard(_filteredWords[index]);
      },
    );
  }

  Widget _buildWordCard(WordEntry word) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => _showWordDetails(word),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      word.word,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  _buildDifficultyBadge(word.difficulty),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                word.meaning,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[700],
                ),
              ),
              if (word.userAccuracy != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.analytics,
                      size: 16,
                      color: Colors.grey[600],
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '正确率: ${word.userAccuracy!.toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Text(
                      '测试: ${word.testCount}次',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDifficultyBadge(DifficultyLevel difficulty) {
    final colors = {
      DifficultyLevel.elementary: Colors.green,
      DifficultyLevel.intermediate: Colors.blue,
      DifficultyLevel.advanced: Colors.orange,
      DifficultyLevel.proficient: Colors.purple,
      DifficultyLevel.expert: Colors.red,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: colors[difficulty]?.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        difficulty.displayName,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: colors[difficulty],
        ),
      ),
    );
  }

  void _showWordDetails(WordEntry word) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) {
          return SingleChildScrollView(
            controller: scrollController,
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        word.word,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    _buildDifficultyBadge(word.difficulty),
                  ],
                ),
                if (word.pronunciation != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    word.pronunciation!,
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey[600],
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 16),
                const Text(
                  '释义',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  word.meaning,
                  style: const TextStyle(fontSize: 16),
                ),
                if (word.exampleSentence != null) ...[
                  const SizedBox(height: 16),
                  const Text(
                    '例句',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    word.exampleSentence!,
                    style: const TextStyle(
                      fontSize: 14,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const Text(
                  '详细信息',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                _buildDetailRow('难度等级', word.difficulty.displayName),
                if (word.frequencyLevel != null)
                  _buildDetailRow('词频', word.frequencyLevel!),
                if (word.syllableCount > 0)
                  _buildDetailRow('音节数', '${word.syllableCount}'),
                if (word.rootAnalysis != null)
                  _buildDetailRow('词根分析', word.rootAnalysis!),
                _buildDetailRow(
                  '出现课程',
                  word.lessonNumbers.join(', '),
                ),
                if (word.testCount > 0) ...[
                  const SizedBox(height: 16),
                  const Text(
                    '学习数据',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildDetailRow(
                    '测试次数',
                    '${word.testCount}',
                  ),
                  if (word.userAccuracy != null)
                    _buildDetailRow(
                      '正确率',
                      '${word.userAccuracy!.toStringAsFixed(1)}%',
                    ),
                  if (word.lastTestedAt != null)
                    _buildDetailRow(
                      '最后测试',
                      _formatDate(word.lastTestedAt!),
                    ),
                  _buildDetailRow(
                    '状态',
                    word.needsReview ? '需要复习' : '掌握良好',
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }
}




