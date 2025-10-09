import 'package:flutter/material.dart';
import '../../models/lesson.dart';
import '../widgets/reading_preferences_widget.dart';
import '../../services/tts_service.dart';
import '../modules/lesson_editor/lesson_editor_module.dart';
import '../themes/app_colors.dart';

/// 课程内容组件
class LessonContent extends StatefulWidget {
  final Lesson lesson;
  final ReadingPreferences readingPreferences;
  final TTSService ttsService;
  final SyncProgressService progressService;
  final bool showChrome;
  final Function(bool) onChromeVisibilityChange;

  const LessonContent({
    super.key,
    required this.lesson,
    required this.readingPreferences,
    required this.ttsService,
    required this.progressService,
    required this.showChrome,
    required this.onChromeVisibilityChange,
  });

  @override
  State<LessonContent> createState() => _LessonContentState();
}

class _LessonContentState extends State<LessonContent>
    with TickerProviderStateMixin {
  late TabController _tabController;
  bool _isPlaying = false;
  double _scrollSpeed = 1.0;
  bool _isAutoScrolling = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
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
        children: [
          if (widget.showChrome) _buildTabBar(),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildReadingTab(),
                _buildVocabularyTab(),
                _buildSentencesTab(),
                _buildQuestionsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.blue,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(12),
          topRight: Radius.circular(12),
        ),
      ),
      child: TabBar(
        controller: _tabController,
        indicatorColor: Colors.white,
        labelColor: Colors.white,
        unselectedLabelColor: Colors.white70,
        tabs: const [
          Tab(
            icon: Icon(Icons.article),
            text: '阅读',
          ),
          Tab(
            icon: Icon(Icons.book),
            text: '词汇',
          ),
          Tab(
            icon: Icon(Icons.format_quote),
            text: '句子',
          ),
          Tab(
            icon: Icon(Icons.quiz),
            text: '练习',
          ),
        ],
      ),
    );
  }

  Widget _buildReadingTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 课程标题
          Text(
            widget.lesson.title,
            style: TextStyle(
              fontSize: widget.readingPreferences.fontSize + 4,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 16),
          
          // 课程内容
          Text(
            widget.lesson.content,
            style: TextStyle(
              fontSize: widget.readingPreferences.fontSize,
              height: widget.readingPreferences.lineHeight,
              color: Colors.black87,
            ),
          ),
          
          const SizedBox(height: 24),
          
          // 控制按钮
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              ElevatedButton.icon(
                onPressed: _togglePlayPause,
                icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
                label: Text(_isPlaying ? '暂停' : '播放'),
              ),
              ElevatedButton.icon(
                onPressed: _toggleAutoScroll,
                icon: Icon(_isAutoScrolling ? Icons.pause_circle : Icons.play_circle),
                label: Text(_isAutoScrolling ? '停止滚动' : '自动滚动'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildVocabularyTab() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: widget.lesson.vocabulary.length,
      // 性能优化
      itemExtent: 120, // 估算词汇卡片高度
      cacheExtent: 500,
      addAutomaticKeepAlives: false,
      physics: const BouncingScrollPhysics(),
      itemBuilder: (context, index) {
        final vocab = widget.lesson.vocabulary[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(
              vocab.word,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            subtitle: Text(vocab.meaning),
            trailing: IconButton(
              icon: const Icon(Icons.volume_up),
              onPressed: () => widget.ttsService.speak(vocab.word),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSentencesTab() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: widget.lesson.sentences.length,
      // 性能优化
      itemExtent: 150, // 估算卡片高度
      cacheExtent: 500,
      addAutomaticKeepAlives: false,
      physics: const BouncingScrollPhysics(),
      itemBuilder: (context, index) {
        final sentence = widget.lesson.sentences[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sentence.text,
                  style: TextStyle(
                    fontSize: widget.readingPreferences.fontSize,
                    height: widget.readingPreferences.lineHeight,
                  ),
                ),
                if (sentence.note.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Note: ${sentence.note}',
                    style: TextStyle(
                      fontSize: widget.readingPreferences.fontSize - 2,
                      fontStyle: FontStyle.italic,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.volume_up),
                      onPressed: () => widget.ttsService.speak(sentence.text),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildQuestionsTab() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: widget.lesson.questions.length,
      // 性能优化
      cacheExtent: 500,
      addAutomaticKeepAlives: false,
      physics: const BouncingScrollPhysics(),
      itemBuilder: (context, index) {
        final question = widget.lesson.questions[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${index + 1}. ${question.question}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                RadioListTile<String>(
                  title: Text(question.options.a),
                  value: 'a',
                  groupValue: null, // 这里可以添加状态管理
                  onChanged: (value) {
                    // 处理选择
                  },
                ),
                RadioListTile<String>(
                  title: Text(question.options.b),
                  value: 'b',
                  groupValue: null, // 这里可以添加状态管理
                  onChanged: (value) {
                    // 处理选择
                  },
                ),
                RadioListTile<String>(
                  title: Text(question.options.c),
                  value: 'c',
                  groupValue: null, // 这里可以添加状态管理
                  onChanged: (value) {
                    // 处理选择
                  },
                ),
                RadioListTile<String>(
                  title: Text(question.options.d),
                  value: 'd',
                  groupValue: null, // 这里可以添加状态管理
                  onChanged: (value) {
                    // 处理选择
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _togglePlayPause() {
    setState(() {
      _isPlaying = !_isPlaying;
    });
    
    if (_isPlaying) {
      widget.ttsService.speak(widget.lesson.content);
    } else {
      widget.ttsService.stop();
    }
  }

  void _toggleAutoScroll() {
    setState(() {
      _isAutoScrolling = !_isAutoScrolling;
    });
    
    if (_isAutoScrolling) {
      // 实现自动滚动逻辑
      _startAutoScroll();
    } else {
      // 停止自动滚动
    }
  }

  void _startAutoScroll() {
    // 这里可以实现自动滚动逻辑
    // 由于时间关系，这里只是示例
  }
}