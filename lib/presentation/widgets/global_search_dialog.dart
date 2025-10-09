import 'package:flutter/material.dart';
import '../../models/lesson.dart';
import '../../data/default_lessons.dart';
import '../pages/search_results_page.dart';
import '../themes/app_colors.dart';

/// 全局搜索弹窗组件
class GlobalSearchDialog extends StatefulWidget {
  const GlobalSearchDialog({super.key});

  @override
  State<GlobalSearchDialog> createState() => _GlobalSearchDialogState();
}

class _GlobalSearchDialogState extends State<GlobalSearchDialog> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    // 自动聚焦到搜索框
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _searchFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  /// 执行搜索
  Future<void> _performSearch() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;

    setState(() {
      _isSearching = true;
    });

    // 搜索所有课程中包含该单词的句子
    final searchResults = <SearchResult>[];
    
    for (final lesson in defaultLessons) {
      // 搜索故事内容
      final storyMatches = _findWordInText(lesson.content, query);
      for (final match in storyMatches) {
        searchResults.add(SearchResult(
          lesson: lesson,
          text: match,
          type: SearchResultType.story,
          word: query,
        ));
      }

      // 搜索重点句子
      for (final sentence in lesson.sentences) {
        final sentenceText = sentence.text;
        if (_containsWord(sentenceText, query)) {
          searchResults.add(SearchResult(
            lesson: lesson,
            text: sentenceText,
            type: SearchResultType.sentence,
            word: query,
          ));
        }
      }

      // 搜索词汇释义
      for (final vocab in lesson.vocabulary) {
        if (_containsWord(vocab.meaning, query) || 
            _containsWord(vocab.word, query)) {
          searchResults.add(SearchResult(
            lesson: lesson,
            text: '${vocab.word}: ${vocab.meaning}',
            type: SearchResultType.vocabulary,
            word: query,
          ));
        }
      }

      // 搜索问题内容
      for (final question in lesson.questions) {
        final questionText = question.question;
        if (_containsWord(questionText, query)) {
          searchResults.add(SearchResult(
            lesson: lesson,
            text: questionText,
            type: SearchResultType.question,
            word: query,
          ));
        }
        // 搜索选项
        final optionsMap = question.options.optionsMap;
        for (final entry in optionsMap.entries) {
          final optionKey = entry.key;
          final optionText = entry.value;
          if (_containsWord(optionText, query)) {
            searchResults.add(SearchResult(
              lesson: lesson,
              text: '$questionText - $optionKey. $optionText',
              type: SearchResultType.question,
              word: query,
            ));
          }
        }
      }
    }

    setState(() {
      _isSearching = false;
    });

    // 关闭搜索弹窗
    Navigator.pop(context);

    // 跳转到搜索结果页面
    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => SearchResultsPage(
            query: query,
            results: searchResults,
          ),
        ),
      );
    }
  }

  /// 在文本中查找单词并返回包含该单词的句子
  List<String> _findWordInText(String text, String word) {
    final sentences = text.split(RegExp(r'[.!?。！？]'));
    final matches = <String>[];
    
    for (final sentence in sentences) {
      if (_containsWord(sentence, word)) {
        matches.add(sentence.trim());
      }
    }
    
    return matches;
  }

  /// 检查文本是否包含指定单词（不区分大小写）
  bool _containsWord(String text, String word) {
    return text.toLowerCase().contains(word.toLowerCase());
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 标题
            Row(
              children: [
                Icon(
                  Icons.search,
                  color: Colors.blue[600],
                  size: 28,
                ),
                const SizedBox(width: 12),
                const Text(
                  '全局搜索',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '搜索所有课程中包含指定单词的内容',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 24),
            
            // 搜索框
            TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              decoration: InputDecoration(
                hintText: '输入要搜索的单词...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey[300]!),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.blue[600]!, width: 2),
                ),
                filled: true,
                fillColor: Colors.grey[50],
              ),
              onChanged: (value) {
                setState(() {});
              },
              onSubmitted: (value) {
                _performSearch();
              },
            ),
            const SizedBox(height: 24),
            
            // 按钮
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('取消'),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _searchController.text.trim().isEmpty || _isSearching
                      ? null
                      : _performSearch,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue[600],
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                  child: _isSearching
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text('搜索'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 搜索结果数据模型
class SearchResult {
  final Lesson lesson;
  final String text;
  final SearchResultType type;
  final String word;

  SearchResult({
    required this.lesson,
    required this.text,
    required this.type,
    required this.word,
  });
}

/// 搜索结果类型
enum SearchResultType {
  story,      // 故事内容
  sentence,   // 重点句子
  vocabulary, // 词汇
  question,   // 问题
}
