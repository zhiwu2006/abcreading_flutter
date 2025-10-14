import 'package:flutter/material.dart';
import '../../../models/vocabulary_database.dart';
import '../../../services/vocabulary/vocabulary_database_service.dart';

/// 词汇分类浏览页面
/// 支持按词性、主题、形近词等多维度浏览单词
class WordClassificationBrowserPage extends StatefulWidget {
  const WordClassificationBrowserPage({super.key});

  @override
  State<WordClassificationBrowserPage> createState() =>
      _WordClassificationBrowserPageState();
}

class _WordClassificationBrowserPageState
    extends State<WordClassificationBrowserPage>
    with SingleTickerProviderStateMixin {
  final _dbService = VocabularyDatabaseService();
  
  VocabularyDatabase? _database;
  bool _isLoading = true;
  String? _error;

  // 分类模式
  late TabController _tabController;
  final List<String> _tabs = ['词性', '主题', '记忆辅助'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
    _loadDatabase();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadDatabase() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final db = await _dbService.loadDatabase();
      
      if (db == null) {
        setState(() {
          _error = '词库尚未生成，请先生成词库';
          _isLoading = false;
        });
        return;
      }

      setState(() {
        _database = db;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = '加载词库失败: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('词汇分类浏览'),
        bottom: _isLoading || _error != null
            ? null
            : TabBar(
                controller: _tabController,
                tabs: _tabs.map((tab) => Tab(text: tab)).toList(),
              ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadDatabase,
              icon: const Icon(Icons.refresh),
              label: const Text('重新加载'),
            ),
          ],
        ),
      );
    }

    if (_database == null) {
      return const Center(
        child: Text('暂无数据'),
      );
    }

    return TabBarView(
      controller: _tabController,
      children: [
        _buildPartOfSpeechView(),
        _buildThemeView(),
        _buildMemoryAidView(),
      ],
    );
  }

  /// 词性分类视图
  Widget _buildPartOfSpeechView() {
    // 按词性分组
    final groups = <PartOfSpeech, List<WordEntry>>{};
    
    for (final entry in _database!.words.entries) {
      final word = entry.value;
      if (word.partOfSpeech != null) {
        groups.putIfAbsent(word.partOfSpeech!, () => []).add(word);
      }
    }

    if (groups.isEmpty) {
      return _buildEmptyState('暂无词性分类数据', '请先使用 AI 分析功能对词汇进行分类');
    }

    // 排序（按单词数量降序）
    final sortedKeys = groups.keys.toList()
      ..sort((a, b) => groups[b]!.length.compareTo(groups[a]!.length));

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: sortedKeys.length,
      itemBuilder: (context, index) {
        final pos = sortedKeys[index];
        final words = groups[pos]!;
        
        return _buildCategoryCard(
          title: pos.displayName,
          subtitle: '${pos.shortName} • ${words.length} 个单词',
          icon: _getPartOfSpeechIcon(pos),
          color: _getPartOfSpeechColor(pos),
          onTap: () => _navigateToWordList(
            context,
            '${pos.displayName} (${pos.shortName})',
            words,
          ),
        );
      },
    );
  }

  /// 主题分类视图
  Widget _buildThemeView() {
    // 按主题分组
    final groups = <WordTheme, List<WordEntry>>{};
    
    for (final entry in _database!.words.entries) {
      final word = entry.value;
      for (final theme in word.themes) {
        groups.putIfAbsent(theme, () => []).add(word);
      }
    }

    if (groups.isEmpty) {
      return _buildEmptyState('暂无主题分类数据', '请先使用 AI 分析功能对词汇进行分类');
    }

    // 排序（按单词数量降序）
    final sortedKeys = groups.keys.toList()
      ..sort((a, b) => groups[b]!.length.compareTo(groups[a]!.length));

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: sortedKeys.length,
      itemBuilder: (context, index) {
        final theme = sortedKeys[index];
        final words = groups[theme]!;
        
        return _buildCategoryCard(
          title: theme.displayName,
          subtitle: '${words.length} 个单词',
          icon: theme.icon,
          color: _getThemeColor(theme),
          onTap: () => _navigateToWordList(
            context,
            theme.displayName,
            words,
          ),
        );
      },
    );
  }

  /// 记忆辅助视图
  Widget _buildMemoryAidView() {
    // 按记忆辅助类型分组
    final groups = <MemoryAidType, List<WordEntry>>{};
    
    for (final entry in _database!.words.entries) {
      final word = entry.value;
      if (word.memoryAids != null) {
        for (final type in word.memoryAids!.keys) {
          groups.putIfAbsent(type, () => []).add(word);
        }
      }
    }

    if (groups.isEmpty) {
      return _buildEmptyState('暂无记忆辅助数据', '请先使用 AI 分析功能生成记忆辅助信息');
    }

    // 排序
    final sortedKeys = groups.keys.toList()
      ..sort((a, b) => groups[b]!.length.compareTo(groups[a]!.length));

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: sortedKeys.length,
      itemBuilder: (context, index) {
        final type = sortedKeys[index];
        final words = groups[type]!;
        
        return _buildCategoryCard(
          title: type.displayName,
          subtitle: '${words.length} 个单词',
          icon: type.icon,
          color: _getMemoryAidColor(type),
          onTap: () => _navigateToMemoryAidList(
            context,
            type,
            words,
          ),
        );
      },
    );
  }

  /// 分类卡片
  Widget _buildCategoryCard({
    required String title,
    required String subtitle,
    required String icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        leading: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              icon,
              style: const TextStyle(fontSize: 28),
            ),
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(subtitle),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }

  /// 空状态
  Widget _buildEmptyState(String title, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.folder_open, size: 80, color: Colors.grey),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }

  /// 导航到单词列表
  void _navigateToWordList(
    BuildContext context,
    String title,
    List<WordEntry> words,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WordListPage(
          title: title,
          words: words,
        ),
      ),
    );
  }

  /// 导航到记忆辅助列表
  void _navigateToMemoryAidList(
    BuildContext context,
    MemoryAidType type,
    List<WordEntry> words,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MemoryAidListPage(
          type: type,
          words: words,
        ),
      ),
    );
  }

  /// 词性图标
  String _getPartOfSpeechIcon(PartOfSpeech pos) {
    switch (pos) {
      case PartOfSpeech.noun:
        return '📦';
      case PartOfSpeech.verb:
        return '⚡';
      case PartOfSpeech.adjective:
        return '🎨';
      case PartOfSpeech.adverb:
        return '🚀';
      case PartOfSpeech.pronoun:
        return '👤';
      case PartOfSpeech.preposition:
        return '🔗';
      case PartOfSpeech.conjunction:
        return '🤝';
      case PartOfSpeech.interjection:
        return '💬';
      case PartOfSpeech.article:
        return '📰';
      case PartOfSpeech.phrase:
        return '💭';
      case PartOfSpeech.other:
        return '📝';
    }
  }

  /// 词性颜色
  Color _getPartOfSpeechColor(PartOfSpeech pos) {
    switch (pos) {
      case PartOfSpeech.noun:
        return Colors.blue;
      case PartOfSpeech.verb:
        return Colors.green;
      case PartOfSpeech.adjective:
        return Colors.orange;
      case PartOfSpeech.adverb:
        return Colors.purple;
      case PartOfSpeech.pronoun:
        return Colors.teal;
      case PartOfSpeech.preposition:
        return Colors.cyan;
      case PartOfSpeech.conjunction:
        return Colors.amber;
      case PartOfSpeech.interjection:
        return Colors.pink;
      case PartOfSpeech.article:
        return Colors.indigo;
      case PartOfSpeech.phrase:
        return Colors.deepPurple;
      case PartOfSpeech.other:
        return Colors.grey;
    }
  }

  /// 主题颜色
  Color _getThemeColor(WordTheme theme) {
    final index = WordTheme.values.indexOf(theme);
    final colors = [
      Colors.red,
      Colors.pink,
      Colors.purple,
      Colors.deepPurple,
      Colors.indigo,
      Colors.blue,
      Colors.lightBlue,
      Colors.cyan,
      Colors.teal,
      Colors.green,
      Colors.lightGreen,
      Colors.lime,
      Colors.yellow,
      Colors.amber,
      Colors.orange,
      Colors.deepOrange,
      Colors.brown,
      Colors.blueGrey,
    ];
    return colors[index % colors.length];
  }

  /// 记忆辅助颜色
  Color _getMemoryAidColor(MemoryAidType type) {
    switch (type) {
      case MemoryAidType.similar:
        return Colors.blue;
      case MemoryAidType.synonym:
        return Colors.green;
      case MemoryAidType.antonym:
        return Colors.orange;
      case MemoryAidType.rootWord:
        return Colors.purple;
      case MemoryAidType.wordFamily:
        return Colors.teal;
      case MemoryAidType.collocation:
        return Colors.pink;
      case MemoryAidType.idiom:
        return Colors.indigo;
      case MemoryAidType.mnemonic:
        return Colors.amber;
    }
  }
}

