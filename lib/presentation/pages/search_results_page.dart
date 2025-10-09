import 'package:flutter/material.dart';
import '../../services/tts_service.dart';
import '../widgets/global_search_dialog.dart';
import '../../models/lesson.dart';
import '../../data/default_lessons.dart';
import '../widgets/common/common_widgets.dart';
import '../themes/app_colors.dart';

/// 搜索结果展示页面
class SearchResultsPage extends StatelessWidget {
  final String query;
  final List<SearchResult> results;
  final String? message; // 可选的提示消息

  const SearchResultsPage({
    super.key,
    required this.query,
    required this.results,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text('搜索结果: "$query"'),
        backgroundColor: const Color(0xFF3B82F6),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              Navigator.pop(context);
              showDialog(
                context: context,
                builder: (context) => const GlobalSearchDialog(),
              );
            },
            tooltip: '重新搜索',
          ),
        ],
      ),
      body: results.isEmpty
          ? _buildNoResults(context)
          : _buildResultsList(context),
    );
  }

  /// 构建无结果页面
  Widget _buildNoResults(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 80,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 24),
            Text(
              '未找到相关单词',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '在所有课程中都没有找到包含 "$query" 的内容',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[500],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                showDialog(
                  context: context,
                  builder: (context) => const GlobalSearchDialog(),
                );
              },
              icon: const Icon(Icons.search),
              label: const Text('重新搜索'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue[600],
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建搜索结果列表
  Widget _buildResultsList(BuildContext context) {
    // 按课程分组结果
    final groupedResults = <int, List<SearchResult>>{};
    for (final result in results) {
      final lessonIndex = defaultLessons.indexOf(result.lesson);
      if (lessonIndex != -1) {
        groupedResults.putIfAbsent(lessonIndex, () => []).add(result);
      }
    }

    return Column(
      children: [
        // 搜索结果统计
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                spreadRadius: 1,
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Icon(
                Icons.info_outline,
                color: Colors.blue[600],
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                '找到 ${results.length} 个结果，涉及 ${groupedResults.length} 个课程',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[700],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        
        // 搜索结果列表
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: groupedResults.length,
            // 性能优化
            cacheExtent: 500,
            addAutomaticKeepAlives: false,
            physics: const BouncingScrollPhysics(),
            itemBuilder: (context, index) {
              final lessonIndex = groupedResults.keys.elementAt(index);
              final lesson = defaultLessons[lessonIndex];
              final lessonResults = groupedResults[lessonIndex]!;
              
              return _buildLessonResults(
                context,
                lesson,
                lessonIndex,
                lessonResults,
              );
            },
          ),
        ),
      ],
    );
  }

  /// 构建单个课程的搜索结果
  Widget _buildLessonResults(
    BuildContext context,
    Lesson lesson,
    int lessonIndex,
    List<SearchResult> lessonResults,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 课程标题
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue[50],
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.blue[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${lesson.lesson}',
                    style: TextStyle(
                      color: Colors.blue[700],
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lesson.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      Text(
                        '${lessonResults.length} 个匹配结果',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () {
                    // 这里可以跳转到课程详情页面
                    AppSnackBar.showInfo(
                      context,
                      '跳转到第${lesson.lesson}课',
                      duration: const Duration(seconds: 1),
                    );
                  },
                  icon: const Icon(Icons.arrow_forward_ios),
                  iconSize: 16,
                ),
              ],
            ),
          ),
          
          // 搜索结果项
          ...lessonResults.map((result) => _buildResultItem(context, result)),
        ],
      ),
    );
  }

  /// 构建单个搜索结果项
  Widget _buildResultItem(BuildContext context, SearchResult result) {
    final canSpeak = result.type == SearchResultType.sentence || result.type == SearchResultType.story;
    return InkWell(
      onTap: canSpeak
          ? () {
              final id = 'search_${result.lesson.lesson}_${result.text.hashCode}';
              TTSService().speakSentenceSlow(result.text, id: id);
            }
          : null,
      borderRadius: BorderRadius.circular(0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: Colors.grey[200]!),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 结果类型标签 + 播放按钮
            Row(
              children: [
                _buildTypeChip(result.type),
                const Spacer(),
                if (canSpeak)
                  IconButton(
                    tooltip: '朗读',
                    icon: const Icon(Icons.volume_up),
                    onPressed: () {
                      final id = 'search_${result.lesson.lesson}_${result.text.hashCode}';
                      TTSService().speakSentenceSlow(result.text, id: id);
                    },
                  ),
                Text(
                  _getTypeDescription(result.type),
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[500],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            
            // 高亮显示搜索内容
            _buildHighlightedText(result.text, result.word),
          ],
        ),
      ),
    );
  }

  /// 构建类型标签
  Widget _buildTypeChip(SearchResultType type) {
    Color color;
    IconData icon;
    String label;

    switch (type) {
      case SearchResultType.story:
        color = Colors.green;
        icon = Icons.article;
        label = '故事';
        break;
      case SearchResultType.sentence:
        color = Colors.orange;
        icon = Icons.format_quote;
        label = '句子';
        break;
      case SearchResultType.vocabulary:
        color = Colors.purple;
        icon = Icons.book;
        label = '词汇';
        break;
      case SearchResultType.question:
        color = Colors.blue;
        icon = Icons.quiz;
        label = '问题';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  /// 获取类型描述
  String _getTypeDescription(SearchResultType type) {
    switch (type) {
      case SearchResultType.story:
        return '故事内容';
      case SearchResultType.sentence:
        return '重点句子';
      case SearchResultType.vocabulary:
        return '词汇释义';
      case SearchResultType.question:
        return '练习题';
    }
  }

  /// 构建高亮文本
  Widget _buildHighlightedText(String text, String word) {
    final lowerText = text.toLowerCase();
    final lowerWord = word.toLowerCase();
    final index = lowerText.indexOf(lowerWord);
    
    if (index == -1) {
      return Text(
        text,
        style: const TextStyle(fontSize: 14),
      );
    }

    return RichText(
      text: TextSpan(
        children: [
          TextSpan(
            text: text.substring(0, index),
            style: const TextStyle(
              color: Colors.black87,
              fontSize: 14,
            ),
          ),
          TextSpan(
            text: text.substring(index, index + word.length),
            style: TextStyle(
              color: Colors.blue[600],
              fontWeight: FontWeight.bold,
              fontSize: 14,
              backgroundColor: Colors.yellow[100],
            ),
          ),
          TextSpan(
            text: text.substring(index + word.length),
            style: const TextStyle(
              color: Colors.black87,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
