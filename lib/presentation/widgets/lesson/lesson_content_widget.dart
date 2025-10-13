// ============================================================================
// 课程内容组件 - 核心学习功能 (故事、词汇、句子、测试)
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../../../models/lesson.dart';
import '../../../models/reading_preferences.dart';
import '../../../providers/reading_preferences_provider.dart';
import '../../../providers/lesson_navigation_provider.dart';
import '../../../services/tts_service.dart';
import '../../modules/lesson_editor/services/data_management/sync_progress_service.dart';
import '../../../services/enhanced_dictionary_service.dart';
import '../../../services/gemini_service.dart';
import '../../../services/ai/ai_analysis_cache_service.dart';
import '../../../services/ai/ai_analysis_history_service.dart';
import '../../themes/app_colors.dart';
import '../common/draggable_floating_button.dart';
import '../common/common_widgets.dart';
import '../common/app_snackbar.dart';
import '../ai/ai_export_dialog.dart';
import '../ai/ai_analysis_history_dialog.dart';
import '../gemini_word_dialog.dart';
import '../word_definition_tabbed_dialog.dart';

/// 课程内容组件
/// 
/// 包含四个标签页：故事阅读、词汇学习、重点句子、练习题
/// 使用 Provider 管理阅读偏好状态
class LessonContent extends StatefulWidget {
  final Lesson lesson;
  final List<Lesson> allLessons;  // 所有可用课程（用于 AI 分析多课程选择）

  const LessonContent({
    super.key,
    required this.lesson,
    required this.allLessons,
  });

  @override
  State<LessonContent> createState() => _LessonContentState();
}