/// 单词列表页面
class WordListPage extends StatefulWidget {
  final String title;
  final List<WordEntry> words;

  const WordListPage({
    super.key,
    required this.title,
    required this.words,
  });

  @override
  State<WordListPage> createState() => _WordListPageState();
}

class _WordListPageState extends State<WordListPage> {
  String _searchQuery = '';
  
  List<WordEntry> get _filteredWords {
    if (_searchQuery.isEmpty) {
      return widget.words;
    }
    
    return widget.words.where((word) {
      return word.word.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          word.meaning.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '${_filteredWords.length} 个单词',
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // 搜索框
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: InputDecoration(
                hintText: '搜索单词...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.grey[100],
              ),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value;
                });
              },
            ),
          ),
          
          // 单词列表
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _filteredWords.length,
              itemBuilder: (context, index) {
                final word = _filteredWords[index];
                return _buildWordCard(word);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWordCard(WordEntry word) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        title: Row(
          children: [
            Text(
              word.word,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (word.partOfSpeech != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  word.partOfSpeech!.shortName,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[700],
                  ),
                ),
              ),
            ],
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(word.meaning),
            if (word.exampleSentence != null) ...[
              const SizedBox(height: 4),
              Text(
                word.exampleSentence!,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ],
        ),
        trailing: Chip(
          label: Text(word.difficulty.displayName),
          backgroundColor: _getDifficultyColor(word.difficulty),
        ),
        onTap: () => _showWordDetail(word),
      ),
    );
  }

  void _showWordDetail(WordEntry word) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.5,
        maxChildSize: 0.9,
        builder: (_, controller) => WordDetailSheet(
          word: word,
          scrollController: controller,
        ),
      ),
    );
  }

  Color _getDifficultyColor(DifficultyLevel level) {
    switch (level) {
      case DifficultyLevel.elementary:
        return Colors.green.withValues(alpha: 0.2);
      case DifficultyLevel.intermediate:
        return Colors.blue.withValues(alpha: 0.2);
      case DifficultyLevel.advanced:
        return Colors.orange.withValues(alpha: 0.2);
      case DifficultyLevel.proficient:
        return Colors.red.withValues(alpha: 0.2);
      case DifficultyLevel.expert:
        return Colors.purple.withValues(alpha: 0.2);
    }
  }
}

/// 记忆辅助列表页面
class MemoryAidListPage extends StatelessWidget {
  final MemoryAidType type;
  final List<WordEntry> words;

  const MemoryAidListPage({
    super.key,
    required this.type,
    required this.words,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${type.icon} ${type.displayName}'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: words.length,
        itemBuilder: (context, index) {
          final word = words[index];
          final memoryAid = word.memoryAids![type];
          
          return _buildMemoryAidCard(word, memoryAid);
        },
      ),
    );
  }

  Widget _buildMemoryAidCard(WordEntry word, MemoryAid? aid) {
    if (aid == null) return const SizedBox.shrink();
    
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 主单词
            Text(
              word.word,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              word.meaning,
              style: TextStyle(color: Colors.grey[600]),
            ),
            
            if (aid.words.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 8),
              
              // 相关词汇
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: aid.words.map((relatedWord) {
                  return Chip(
                    label: Text(relatedWord),
                    backgroundColor: Colors.blue.withValues(alpha: 0.1),
                  );
                }).toList(),
              ),
            ],
            
            if (aid.explanation != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.amber.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('💡 ', style: TextStyle(fontSize: 18)),
                    Expanded(
                      child: Text(
                        aid.explanation!,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 单词详情底部表单
class WordDetailSheet extends StatelessWidget {
  final WordEntry word;
  final ScrollController scrollController;

  const WordDetailSheet({
    super.key,
    required this.word,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: ListView(
        controller: scrollController,
        padding: const EdgeInsets.all(24),
        children: [
          // 拖动条
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          
          // 单词标题
          Text(
            word.word,
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          
          // 词性和发音
          Row(
            children: [
              if (word.partOfSpeech != null)
                Chip(
                  label: Text(word.partOfSpeech!.shortName),
                  backgroundColor: Colors.grey[200],
                ),
              if (word.pronunciation != null) ...[
                const SizedBox(width: 8),
                Text(
                  '[${word.pronunciation}]',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          
          // 释义
          _buildSection('释义', word.meaning),
          
          // 例句
          if (word.exampleSentence != null)
            _buildSection('例句', word.exampleSentence!),
          
          // 主题分类
          if (word.themes.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              '主题分类',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: word.themes.map((theme) {
                return Chip(
                  label: Text('${theme.icon} ${theme.displayName}'),
                  backgroundColor: Colors.blue.withValues(alpha: 0.1),
                );
              }).toList(),
            ),
          ],
          
          // 记忆辅助
          if (word.memoryAids != null && word.memoryAids!.isNotEmpty) ...[
            const SizedBox(height: 24),
            const Text(
              '记忆辅助',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            ...word.memoryAids!.entries.map((entry) {
              return _buildMemoryAidSection(entry.key, entry.value);
            }),
          ],
          
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildSection(String title, String content) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          content,
          style: const TextStyle(fontSize: 16),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildMemoryAidSection(MemoryAidType type, MemoryAid aid) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(type.icon, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Text(
                type.displayName,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          if (aid.words.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: aid.words.map((w) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.grey[300]!),
                  ),
                  child: Text(w, style: const TextStyle(fontSize: 14)),
                );
              }).toList(),
            ),
          ],
          if (aid.explanation != null) ...[
            const SizedBox(height: 8),
            Text(
              aid.explanation!,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[700],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