class _LessonContentState extends State<LessonContent>
    with TickerProviderStateMixin {
  late TabController _tabController;
  bool _isShowingWordDialog = false;
  String? _longPressHighlightedWord;
  final TTSService _ttsService = TTSService();
  final AIAnalysisCacheService _cacheService = AIAnalysisCacheService();
  final GeminiService _geminiService = GeminiService();
  
  // Getters to access Provider data from non-build methods
  ReadingPreferences get readingPreferences =>
      Provider.of<ReadingPreferencesProvider>(context, listen: false).preferences;
  
  SyncProgressService get progressService =>
      Provider.of<LessonNavigationProvider>(context, listen: false).progressService;
  
  void _setLongPressHighlight(String word) {
    if (_longPressHighlightedWord == word) return;
    setState(() {
      _longPressHighlightedWord = word;
    });
  }

  void _clearLongPressHighlight() {
    if (_longPressHighlightedWord == null) return;
    setState(() {
      _longPressHighlightedWord = null;
    });
  }
  Map<int, String> selectedAnswers = {};
  bool showResults = false;
  int score = 0;
  Set<String> highlightedWords = {};
  bool _showVocabularyHighlight = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    
    // 延迟初始化，等待 Provider 可用
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _updateHighlightedWords();
        _triggerAutoAnalysis();  // 触发自动分析
      }
    });
  }

  @override
  void didUpdateWidget(LessonContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lesson.lesson != widget.lesson.lesson) {
      // 切换课程时重置状态
      selectedAnswers.clear();
      showResults = false;
      score = 0;
      _updateHighlightedWords();
      
      // 取消旧课程的分析并开始新课程分析
      _cacheService.cancelAnalysis();
      _triggerAutoAnalysis();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final prefsProvider = Provider.of<ReadingPreferencesProvider>(context, listen: false);
    final newShowHighlight = prefsProvider.preferences.showVocabularyHighlight;
    if (_showVocabularyHighlight != newShowHighlight) {
      _showVocabularyHighlight = newShowHighlight;
      _updateHighlightedWords();
    }
  }

  void _updateHighlightedWords() {
    final prefsProvider = Provider.of<ReadingPreferencesProvider>(context, listen: false);
    if (prefsProvider.preferences.showVocabularyHighlight) {
      highlightedWords =
          widget.lesson.vocabulary.map((v) => v.word.toLowerCase()).toSet();
    } else {
      highlightedWords.clear();
    }
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _ttsService.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 从 Provider 获取阅读偏好和课程导航状态
    final prefsProvider = Provider.of<ReadingPreferencesProvider>(context);
    final readingPreferences = prefsProvider.preferences;
    final navProvider = Provider.of<LessonNavigationProvider>(context, listen: false);
    final progressService = navProvider.progressService;
    
    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withValues(alpha: 0.1),
                spreadRadius: 1,
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: TabBar(
            controller: _tabController,
            tabs: [
              _buildCompactTab(Icons.book, '阅读故事'),
              _buildCompactTab(Icons.visibility, '词汇学习'),
              _buildCompactTab(Icons.chat_bubble, '重点句子'),
              _buildCompactTab(Icons.quiz, '练习题'),
            ],
            labelColor: AppColors.primary,
            unselectedLabelColor: Colors.grey[600],
            indicatorColor: AppColors.primary,
            indicatorWeight: 3,
            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
            isScrollable: false,
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withValues(alpha: 0.1),
                      spreadRadius: 1,
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildStoryTab(),
                    _buildVocabularyTab(),
                    _buildSentencesTab(),
                    _buildQuizTab(),
                  ],
                ),
              ),
              // AI 分析按钮 - 可拖动的悬浮按钮
              DraggableFloatingButton(
                onPressed: _showAIAnalysis,
                icon: Icons.psychology,
                backgroundColor: AppColors.primary.withValues(alpha: 0.9),
                foregroundColor: Colors.white,
                tooltip: 'AI 智能分析（可拖动）',
                positionKey: 'ai_analysis_button',
              ),
              // 全屏按钮 - 所有 tab 都显示
              Positioned(
                right: 12,
                bottom: 12,
                child: FloatingActionButton(
                  mini: true,
                  onPressed: _showFullScreenForCurrentTab,
                  backgroundColor: Colors.black.withValues(alpha: 0.75),
                  foregroundColor: Colors.white,
                  child: const Icon(Icons.fullscreen),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 构建故事阅读标签页
  Widget _buildStoryTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.book, color: AppColors.primary, size: 24),
              const SizedBox(width: 8),
              const Text(
                '故事阅读',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: () => _speakFullStory(),
                icon: Icon(
                  _ttsService.isSpeakingId('full_story')
                      ? Icons.stop_circle
                      : Icons.play_circle,
                  color: AppColors.primary,
                ),
                tooltip: '朗读全文',
              ),
            ],
          ),
          const SizedBox(height: 24),
          _buildClickableContent(widget.lesson.content),
          if (readingPreferences.showVocabularyHighlight) ...[
            const SizedBox(height: 24),
            _buildVocabularyHighlightSection(),
          ] else ...[
            const SizedBox(height: 24),
            _buildHighlightDisabledSection(),
          ],
        ],
      ),
    );
  }

  /// 🎯 FULLSCREEN: 显示全屏阅读界面
  ///
  /// 功能特点：
  /// - 白底黑字配色方案 (已从 Sepia 色修改)
  /// - 支持单词点击朗读和长按查释义
  /// - 右上角浮动退出按钮
  /// - 沉浸式阅读体验
  ///
  /// 搜索关键词: FULLSCREEN, 全屏阅读, _showFullScreenReading
  /// 最后修改: 2025-01-XX (配色改为白底黑字)
  /// 触发自动分析
  Future<void> _triggerAutoAnalysis() async {
    try {
      // 检查用户设置
      final autoEnabled = Provider.of<ReadingPreferencesProvider>(
        context, 
        listen: false
      ).preferences.autoAnalysisEnabled;
      
      if (!autoEnabled) {
        print('⏸️ 自动分析已禁用');
        return;
      }
      
      // 检查 API Key
      final hasApiKey = await _geminiService.hasApiKey();
      if (!hasApiKey) {
        print('⚠️ 未配置 Gemini API Key，跳过自动分析');
        return;
      }
      
      // 启动后台分析
      print('🚀 启动自动分析: Lesson ${widget.lesson.lesson}');
      await _cacheService.startAutoAnalysis(widget.lesson);
      
      // 监听分析状态，失败时显示提示
      _cacheService.statusStream.listen((status) {
        if (status.state == AnalysisState.failed && mounted) {
          AppSnackBar.showError(
            context, 
            'AI 分析失败，点击 AI 分析按钮可重试'
          );
        }
      });
    } catch (e) {
      print('❌ 触发自动分析失败: $e');
    }
  }
  
  /// 显示 AI 分析对话框
  void _showAIAnalysis() async {
    // 检查缓存状态
    final status = _cacheService.getCurrentStatus();
    
    if (status.state == AnalysisState.completed && status.analysis != null) {
      // 缓存已完成，直接显示
      print('✅ 使用缓存的分析结果');
      _showCachedAnalysisDialog(status.analysis!);
    } else if (status.state == AnalysisState.analyzing) {
      // 正在分析，显示进度对话框
      print('⏳ 正在分析中，显示进度对话框');
      _showAnalyzingDialog();
    } else {
      // 未开始或失败，显示选择对话框
      print('📝 显示自定义分析对话框');
      showDialog(
        context: context,
        builder: (context) => AIExportDialog(
          allLessons: widget.allLessons,
          currentLesson: widget.lesson,
        ),
      );
    }
  }
  
  /// 显示缓存的分析结果
  void _showCachedAnalysisDialog(String analysis) {
    final lessonInfo = 'Lesson ${widget.lesson.lesson}: ${widget.lesson.title}';
    
    showDialog(
      context: context,
      builder: (context) => _CachedAnalysisDialog(
        lessonInfo: lessonInfo,
        analysis: analysis,
        onReanalyze: () {
          // 关闭当前对话框
          Navigator.pop(context);
          // 显示自定义分析对话框
          showDialog(
            context: context,
            builder: (context) => AIExportDialog(
              allLessons: widget.allLessons,
              currentLesson: widget.lesson,
            ),
          );
        },
      ),
    );
  }
  
  /// 显示正在分析的对话框
  void _showAnalyzingDialog() {
    final lessonInfo = 'Lesson ${widget.lesson.lesson}: ${widget.lesson.title}';
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _AnalyzingDialog(
        lessonInfo: lessonInfo,
        statusStream: _cacheService.statusStream,
        onCancel: () {
          _cacheService.cancelAnalysis();
          Navigator.pop(context);
        },
      ),
    );
  }

  /// 根据当前 tab 显示对应的全屏内容
  void _showFullScreenForCurrentTab() {
    _showUnifiedFullScreen(_tabController.index);
  }

  /// 显示统一的全屏视图，支持在内部切换tab
  void _showUnifiedFullScreen(int initialTabIndex) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'fullscreen',
      barrierColor: Colors.black26,
      pageBuilder: (context, anim1, anim2) {
        return _UnifiedFullScreenView(
          lesson: widget.lesson,
          initialTabIndex: initialTabIndex,
          ttsService: _ttsService,
          onTabChange: (newIndex) {
            _tabController.animateTo(newIndex);
          },
        );
      },
    );
  }

  /// 根据指定的 tab 索引显示对应的全屏内容
  void _showFullScreenForTab(int tabIndex) {
    switch (tabIndex) {
      case 0: // 阅读故事
        _showFullScreenReading();
        break;
      case 1: // 词汇学习
        _showFullScreenVocabulary();
        break;
      case 2: // 重点句子
        _showFullScreenSentences();
        break;
      case 3: // 练习题
        _showFullScreenQuiz();
        break;
    }
  }

  void _showFullScreenReading() async {
    await showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'fullscreen',
      barrierColor: Colors.black26,
      pageBuilder: (context, anim1, anim2) {
        return SafeArea(
          child: Material(
            color: Colors.white, // 🎨 THEME: 全屏阅读白色背景 (搜索: THEME)
            child: Stack(
              children: [
                Positioned.fill(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 8),
                        // 标题行
                        Row(
                          children: [
                            const Icon(Icons.menu_book,
                                color: Colors.black87, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '全文阅读',
                                style: TextStyle(
                                  color: Colors.black87,
                                  fontSize: readingPreferences.fontSize
                                          .toDouble() +
                                      2,
                                  fontWeight: FontWeight.w600,
                                  fontFamily:
                                      readingPreferences.fontFamilyStyle,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // 正文
                        DefaultTextStyle(
                          style: TextStyle(
                            color: Colors.black87,
                            height: 1.7,
                            fontSize:
                                readingPreferences.fontSize.toDouble(),
                            fontFamily:
                                readingPreferences.fontFamilyStyle,
                          ),
                          child: _buildClickableContent(widget.lesson.content),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: 16,
                  top: 16,
                  child: FloatingActionButton(
                    mini: true,
                    backgroundColor: Colors.black87,
                    foregroundColor: Colors.white,
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: const Icon(Icons.fullscreen_exit),
                  ),
                ),
              ],
            ),
          ),
        );
      },
      transitionDuration: const Duration(milliseconds: 200),
      transitionBuilder: (context, anim, _, child) {
        return FadeTransition(opacity: anim, child: child);
      },
    );
  }

  /// 构建可点击的文本内容
  Widget _buildClickableContent(String content) {
    final paragraphs = content.split('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: paragraphs.map((paragraph) {
        if (paragraph.trim().isEmpty) return const SizedBox(height: 8);

        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: _buildClickableParagraph(paragraph),
        );
      }).toList(),
    );
  }

  /// 🔍 WORD_CLICK: 构建可点击的段落 - 单词交互核心逻辑
  ///
  /// 功能特点：
  /// - 单词点击：朗读发音
  /// - 单词长按：显示释义弹窗
  /// - 词汇高亮：课程词汇下划线标记
  /// - 智能分词：正确处理标点符号
  ///
  /// 搜索关键词: WORD_CLICK, 单词点击, GestureDetector
  Widget _buildClickableParagraph(String paragraph) {
    final tokenReg = RegExp(r'(\s+|[.,!?;:"()[\]{}]|[^\s.,!?;:\"()\[\]{}]+)');
    final parts = tokenReg
        .allMatches(paragraph)
        .map((m) => m.group(0)!)
        .where((t) => t.isNotEmpty)
        .toList();
    final List<Widget> widgets = [];

    for (int i = 0; i < parts.length; i++) {
      final part = parts[i];

      if (part.isEmpty) continue;

      if (RegExp(r'^\s+$').hasMatch(part)) {
        // 空格部分
        widgets.add(Text(
          part,
          style: TextStyle(
            fontSize: readingPreferences.fontSize.toDouble(),
            color: Colors.black87,
            height: 1.6,
            fontFamily: readingPreferences.fontFamilyStyle,
          ),
        ));
      } else if (RegExp(r'^[.,!?;:"()[\]{}]+$').hasMatch(part)) {
        // 标点符号部分
        widgets.add(Text(
          part,
          style: TextStyle(
            fontSize: readingPreferences.fontSize.toDouble(),
            color: Colors.black87,
            height: 1.6,
            fontFamily: readingPreferences.fontFamilyStyle,
          ),
        ));
      } else {
        // 单词部分
        final cleanWord = part.replaceAll(RegExp(r'[^\w]'), '').toLowerCase();
        final isLongPressingThis = _longPressHighlightedWord == cleanWord;
        final shouldHighlight =
            readingPreferences.showVocabularyHighlight &&
                highlightedWords.contains(cleanWord);
        final isVocabWord = widget.lesson.vocabulary
            .any((vocab) => vocab.word.toLowerCase() == cleanWord);

        widgets.add(GestureDetector(
          onTap: () => _speakWord(part), // 🔊 TTS: 点击朗读
          onLongPressStart: (_) async {
            _setLongPressHighlight(cleanWord);
            try {
              await _showWordMeaning(context, cleanWord, part);
            } finally {
              _clearLongPressHighlight();
            }
          }, // 🔍 SEARCH: 长按开始即弹窗
          child: Container(
            decoration: BoxDecoration(
              color: isLongPressingThis
                  ? Colors.yellow[300]
                  : (shouldHighlight ? Colors.yellow[200] : null),
              borderRadius: BorderRadius.circular(2),
              border: isVocabWord
                  ? Border(
                      bottom: BorderSide(
                        color: AppColors.infoLight,
                        width: 1,
                        style: BorderStyle.solid,
                      ),
                    )
                  : null,
            ),
            child: Text(
              part,
              style: TextStyle(
                fontSize: readingPreferences.fontSize.toDouble(),
                fontWeight: (shouldHighlight || isLongPressingThis)
                    ? FontWeight.bold
                    : null,
                color: Colors.black87,
                height: 1.6,
                fontFamily: readingPreferences.fontFamilyStyle,
              ),
            ),
          ),
        ));
      }

      // 不再手动插入空格，由 token 本身携带空白；避免破坏标点。
    }

    return Wrap(
      children: widgets,
    );
  }

  /// 构建词汇高亮控制区域
  Widget _buildVocabularyHighlightSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.infoBackground,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.info),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb, color: AppColors.primary, size: 16),
              const SizedBox(width: 8),
              const Text(
                '点击词汇控制高亮显示',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.lesson.vocabulary.map((vocab) {
              final isHighlighted =
                  highlightedWords.contains(vocab.word.toLowerCase());
              return InkWell(
                onTap: () => _toggleWordHighlight(vocab.word),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isHighlighted ? Colors.yellow[200] : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isHighlighted
                          ? Colors.yellow[600]!
                          : AppColors.info,
                    ),
                  ),
                  child: Text(
                    vocab.word,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color:
                          isHighlighted ? Colors.yellow[800] : AppColors.primary,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  /// 构建高亮功能关闭提示区域
  Widget _buildHighlightDisabledSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, color: Colors.grey[600], size: 16),
              const SizedBox(width: 8),
              const Text(
                '词汇高亮已关闭',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            '您可以在左侧侧边栏的"阅读设置"中开启词汇高亮功能',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  /// 构建词汇学习标签页
  Widget _buildVocabularyTab() {
    final vocabularyList = widget.lesson.vocabulary;
    
    return Column(
      children: [
        // 固定头部
        Padding(
          padding: const EdgeInsets.all(24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.visibility, color: AppColors.success, size: 24),
              const SizedBox(width: 8),
              const Text(
                '词汇学习',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.successBackground,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.success),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.volume_up, color: AppColors.success, size: 14),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          '点击 🔊 朗读单词和释义',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.success,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        // 优化后的列表
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            itemCount: vocabularyList.length,
            cacheExtent: 500, // 增加缓存范围
            addAutomaticKeepAlives: false, // 减少内存占用
            addRepaintBoundaries: true, // 优化重绘
            physics: const BouncingScrollPhysics(), // 更流畅的滚动
            itemBuilder: (context, index) {
              return _buildVocabularyCard(vocabularyList[index], index);
            },
          ),
        ),
      ],
    );
  }

  /// 构建词汇卡片
  Widget _buildVocabularyCard(Vocabulary vocab, int index) {
    final vocabId = 'vocab-$index';
    final isPlaying = _ttsService.isSpeakingId(vocabId);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: AppColors.gradientSuccess,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.success, width: 2),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vocab.word,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                    fontFamily: readingPreferences.fontFamilyStyle,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  vocab.meaning,
                  style: TextStyle(
                    fontSize: 20,
                    color: Colors.grey[600],
                    fontFamily: readingPreferences.fontFamilyStyle,
                  ),
                ),
              ],
            ),
          ),
          Column(
            children: [
              IconButton(
                onPressed: () => _speakVocabulary(vocab, vocabId),
                icon: Icon(
                  isPlaying ? Icons.stop_circle : Icons.play_circle,
                  color: isPlaying ? AppColors.error : AppColors.success,
                  size: 32,
                ),
                tooltip: '朗读单词和释义',
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildMiniSpeakButton(
                      '🔊 单词',
                      () => _ttsService
                          .speakWord(vocab.word, id: '$vocabId-word'),
                      '$vocabId-word',
                      AppColors.primary),
                  const SizedBox(width: 4),
                  _buildMiniSpeakButton(
                      '🔊 释义',
                      () => _ttsService.speak(vocab.meaning.split(';')[0],
                          id: '$vocabId-meaning'),
                      '$vocabId-meaning',
                      Colors.purple),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 构建小型朗读按钮
  Widget _buildMiniSpeakButton(
      String text, VoidCallback onTap, String id, Color color) {
    final isPlaying = _ttsService.isSpeakingId(id);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isPlaying ? color : color.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 10,
            color: isPlaying ? Colors.white : color,
          ),
        ),
      ),
    );
  }

  /// 构建重点句子标签页
  Widget _buildSentencesTab() {
    final sentencesList = widget.lesson.sentences;
    
    return Column(
      children: [
        // 固定头部
        Padding(
          padding: const EdgeInsets.all(24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.chat_bubble, color: Colors.purple, size: 24),
              const SizedBox(width: 8),
              const Text(
                '重点句子解析',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.purple[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.purple[200]!),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.volume_up, color: Colors.purple[600], size: 14),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          '点击 🔊 朗读句子',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.purple,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        // 优化后的列表
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            itemCount: sentencesList.length,
            cacheExtent: 500, // 增加缓存范围
            addAutomaticKeepAlives: false, // 减少内存占用
            addRepaintBoundaries: true, // 优化重绘
            physics: const BouncingScrollPhysics(), // 更流畅的滚动
            itemBuilder: (context, index) {
              return _buildSentenceCard(sentencesList[index], index);
            },
          ),
        ),
      ],
    );
  }

  /// 构建句子卡片
  Widget _buildSentenceCard(Sentence sentence, int index) {
    final sentenceId = 'sentence-$index';
    final isPlaying = _ttsService.isSpeakingId(sentenceId);

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: AppColors.gradientLesson,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.purple[200]!, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '"${sentence.text}"',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w500,
                    fontStyle: FontStyle.italic,
                    color: Colors.black87,
                    fontFamily: readingPreferences.fontFamilyStyle,
                  ),
                ),
              ),
              IconButton(
                onPressed: () =>
                    _ttsService.speak(sentence.text, id: sentenceId),
                icon: Icon(
                  isPlaying ? Icons.stop_circle : Icons.play_circle,
                  color: isPlaying ? AppColors.error : Colors.purple,
                  size: 28,
                ),
                tooltip: '朗读句子',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.purple[100]!),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '📝 解析：',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.purple,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    sentence.note,
                    style: TextStyle(
                      fontSize: 20,
                      color: Colors.grey[600],
                      fontFamily: readingPreferences.fontFamilyStyle,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              _buildMiniSpeakButton(
                  '🔊 慢速',
                  () => _ttsService
                      .speakSentenceSlow(sentence.text, id: '$sentenceId-slow'),
                  '$sentenceId-slow',
                  Colors.indigo),
              const SizedBox(width: 8),
              _buildMiniSpeakButton(
                  '🔊 快速',
                  () => _ttsService
                      .speakSentenceFast(sentence.text, id: '$sentenceId-fast'),
                  '$sentenceId-fast',
                  AppColors.warning),
            ],
          ),
        ],
      ),
    );
  }

  /// 构建练习题标签页
  Widget _buildQuizTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.quiz, color: AppColors.warning, size: 24),
              const SizedBox(width: 8),
              const Text(
                '练习题',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const Spacer(),
              if (showResults) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.successBackground,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.emoji_events,
                          color: AppColors.success, size: 16),
                      const SizedBox(width: 4),
                      Text(
                        '得分: $score/${widget.lesson.questions.length}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: _resetQuiz,
                  icon: const Icon(Icons.refresh),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 24),
          ...widget.lesson.questions.asMap().entries.map((entry) {
            final qIndex = entry.key;
            final question = entry.value;
            return _buildQuestionCard(question, qIndex);
          }).toList(),
          if (!showResults) ...[
            const SizedBox(height: 24),
            _buildSubmitSection(),
          ],
        ],
      ),
    );
  }

  /// 构建问题卡片
  Widget _buildQuestionCard(Question question, int qIndex) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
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
              Expanded(
                child: Text(
                  question.q,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                    fontFamily: readingPreferences.fontFamilyStyle,
                  ),
                ),
              ),
              IconButton(
                onPressed: () =>
                    _ttsService.speak(question.q, id: 'question-$qIndex'),
                icon: Icon(
                  _ttsService.isSpeakingId('question-$qIndex')
                      ? Icons.stop_circle
                      : Icons.play_circle,
                  color: AppColors.warning,
                ),
                tooltip: '朗读题目',
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...['A', 'B', 'C', 'D'].map((key) {
            final value = question.options.getOption(key);
            if (value == null) return const SizedBox.shrink();

            final isSelected = selectedAnswers[qIndex] == key;
            final isCorrect = question.answer == key;
            final isWrong = showResults && isSelected && !isCorrect;
            final shouldShowCorrect = showResults && isCorrect;

            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                onTap:
                    showResults ? null : () => _handleAnswerSelect(qIndex, key),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isWrong
                        ? AppColors.errorBackground
                        : shouldShowCorrect
                            ? AppColors.successBackground
                            : isSelected
                                ? AppColors.infoBackground
                                : Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isWrong
                          ? AppColors.errorLight
                          : shouldShowCorrect
                              ? AppColors.successLight
                              : isSelected
                                  ? AppColors.infoLight
                                  : Colors.grey[200]!,
                      width: 2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$key. $value',
                          style: TextStyle(
                            fontSize: 20,
                            color: isWrong
                                ? AppColors.errorDark
                                : shouldShowCorrect
                                    ? AppColors.successDark
                                    : isSelected
                                        ? AppColors.primaryDark
                                        : Colors.black87,
                            fontFamily:
                                readingPreferences.fontFamilyStyle,
                          ),
                        ),
                      ),
                      if (showResults) ...[
                        if (isCorrect)
                          const Icon(Icons.check_circle,
                              color: AppColors.success, size: 20)
                        else if (isWrong)
                          const Icon(Icons.cancel, color: AppColors.error, size: 20),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  /// 🎨 UI: 构建紧凑型标签页 - 响应式布局
  ///
  /// 功能：
  /// - 根据屏幕宽度自动调整显示模式
  /// - 宽屏：图标 + 文字水平排列
  /// - 窄屏：仅显示图标，节省空间
  ///
  /// 搜索关键词: COMPACT_TAB, 响应式标签, _buildCompactTab
  Widget _buildCompactTab(IconData icon, String text) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // 获取屏幕宽度
        final screenWidth = MediaQuery.of(context).size.width;
        final tabWidth = screenWidth / 4; // 4个标签平分宽度

        // 如果每个标签宽度小于80px，只显示图标
        if (tabWidth < 80) {
          return Tab(
            height: 40, // 固定高度，只显示图标
            child: Icon(icon, size: 20),
          );
        }
        // 如果每个标签宽度小于120px，显示图标和简化文字
        else if (tabWidth < 120) {
          final shortText = _getShortText(text);
          return Tab(
            height: 40,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    shortText,
                    style: const TextStyle(fontSize: 11),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          );
        }
        // 宽屏模式：显示完整图标和文字
        else {
          return Tab(
            height: 40,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    text,
                    style: const TextStyle(fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          );
        }
      },
    );
  }

  /// 获取简化文字
  String _getShortText(String text) {
    switch (text) {
      case '阅读故事':
        return '阅读';
      case '词汇学习':
        return '词汇';
      case '重点句子':
        return '句子';
      case '练习题':
        return '练习';
      default:
        return text.length > 2 ? text.substring(0, 2) : text;
    }
  }

  /// 构建提交答案区域
  Widget _buildSubmitSection() {
    return Center(
      child: Column(
        children: [
          ElevatedButton(
            onPressed: selectedAnswers.length == widget.lesson.questions.length
                ? _submitQuiz
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.warning,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              '提交答案',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '已完成 ${selectedAnswers.length}/${widget.lesson.questions.length} 题',
            style: const TextStyle(
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  // 辅助方法
  void _speakFullStory() {
    _ttsService.speak(widget.lesson.content, id: 'full_story');
  }

  void _speakWord(String word) {
    _ttsService.speakWord(word);
  }

  /// 🔍 SEARCH: 显示单词释义弹窗 - 长按单词查释义核心功能
  ///
  /// 功能流程：
  /// 1. 优先查找课程词汇表中的释义
  /// 2. 如果没找到，查询离线字典 (ECDICT)
  /// 3. 找到则显示释义弹窗 (包含朗读功能)
  /// 4. 都没找到则显示在线查词选项对话框
  ///
  /// 🚀 性能优化：添加即时加载指示器，避免用户感觉延迟
  ///
  /// 搜索关键词: SEARCH, 单词释义, _showWordMeaning, 离线字典
  Future<void> _showWordMeaning(
      BuildContext context, String cleanWord, String originalWord) async {
    if (_isShowingWordDialog) return;
    // 查找对应的词汇释义
    final vocabulary = widget.lesson.vocabulary.firstWhere(
      (vocab) => vocab.word.toLowerCase() == cleanWord,
      orElse: () => Vocabulary(word: originalWord, meaning: ''),
    );

    // 如果找到了课程词汇，显示课程词汇释义
    if (vocabulary.meaning.isNotEmpty) {
      _isShowingWordDialog = true;
      await showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Icon(Icons.translate, color: AppColors.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    vocabulary.word,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => _ttsService.speakWord(vocabulary.word),
                  icon: Icon(
                    Icons.volume_up,
                    color: AppColors.primary,
                    size: 20,
                  ),
                  tooltip: '朗读单词',
                ),
              ],
            ),
            content: Container(
              constraints: const BoxConstraints(maxWidth: 300),
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.infoBackground,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.info),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.lightbulb_outline,
                            color: AppColors.primary, size: 16),
                        const SizedBox(width: 8),
                        const Text(
                          '中文释义',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    vocabulary.meaning,
                    style: const TextStyle(
                      fontSize: 16,
                      color: Colors.black87,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      TextButton.icon(
                        onPressed: () =>
                            _ttsService.speakWord(vocabulary.word),
                        icon: const Icon(Icons.play_circle, size: 18),
                        label: const Text('朗读单词'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.success,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _ttsService
                            .speak(vocabulary.meaning.split(';')[0]),
                        icon: const Icon(Icons.record_voice_over, size: 18),
                        label: const Text('朗读释义'),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.purple[600],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('关闭'),
              ),
            ],
          );
        },
      );
      _isShowingWordDialog = false;
    } else {
      // 🚀 性能优化：立即显示加载指示器，避免用户感觉卡顿
      _isShowingWordDialog = true;
      
      // 显示加载对话框
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  '查询中 "$originalWord"',
                  style: const TextStyle(fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  '正在查询词典...',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        },
      );
      
      // 如果没有找到课程词汇释义，尝试查询离线字典
      try {
        final dictionaryEntry =
            await EnhancedDictionaryService.lookupWord(cleanWord).timeout(
          const Duration(seconds: 5), // 添加超时保护
          onTimeout: () => null,
        );

        // 关闭加载对话框
        Navigator.of(context).pop();

        if (dictionaryEntry != null) {
          // 显示离线字典释义
          await _showDictionaryMeaning(context, dictionaryEntry, originalWord);
        } else {
          // 显示 Gemini AI 查询选项
          await _showGeminiQueryOption(context, cleanWord, originalWord);
        }
      } catch (e) {
        // 关闭加载对话框
        if (Navigator.canPop(context)) {
          Navigator.of(context).pop();
        }
        // 出错显示提示
        AppSnackBar.showError(
          context,
          '查询失败，请检查网络连接',
          duration: const Duration(seconds: 2),
        );
      } finally {
        _isShowingWordDialog = false;
      }
    }
  }

  

  /// 🔍 DICTIONARY: 显示离线字典释义弹窗（带 Gemini 选项卡）
  ///
  /// 功能：显示从 ECDICT 离线字典查询到的单词释义
  /// 包含音标、中文释义、朗读功能等完整信息
  /// 支持切换到 Gemini AI 查询
  ///
  /// 搜索关键词: DICTIONARY, 离线字典, _showDictionaryMeaning
  Future<void> _showDictionaryMeaning(
      BuildContext context, DictionaryResult entry, String originalWord) async {
    _isShowingWordDialog = true;
    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return WordDefinitionTabbedDialog(
          word: entry.word,
          dictionaryResult: entry,
          ttsService: _ttsService,
        );
      },
    );
    _isShowingWordDialog = false;
  }

  /// 旧的单独字典对话框（保留作为备用）

  /// 🤖 GEMINI: 显示 Gemini AI 查询选项
  ///
  /// 功能：当没有找到课程词汇和离线字典时，提供 Gemini AI 查询选项
  ///
  /// 搜索关键词: GEMINI, AI查询, _showGeminiQueryOption
  Future<void> _showGeminiQueryOption(
      BuildContext context, String cleanWord, String originalWord) async {
    if (_isShowingWordDialog) return;
    
    _isShowingWordDialog = true;
    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(Icons.psychology, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '未找到释义',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '单词 "$originalWord" 在课程词汇和离线字典中都没有找到释义。',
                style: const TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.infoBackground,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.info),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.psychology, color: AppColors.primaryDark, size: 16),
                        const SizedBox(width: 8),
                        Text(
                          '使用 Gemini AI 查询',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '通过 Google AI Studio 的 Gemini API 获取详细的单词释义，包括发音、定义、例句和词源信息。',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.primaryDark,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            ElevatedButton.icon(
              onPressed: () async {
                Navigator.of(context).pop();
                await _queryGeminiWord(context, cleanWord, originalWord);
              },
              icon: const Icon(Icons.psychology, size: 16),
              label: const Text('AI 查询'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        );
      },
    );
    _isShowingWordDialog = false;
  }

  /// 🤖 GEMINI: 查询 Gemini AI 单词释义
  ///
  /// 功能：调用 Gemini API 查询单词释义并显示结果
  ///
  /// 搜索关键词: GEMINI, AI查询, _queryGeminiWord
  Future<void> _queryGeminiWord(
      BuildContext context, String cleanWord, String originalWord) async {
    if (_isShowingWordDialog) return;
    
    final geminiService = GeminiService();
    
    // 检查是否已配置 API Key
    final hasApiKey = await geminiService.hasApiKey();
    if (!hasApiKey) {
      _showSnackBar('请先在设置中配置 Gemini API Key', isError: true);
      return;
    }

    _isShowingWordDialog = true;
    
    // 显示加载对话框
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(
                '正在查询 "$originalWord"...',
                style: const TextStyle(fontSize: 16),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                '通过 Gemini AI 获取详细释义',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        );
      },
    );

    try {
      // 调用 Gemini API
      final definition = await geminiService.queryWord(cleanWord);
      
      // 关闭加载对话框
      Navigator.of(context).pop();
      
      // 显示结果
      await showDialog(
        context: context,
        builder: (BuildContext context) {
          return GeminiWordDialog(
            definition: definition,
            ttsService: _ttsService,
          );
        },
      );
      
    } catch (e) {
      // 关闭加载对话框
      Navigator.of(context).pop();
      
      // 显示错误信息
      _showSnackBar('查询失败: $e', isError: true);
    }
    
    _isShowingWordDialog = false;
  }

  /// 显示提示消息
  void _showSnackBar(String message, {bool isError = false}) {
    if (mounted) {
      if (isError) {
        AppSnackBar.showError(
          context,
          message,
          duration: const Duration(seconds: 3),
        );
      } else {
        AppSnackBar.showSuccess(
          context,
          message,
          duration: const Duration(seconds: 3),
        );
      }
    }
  }

  /// 打开在线词典
  void _openOnlineDictionary(
      BuildContext context, String word, String type) async {
    Navigator.of(context).pop(); // 关闭对话框

    String url;
    String dictName;
    switch (type) {
      case 'youdao':
        url = 'https://dict.youdao.com/search?q=$word';
        dictName = '有道词典';
        break;
      case 'baidu':
        url = 'https://fanyi.baidu.com/#en/zh/$word';
        dictName = '百度翻译';
        break;
      case 'iciba':
        url = 'https://www.iciba.com/word?w=$word';
        dictName = '金山词霸';
        break;
      default:
        url = 'https://dict.youdao.com/search?q=$word';
        dictName = '有道词典';
    }

    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);

        // 显示成功提示
        if (context.mounted) {
          AppSnackBar.showSuccess(
            context,
            '已打开 $dictName 查询 "$word"',
            duration: const Duration(seconds: 2),
          );
        }
      } else {
        throw Exception('无法打开链接');
      }
    } catch (e) {
      // 如果打开失败，提供复制链接选项
      if (context.mounted) {
        // 这个有 action，暂时保持原样或使用自定义 SnackBar
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('无法打开词典，已复制链接到剪贴板'),
            backgroundColor: AppColors.warning,
            duration: const Duration(seconds: 3),
            action: SnackBarAction(
              label: '重试',
              textColor: Colors.white,
              onPressed: () => _openOnlineDictionary(context, word, type),
            ),
          ),
        );

        // 复制链接到剪贴板
        await Clipboard.setData(ClipboardData(text: url));
      }
    }
  }

  void _speakVocabulary(Vocabulary vocab, String id) {
    _ttsService.speak('${vocab.word}. ${vocab.meaning}', id: id);
  }

  void _toggleWordHighlight(String word) {
    setState(() {
      final lowerWord = word.toLowerCase();
      if (highlightedWords.contains(lowerWord)) {
        highlightedWords.remove(lowerWord);
      } else {
        highlightedWords.add(lowerWord);
      }
    });
  }

  void _handleAnswerSelect(int questionIndex, String answer) {
    if (!showResults) {
      setState(() {
        selectedAnswers[questionIndex] = answer;
      });
    }
  }

  void _submitQuiz() async {
    final correctCount = widget.lesson.questions.asMap().entries.fold<int>(
      0,
      (count, entry) {
        final index = entry.key;
        final question = entry.value;
        return selectedAnswers[index] == question.answer ? count + 1 : count;
      },
    );

    setState(() {
      score = correctCount;
      showResults = true;
    });

    // 保存分数到进度服务
    await progressService
        .updateLessonScore(widget.lesson.lesson.toString(), correctCount);

    // 显示结果对话框
    if (mounted) {
      _showResultDialog(correctCount);
    }
  }

  void _showResultDialog(int correctCount) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('测试完成！'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              correctCount >= widget.lesson.questions.length * 0.8
                  ? Icons.emoji_events
                  : correctCount >= widget.lesson.questions.length * 0.6
                      ? Icons.thumb_up
                      : Icons.school,
              size: 48,
              color: correctCount >= widget.lesson.questions.length * 0.8
                  ? Colors.amber
                  : correctCount >= widget.lesson.questions.length * 0.6
                      ? AppColors.success
                      : AppColors.primary,
            ),
            const SizedBox(height: 16),
            Text(
              '您的得分：$correctCount/${widget.lesson.questions.length}',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '正确率：${(correctCount / widget.lesson.questions.length * 100).toStringAsFixed(1)}%',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              correctCount >= widget.lesson.questions.length * 0.8
                  ? '🎉 太棒了！您掌握得很好！'
                  : correctCount >= widget.lesson.questions.length * 0.6
                      ? '👍 不错！继续加油！'
                      : '📚 还需要多练习哦！',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  void _resetQuiz() {
    setState(() {
      selectedAnswers.clear();
      showResults = false;
      score = 0;
    });
  }

  /// 计算测试分数
  int _calculateScore() {
    return widget.lesson.questions.asMap().entries.fold<int>(
      0,
      (count, entry) {
        final index = entry.key;
        final question = entry.value;
        return selectedAnswers[index] == question.answer ? count + 1 : count;
      },
    );
  }

  /// 全屏显示词汇学习
  void _showFullScreenVocabulary() async {
    await showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'fullscreen_vocabulary',
      barrierColor: Colors.black26,
      pageBuilder: (context, anim1, anim2) {
        return SafeArea(
          child: Material(
            child: GestureDetector(
              onHorizontalDragEnd: (details) {
                // 检测滑动方向
                if (details.primaryVelocity != null) {
                  if (details.primaryVelocity! > 0) {
                    // 右滑：切换到上一个tab的全屏
                    if (_tabController.index > 0) {
                      Navigator.of(context).pop();
                      final newIndex = _tabController.index - 1;
                      _tabController.animateTo(newIndex);
                      // 延迟一下再打开新的全屏，确保动画完成
                      Future.delayed(const Duration(milliseconds: 100), () {
                        _showFullScreenForTab(newIndex);
                      });
                    }
                  } else if (details.primaryVelocity! < 0) {
                    // 左滑：切换到下一个tab的全屏
                    if (_tabController.index < _tabController.length - 1) {
                      Navigator.of(context).pop();
                      final newIndex = _tabController.index + 1;
                      _tabController.animateTo(newIndex);
                      // 延迟一下再打开新的全屏，确保动画完成
                      Future.delayed(const Duration(milliseconds: 100), () {
                        _showFullScreenForTab(newIndex);
                      });
                    }
                  }
                }
              },
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: AppColors.gradientSecondary,
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                      itemCount: widget.lesson.vocabulary.length,
                      itemBuilder: (context, index) {
                        final vocab = widget.lesson.vocabulary[index];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: AppColors.gradientSuccess,
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.success, width: 2),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.success.withValues(alpha: 0.2),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    // 序号标签
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.9),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '#${index + 1}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.success,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () => _ttsService.speakWord(vocab.word),
                                        child: Text(
                                          vocab.word,
                                          style: const TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.black87,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.9),
                                        shape: BoxShape.circle,
                                      ),
                                      child: IconButton(
                                        icon: const Icon(
                                          Icons.volume_up,
                                          color: AppColors.success,
                                        ),
                                        onPressed: () => _ttsService.speak('${vocab.word}. ${vocab.meaning}'),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: GestureDetector(
                                    onTap: () => _ttsService.speak(vocab.meaning.split(';')[0]),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Icon(
                                          Icons.translate,
                                          color: AppColors.success,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            vocab.meaning,
                                            style: const TextStyle(
                                              fontSize: 18,
                                              color: Colors.black87,
                                              height: 1.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Positioned(
                    right: 16,
                    top: 16,
                    child: FloatingActionButton(
                      mini: true,
                      backgroundColor: Colors.black87,
                      foregroundColor: Colors.white,
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: const Icon(Icons.fullscreen_exit),
                    ),
                  ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionDuration: const Duration(milliseconds: 200),
      transitionBuilder: (context, anim, _, child) {
        return FadeTransition(opacity: anim, child: child);
      },
    );
  }

  /// 全屏显示重点句子
  void _showFullScreenSentences() async {
    await showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'fullscreen_sentences',
      barrierColor: Colors.black26,
      pageBuilder: (context, anim1, anim2) {
        return SafeArea(
          child: Material(
            child: GestureDetector(
              onHorizontalDragEnd: (details) {
                // 检测滑动方向
                if (details.primaryVelocity != null) {
                  if (details.primaryVelocity! > 0) {
                    // 右滑：切换到上一个tab的全屏
                    if (_tabController.index > 0) {
                      Navigator.of(context).pop();
                      final newIndex = _tabController.index - 1;
                      _tabController.animateTo(newIndex);
                      // 延迟一下再打开新的全屏，确保动画完成
                      Future.delayed(const Duration(milliseconds: 100), () {
                        _showFullScreenForTab(newIndex);
                      });
                    }
                  } else if (details.primaryVelocity! < 0) {
                    // 左滑：切换到下一个tab的全屏
                    if (_tabController.index < _tabController.length - 1) {
                      Navigator.of(context).pop();
                      final newIndex = _tabController.index + 1;
                      _tabController.animateTo(newIndex);
                      // 延迟一下再打开新的全屏，确保动画完成
                      Future.delayed(const Duration(milliseconds: 100), () {
                        _showFullScreenForTab(newIndex);
                      });
                    }
                  }
                }
              },
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: AppColors.gradientSecondary,
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                      itemCount: widget.lesson.sentences.length,
                      itemBuilder: (context, index) {
                        final sentence = widget.lesson.sentences[index];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: AppColors.gradientLesson,
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.purple[200]!, width: 2),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.purple.withValues(alpha: 0.2),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // 序号标签
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.9),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '#${index + 1}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.purple,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () => _ttsService.speak(sentence.text),
                                        child: Container(
                                          padding: const EdgeInsets.all(16),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(alpha: 0.9),
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons.format_quote,
                                                color: Colors.purple,
                                                size: 20,
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Text(
                                                  sentence.text,
                                                  style: const TextStyle(
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.w500,
                                                    color: Colors.black87,
                                                    fontStyle: FontStyle.italic,
                                                    height: 1.5,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.9),
                                        shape: BoxShape.circle,
                                      ),
                                      child: IconButton(
                                        icon: const Icon(
                                          Icons.volume_up,
                                          color: Colors.purple,
                                        ),
                                        onPressed: () => _ttsService.speak('${sentence.text}. ${sentence.note}'),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                GestureDetector(
                                  onTap: () => _ttsService.speak(sentence.note),
                                  child: Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.9),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(6),
                                          decoration: BoxDecoration(
                                            color: Colors.purple[50],
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: const Icon(
                                            Icons.lightbulb_outline,
                                            color: Colors.purple,
                                            size: 18,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                '解析',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.purple,
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                sentence.note,
                                                style: const TextStyle(
                                                  fontSize: 16,
                                                  color: Colors.black87,
                                                  height: 1.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Positioned(
                    right: 16,
                    top: 16,
                    child: FloatingActionButton(
                      mini: true,
                      backgroundColor: Colors.black87,
                      foregroundColor: Colors.white,
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: const Icon(Icons.fullscreen_exit),
                    ),
                  ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionDuration: const Duration(milliseconds: 200),
      transitionBuilder: (context, anim, _, child) {
        return FadeTransition(opacity: anim, child: child);
      },
    );
  }

  /// 全屏显示练习题
  void _showFullScreenQuiz() async {
    await showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'fullscreen_quiz',
      barrierColor: Colors.black26,
      pageBuilder: (context, anim1, anim2) {
        return SafeArea(
          child: Material(
            color: Colors.white,
            child: Stack(
              children: [
                Positioned.fill(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.quiz, color: AppColors.primary, size: 20),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                '练习题',
                                style: TextStyle(
                                  color: Colors.black87,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        // 使用 StatefulBuilder 在全屏模式中也能管理状态
                        StatefulBuilder(
                          builder: (context, setDialogState) {
                            return Column(
                              children: [
                                ...widget.lesson.questions.asMap().entries.map((entry) {
                                  int idx = entry.key;
                                  Question q = entry.value;
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 16),
                                    child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${idx + 1}. ${q.question}',
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          ...[q.options.a, q.options.b, q.options.c, q.options.d].asMap().entries.map((optEntry) {
                                            int optIdx = optEntry.key;
                                            String option = optEntry.value;
                                            bool isSelected = selectedAnswers[idx] == option;
                                            bool isCorrect = showResults && option == q.answer;
                                            bool isWrong = showResults && isSelected && option != q.answer;
                                            
                                            return Container(
                                              margin: const EdgeInsets.only(bottom: 8),
                                              child: InkWell(
                                                onTap: showResults ? null : () {
                                                  setDialogState(() {
                                                    setState(() {
                                                      selectedAnswers[idx] = option;
                                                    });
                                                  });
                                                },
                                                child: Container(
                                                  padding: const EdgeInsets.all(12),
                                                  decoration: BoxDecoration(
                                                    color: isCorrect
                                                        ? AppColors.successBackground
                                                        : isWrong
                                                            ? AppColors.errorBackground
                                                            : isSelected
                                                                ? AppColors.infoBackground
                                                                : Colors.grey[100],
                                                    borderRadius: BorderRadius.circular(8),
                                                    border: Border.all(
                                                      color: isCorrect
                                                          ? AppColors.success
                                                          : isWrong
                                                              ? AppColors.error
                                                              : isSelected
                                                                  ? AppColors.info
                                                                  : Colors.grey[300]!,
                                                      width: isSelected || isCorrect || isWrong ? 2 : 1,
                                                    ),
                                                  ),
                                                  child: Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          '${String.fromCharCode(65 + optIdx)}. $option',
                                                          style: TextStyle(
                                                            fontSize: 14,
                                                            color: isCorrect || isWrong
                                                                ? Colors.black87
                                                                : Colors.black87,
                                                            fontWeight: isSelected || isCorrect ? FontWeight.w600 : FontWeight.normal,
                                                          ),
                                                        ),
                                                      ),
                                                      if (isCorrect) const Icon(Icons.check_circle, color: AppColors.success, size: 20),
                                                      if (isWrong) const Icon(Icons.cancel, color: AppColors.error, size: 20),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            );
                                          }).toList(),
                                        ],
                                      ),
                                    ),
                                  );
                                }).toList(),
                                const SizedBox(height: 16),
                                if (!showResults)
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton(
                                      onPressed: selectedAnswers.length == widget.lesson.questions.length
                                          ? () {
                                              setDialogState(() {
                                                setState(() {
                                                  showResults = true;
                                                  score = _calculateScore();
                                                });
                                              });
                                            }
                                          : null,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.primary,
                                        padding: const EdgeInsets.symmetric(vertical: 16),
                                      ),
                                      child: const Text('提交答案', style: TextStyle(fontSize: 16)),
                                    ),
                                  )
                                else
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton(
                                      onPressed: () {
                                        setDialogState(() {
                                          _resetQuiz();
                                        });
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.warning,
                                        padding: const EdgeInsets.symmetric(vertical: 16),
                                      ),
                                      child: const Text('重新测试', style: TextStyle(fontSize: 16)),
                                    ),
                                  ),
                                const SizedBox(height: 64),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: 16,
                  top: 16,
                  child: FloatingActionButton(
                    mini: true,
                    backgroundColor: Colors.black87,
                    foregroundColor: Colors.white,
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: const Icon(Icons.fullscreen_exit),
                  ),
                ),
              ],
            ),
          ),
        );
      },
      transitionDuration: const Duration(milliseconds: 200),
      transitionBuilder: (context, anim, _, child) {
        return FadeTransition(opacity: anim, child: child);
      },
    );
  }
}

/// 统一的全屏视图，支持在内部切换tab
class _UnifiedFullScreenView extends StatefulWidget {
  final Lesson lesson;
  final int initialTabIndex;
  final TTSService ttsService;
  final Function(int) onTabChange;

  const _UnifiedFullScreenView({
    required this.lesson,
    required this.initialTabIndex,
    required this.ttsService,
    required this.onTabChange,
  });

  @override
  State<_UnifiedFullScreenView> createState() => _UnifiedFullScreenViewState();
}

class _UnifiedFullScreenViewState extends State<_UnifiedFullScreenView> {
  late int _currentTabIndex;
  final PageController _pageController = PageController();

  @override
  void initState() {
    super.initState();
    _currentTabIndex = widget.initialTabIndex;
    _pageController.addListener(_onPageChanged);
    // 延迟设置初始页面，确保widget已经构建完成
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pageController.hasClients && mounted) {
        _pageController.jumpToPage(_currentTabIndex);
      }
    });
  }

  @override
  void dispose() {
    _pageController.removeListener(_onPageChanged);
    _pageController.dispose();
    super.dispose();
  }

  void _onPageChanged() {
    if (_pageController.page != null) {
      final newIndex = _pageController.page!.round();
      if (newIndex != _currentTabIndex && mounted) {
        setState(() {
          _currentTabIndex = newIndex;
        });
        widget.onTabChange(newIndex);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: SafeArea(
        child: Stack(
          children: [
            // 使用 PageView 实现平滑切换
            PageView(
              controller: _pageController,
              onPageChanged: (index) {
                if (mounted) {
                  setState(() {
                    _currentTabIndex = index;
                  });
                  widget.onTabChange(index);
                }
              },
              children: [
                _buildReadingPage(),
                _buildVocabularyPage(),
                _buildSentencesPage(),
                _buildQuizPage(),
              ],
            ),
            // 关闭按钮
            Positioned(
              right: 16,
              top: 16,
              child: FloatingActionButton(
                mini: true,
                backgroundColor: Colors.black87,
                foregroundColor: Colors.white,
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Icon(Icons.fullscreen_exit),
              ),
            ),
            // Tab指示器
            Positioned(
              left: 0,
              right: 0,
              top: 16,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildTabIndicator('阅读', 0),
                      const SizedBox(width: 8),
                      _buildTabIndicator('词汇', 1),
                      const SizedBox(width: 8),
                      _buildTabIndicator('句子', 2),
                      const SizedBox(width: 8),
                      _buildTabIndicator('练习', 3),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabIndicator(String label, int index) {
    final isActive = _currentTabIndex == index;
    return GestureDetector(
      onTap: () {
        _pageController.animateToPage(
          index,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isActive ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.black : Colors.white,
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildReadingPage() {
    final readingPreferences = Provider.of<ReadingPreferencesProvider>(context).preferences;
    
    return Container(
      color: Colors.white,
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(left: 20, right: 20, top: 80, bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            // 标题行
            Row(
              children: [
                const Icon(Icons.menu_book, color: Colors.black87, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '全文阅读',
                    style: TextStyle(
                      color: Colors.black87,
                      fontSize: readingPreferences.fontSize.toDouble() + 2,
                      fontWeight: FontWeight.w600,
                      fontFamily: readingPreferences.fontFamilyStyle,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // 正文
            DefaultTextStyle(
              style: TextStyle(
                color: Colors.black87,
                height: 1.7,
                fontSize: readingPreferences.fontSize.toDouble(),
                fontFamily: readingPreferences.fontFamilyStyle,
              ),
              child: _buildSimpleClickableContent(widget.lesson.content, readingPreferences),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建简化的可点击内容（用于全屏阅读）
  Widget _buildSimpleClickableContent(String content, ReadingPreferences preferences) {
    final paragraphs = content.split('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: paragraphs.map((paragraph) {
        if (paragraph.trim().isEmpty) return const SizedBox(height: 8);

        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: _buildSimpleClickableParagraph(paragraph, preferences),
        );
      }).toList(),
    );
  }

  /// 构建简化的可点击段落（用于全屏阅读）- 支持单词点击朗读
  Widget _buildSimpleClickableParagraph(String paragraph, ReadingPreferences preferences) {
    final tokenReg = RegExp(r'(\s+|[.,!?;:"()[\]{}]|[^\s.,!?;:\"()\[\]{}]+)');
    final parts = tokenReg
        .allMatches(paragraph)
        .map((m) => m.group(0)!)
        .where((t) => t.isNotEmpty)
        .toList();
    final List<Widget> widgets = [];

    for (int i = 0; i < parts.length; i++) {
      final part = parts[i];

      if (part.isEmpty) continue;

      if (RegExp(r'^\s+$').hasMatch(part)) {
        // 空格部分
        widgets.add(Text(
          part,
          style: TextStyle(
            fontSize: preferences.fontSize.toDouble(),
            color: Colors.black87,
            height: 1.7,
            fontFamily: preferences.fontFamilyStyle,
          ),
        ));
      } else if (RegExp(r'^[.,!?;:"()[\]{}]+$').hasMatch(part)) {
        // 标点符号部分
        widgets.add(Text(
          part,
          style: TextStyle(
            fontSize: preferences.fontSize.toDouble(),
            color: Colors.black87,
            height: 1.7,
            fontFamily: preferences.fontFamilyStyle,
          ),
        ));
      } else {
        // 单词部分 - 点击朗读
        widgets.add(GestureDetector(
          onTap: () => widget.ttsService.speakWord(part), // 🔊 TTS: 点击朗读单词
          child: Text(
            part,
            style: TextStyle(
              fontSize: preferences.fontSize.toDouble(),
              color: Colors.black87,
              height: 1.7,
              fontFamily: preferences.fontFamilyStyle,
            ),
          ),
        ));
      }
    }

    return Wrap(
      children: widgets,
    );
  }

  Widget _buildVocabularyPage() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: AppColors.gradientSecondary,
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: ListView.builder(
        padding: const EdgeInsets.only(left: 20, right: 20, top: 80, bottom: 24),
        itemCount: widget.lesson.vocabulary.length,
        itemBuilder: (context, index) {
          final vocab = widget.lesson.vocabulary[index];
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.success.withValues(alpha: 0.3), width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.success.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${index + 1}',
                          style: const TextStyle(
                            color: AppColors.success,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            widget.ttsService.speakWord(vocab.word);
                          },
                          child: Text(
                            vocab.word,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          widget.ttsService.speak('${vocab.word}. ${vocab.meaning}');
                        },
                        icon: const Icon(Icons.volume_up, color: AppColors.success),
                        tooltip: '朗读',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () {
                      widget.ttsService.speak(vocab.meaning.split(';')[0]);
                    },
                    child: Padding(
                      padding: const EdgeInsets.only(left: 34),
                      child: Text(
                        vocab.meaning,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.black87,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSentencesPage() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: AppColors.gradientWarning,
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: ListView.builder(
        padding: const EdgeInsets.only(left: 20, right: 20, top: 80, bottom: 24),
        itemCount: widget.lesson.sentences.length,
        itemBuilder: (context, index) {
          final sentence = widget.lesson.sentences[index];
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.warning.withValues(alpha: 0.3), width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 2),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.warning.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${index + 1}',
                          style: const TextStyle(
                            color: AppColors.warning,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            widget.ttsService.speak(sentence.text);
                          },
                          child: Text(
                            sentence.text,
                            style: const TextStyle(
                              fontSize: 16,
                              color: Colors.black87,
                              height: 1.6,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          widget.ttsService.speak('${sentence.text}. ${sentence.note}');
                        },
                        icon: const Icon(Icons.volume_up, color: AppColors.warning),
                        tooltip: '朗读',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () {
                      widget.ttsService.speak(sentence.note);
                    },
                    child: Padding(
                      padding: const EdgeInsets.only(left: 34),
                      child: Text(
                        sentence.note,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black54,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuizPage() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: AppColors.gradientSecondary,
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.only(top: 80),
          child: Text(
            '练习题暂不支持全屏模式',
            style: const TextStyle(
              fontSize: 18,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// 缓存的分析结果对话框
// ============================================================================

/// 显示缓存的 AI 分析结果
class _CachedAnalysisDialog extends StatelessWidget {
  final String lessonInfo;
  final String analysis;
  final VoidCallback onReanalyze;
  
  const _CachedAnalysisDialog({
    required this.lessonInfo,
    required this.analysis,
    required this.onReanalyze,
  });
  
  @override
  Widget build(BuildContext context) {
    final historyService = AIAnalysisHistoryService();
    
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        children: [
          // 标题栏
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: AppColors.gradientPrimary,
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(4),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.auto_awesome, color: Colors.white),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'AI 课程分析（缓存）',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        lessonInfo,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                // 重新分析按钮
                IconButton(
                  onPressed: onReanalyze,
                  icon: const Icon(Icons.refresh, color: Colors.white),
                  tooltip: '重新分析',
                ),
                // 保存按钮
                IconButton(
                  onPressed: () async {
                    await historyService.saveAnalysis(
                      lessonInfo: lessonInfo,
                      analysis: analysis,
                    );
                    if (context.mounted) {
                      AppSnackBar.showSuccess(context, '分析记录已保存');
                    }
                  },
                  icon: const Icon(Icons.save, color: Colors.white),
                  tooltip: '保存',
                ),
                // 历史记录按钮
                IconButton(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (context) => const AIAnalysisHistoryDialog(),
                    );
                  },
                  icon: const Icon(Icons.history, color: Colors.white),
                  tooltip: '历史记录',
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ],
            ),
          ),
          
          // 分析内容
          Expanded(
            child: Markdown(
              data: analysis,
              selectable: true,
              padding: const EdgeInsets.all(16),
              styleSheet: MarkdownStyleSheet(
                h1: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                  height: 1.5,
                ),
                h2: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                  height: 1.5,
                ),
                h3: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                  height: 1.5,
                ),
                p: const TextStyle(
                  fontSize: 18,
                  height: 1.8,
                  color: Colors.black87,
                ),
                listBullet: TextStyle(
                  fontSize: 18,
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
                listIndent: 24,
                blockSpacing: 12,
                strong: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
                em: const TextStyle(
                  fontSize: 18,
                  fontStyle: FontStyle.italic,
                  color: Colors.black87,
                ),
                code: TextStyle(
                  fontSize: 16,
                  backgroundColor: Colors.grey[100],
                  color: AppColors.primary,
                  fontFamily: 'monospace',
                ),
                codeblockDecoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                blockquote: TextStyle(
                  fontSize: 15,
                  color: Colors.grey[700],
                  fontStyle: FontStyle.italic,
                ),
                blockquoteDecoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(4),
                  border: Border(
                    left: BorderSide(color: AppColors.primary, width: 4),
                  ),
                ),
                tableBorder: TableBorder.all(
                  color: Colors.grey[300]!,
                  width: 1,
                ),
                tableHead: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                  fontSize: 16,
                ),
                tableBody: const TextStyle(
                  fontSize: 16,
                  color: Colors.black87,
                ),
              ),
            ),
          ),
          
          // 底部提示
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue[50],
              border: Border(
                top: BorderSide(color: Colors.grey[300]!),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 16, color: Colors.blue[700]),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '这是缓存的分析结果，点击刷新按钮可重新分析',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.blue[700],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 正在分析对话框
// ============================================================================

/// 显示正在进行的 AI 分析
class _AnalyzingDialog extends StatefulWidget {
  final String lessonInfo;
  final Stream<AnalysisCacheStatus> statusStream;
  final VoidCallback onCancel;
  
  const _AnalyzingDialog({
    required this.lessonInfo,
    required this.statusStream,
    required this.onCancel,
  });
  
  @override
  State<_AnalyzingDialog> createState() => _AnalyzingDialogState();
}

class _AnalyzingDialogState extends State<_AnalyzingDialog> {
  String _analysis = '';
  bool _isComplete = false;
  bool _hasError = false;
  String? _errorMessage;
  
  @override
  void initState() {
    super.initState();
    _listenToStatus();
  }
  
  void _listenToStatus() {
    widget.statusStream.listen((status) {
      if (!mounted) return;
      
      setState(() {
        _analysis = status.analysis ?? '';
        _isComplete = status.state == AnalysisState.completed;
        _hasError = status.state == AnalysisState.failed;
        _errorMessage = status.error;
      });
      
      // 如果完成或失败，自动关闭并显示结果
      if (_isComplete && _analysis.isNotEmpty) {
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) {
            Navigator.pop(context);
            // 显示完整结果对话框
            _showCompleteAnalysis();
          }
        });
      }
    });
  }
  
  void _showCompleteAnalysis() {
    showDialog(
      context: context,
      builder: (context) => _CachedAnalysisDialog(
        lessonInfo: widget.lessonInfo,
        analysis: _analysis,
        onReanalyze: () {
          Navigator.pop(context);
          // 这里可以触发重新分析
        },
      ),
    );
  }
  
  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        children: [
          // 标题栏
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: AppColors.gradientPrimary,
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(4),
              ),
            ),
            child: Row(
              children: [
                if (_hasError)
                  const Icon(Icons.error, color: Colors.white)
                else if (_isComplete)
                  const Icon(Icons.check_circle, color: Colors.white)
                else
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _hasError
                            ? 'AI 分析失败'
                            : _isComplete
                                ? 'AI 分析完成'
                                : 'AI 正在分析中...',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        widget.lessonInfo,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!_isComplete && !_hasError)
                  IconButton(
                    onPressed: widget.onCancel,
                    icon: const Icon(Icons.close, color: Colors.white),
                    tooltip: '取消',
                  ),
              ],
            ),
          ),
          
          // 分析内容
          Expanded(
            child: _hasError
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline,
                            size: 64,
                            color: Colors.red,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _errorMessage ?? 'AI 分析失败',
                            style: const TextStyle(
                              fontSize: 16,
                              color: Colors.red,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 24),
                          ElevatedButton(
                            onPressed: () {
                              Navigator.pop(context);
                            },
                            child: const Text('关闭'),
                          ),
                        ],
                      ),
                    ),
                  )
                : _analysis.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(),
                              SizedBox(height: 16),
                              Text(
                                '正在连接 AI 服务...',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : Markdown(
                        data: _analysis,
                        selectable: true,
                        padding: const EdgeInsets.all(16),
                        styleSheet: MarkdownStyleSheet(
                          h1: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                            height: 1.5,
                          ),
                          h2: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                            height: 1.5,
                          ),
                          h3: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                            height: 1.5,
                          ),
                          p: const TextStyle(
                            fontSize: 18,
                            height: 1.8,
                            color: Colors.black87,
                          ),
                          listBullet: TextStyle(
                            fontSize: 18,
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                          listIndent: 24,
                          blockSpacing: 12,
                          strong: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                          em: const TextStyle(
                            fontSize: 18,
                            fontStyle: FontStyle.italic,
                            color: Colors.black87,
                          ),
                          code: TextStyle(
                            fontSize: 16,
                            backgroundColor: Colors.grey[100],
                            color: AppColors.primary,
                            fontFamily: 'monospace',
                          ),
                          codeblockDecoration: BoxDecoration(
                            color: Colors.grey[50],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey[300]!),
                          ),
                          blockquote: TextStyle(
                            fontSize: 15,
                            color: Colors.grey[700],
                            fontStyle: FontStyle.italic,
                          ),
                          blockquoteDecoration: BoxDecoration(
                            color: Colors.blue[50],
                            borderRadius: BorderRadius.circular(4),
                            border: Border(
                              left: BorderSide(color: AppColors.primary, width: 4),
                            ),
                          ),
                          tableBorder: TableBorder.all(
                            color: Colors.grey[300]!,
                            width: 1,
                          ),
                          tableHead: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                            fontSize: 16,
                          ),
                          tableBody: const TextStyle(
                            fontSize: 16,
                            color: Colors.black87,
                          ),
                        ),
                      ),
          ),
          
          // 底部状态栏
          if (!_hasError)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _isComplete ? Colors.green[50] : Colors.blue[50],
                border: Border(
                  top: BorderSide(color: Colors.grey[300]!),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _isComplete ? Icons.check_circle : Icons.autorenew,
                    size: 16,
                    color: _isComplete ? Colors.green : Colors.blue,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _isComplete
                          ? '分析完成！共 ${_analysis.length} 字符'
                          : '正在接收分析结果... (${_analysis.length} 字符)',
                      style: TextStyle(
                        fontSize: 12,
                        color: _isComplete ? Colors.green[700] : Colors.blue[700],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
