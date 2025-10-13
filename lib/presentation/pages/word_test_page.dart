import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math' as math;
import 'dart:async';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../../models/lesson.dart';
import '../../data/default_lessons.dart';
import '../../presentation/modules/lesson_editor/services/data_management/sync_progress_service.dart';
import '../../presentation/modules/lesson_editor/services/data_management/lesson_manager_service.dart';
import '../widgets/common/common_widgets.dart';
import '../themes/app_colors.dart';
import '../../services/ai/gemini_test_generator.dart';
import '../../services/gemini_service.dart';
import '../../services/adaptive_difficulty_manager.dart';
import '../../services/wrong_answer_service.dart';
import '../../services/tts_service.dart';
import '../widgets/test/question_feedback_dialog.dart';

enum TestType {
  wordToChinese, // 英语单词 -> 中文释义
  wordToEnglish, // 英语单词 -> 英语释义
}

enum TestMode {
  random, // 随机测试
  recent, // 最近学习的5节课
  quick, // 快速配对测试
}

class WordTestSettings {
  final TestType testType;
  final TestMode testMode;
  final List<int> selectedLessons; // 选中的课程ID列表（仅在random模式下使用）

  const WordTestSettings({
    this.testType = TestType.wordToChinese,
    this.testMode = TestMode.recent,
    this.selectedLessons = const [], // 空列表表示选择所有课程
  });

  WordTestSettings copyWith({
    TestType? testType,
    TestMode? testMode,
    List<int>? selectedLessons,
  }) {
    return WordTestSettings(
      testType: testType ?? this.testType,
      testMode: testMode ?? this.testMode,
      selectedLessons: selectedLessons ?? this.selectedLessons,
    );
  }
}

class WordTestQuestion {
  final String word;
  final String correctAnswer;
  final List<String> options;
  final int correctIndex;
  final String? exampleSentence; // 单词在文章中的例句
  final int lessonNumber; // 来源课程编号
  final String? lessonTitle; // 来源课程标题

  WordTestQuestion({
    required this.word,
    required this.correctAnswer,
    required this.options,
    required this.correctIndex,
    this.exampleSentence,
    required this.lessonNumber,
    this.lessonTitle,
  });
}

class QuickMatchItem {
  final String word;
  final String meaning;
  final bool isWord; // true表示是单词，false表示是含义
  final int pairId; // 配对ID，相同的ID表示是一对
  bool isMatched;
  bool isSelected;
  bool isShaking;

  QuickMatchItem({
    required this.word,
    required this.meaning,
    required this.isWord,
    required this.pairId,
    this.isMatched = false,
    this.isSelected = false,
    this.isShaking = false,
  });
}

class WordTestPage extends StatefulWidget {
  const WordTestPage({super.key});

  @override
  State<WordTestPage> createState() => _WordTestPageState();
}

class _WordTestPageState extends State<WordTestPage> with TickerProviderStateMixin {
  WordTestSettings _settings = const WordTestSettings();
  List<WordTestQuestion> _questions = [];
  int _currentQuestionIndex = 0;
  int _correctAnswers = 0;
  bool _isAnswered = false;
  int? _selectedAnswer;
  bool _isTestCompleted = false;
  List<bool> _answerResults = [];

  // TTS和句子显示相关
  FlutterTts? _flutterTts;
  final TTSService _ttsService = TTSService();
  bool _showExampleSentence = false;
  bool _isPlayingTts = false;
  Completer<void>? _ttsCompleter;

  // 进度相关
  final SyncProgressService _progressService = SyncProgressService();
  final LessonManagerService _lessonManagerService = LessonManagerService.instance;
  int _currentLessonIndex = 0;
  bool _isLoadingProgress = true;
  
  // 课程数据
  List<Lesson> _lessons = [];
  
  // 快速配对测试相关
  List<QuickMatchItem> _quickMatchItems = [];
  List<QuickMatchItem> _currentGroup = [];
  int _currentGroupIndex = 0;
  int _totalGroups = 0;
  bool _isQuickMatchCompleted = false;
  int _matchedPairs = 0;
  int _quickTotalPairs = 10; // 可选：10/20/50/100，每页10对
  String? _quickMatchAiSummary; // AI分析总结
  bool _isGeneratingQuickMatchSummary = false; // 是否正在生成AI总结
  Map<String, int> _wordAttemptCounts = {}; // 记录每个单词的尝试次数（配对失败次数）
  
  // AI 智能测试相关
  final GeminiTestGenerator _geminiTestGenerator = GeminiTestGenerator();
  final GeminiService _geminiService = GeminiService();
  final AdaptiveDifficultyManager _difficultyManager = AdaptiveDifficultyManager();
  final WrongAnswerService _wrongAnswerService = WrongAnswerService();
  bool _isAiMode = false;
  bool _isCheckingApiKey = true;
  bool _isGeneratingOptions = false;
  
  // 动画控制器
  AnimationController? _comboAnimationController;
  AnimationController? _shakeAnimationController;
  Animation<double>? _shakeAnimation;
  AnimationController? _celebrationAnimationController;
  Animation<double>? _celebrationAnimation;
  bool _showCelebration = false;
  
  // 连击和统计
  int _consecutiveCorrect = 0;
  bool _showCombo = false;
  DateTime? _testStartTime;
  
  // 自定义题量输入控制器
  final TextEditingController _customPairsController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initTts();
    _ttsService.initialize(); // 初始化 TTS 服务
    _initAnimations();
    _checkApiKey();
    _loadLessonsAndProgress();
    _customPairsController.text = _quickTotalPairs.toString();
  }

  @override
  void dispose() {
    _flutterTts?.stop();
    _comboAnimationController?.dispose();
    _shakeAnimationController?.dispose();
    _celebrationAnimationController?.dispose();
    _customPairsController.dispose();
    super.dispose();
  }

  void _initTts() async {
    _flutterTts = FlutterTts();
    await _flutterTts?.setLanguage("en-US");
    await _flutterTts?.setSpeechRate(0.5);
    await _flutterTts?.setVolume(1.0);
    await _flutterTts?.setPitch(1.0);
    await _flutterTts?.awaitSpeakCompletion(true);

    _flutterTts?.setCompletionHandler(() {
      if (_ttsCompleter != null && !_ttsCompleter!.isCompleted) {
        _ttsCompleter!.complete();
      }
      if (mounted) {
        setState(() {
          _isPlayingTts = false;
        });
      }
    });
  }

  void _initAnimations() {
    // 连击动画控制器（用于缩放效果）
    _comboAnimationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    
    // 抖动动画控制器
    _shakeAnimationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    
    _shakeAnimation = Tween<double>(
      begin: -10,
      end: 10,
    ).animate(CurvedAnimation(
      parent: _shakeAnimationController!,
      curve: Curves.elasticIn,
    ));
    
    // 庆祝动画控制器
    _celebrationAnimationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    
    _celebrationAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _celebrationAnimationController!,
      curve: Curves.elasticOut,
    ));
  }

  Future<void> _checkApiKey() async {
    try {
      final hasKey = await _geminiTestGenerator.hasApiKey();
      if (mounted) {
        setState(() {
          _isAiMode = hasKey;
          _isCheckingApiKey = false;
        });
      }
      
      if (hasKey) {
        debugPrint('✅ Gemini API Key 已配置，启用 AI 智能模式');
      } else {
        debugPrint('⚠️ Gemini API Key 未配置，使用传统模式');
      }
    } catch (e) {
      debugPrint('❌ 检查 API Key 失败: $e');
      if (mounted) {
        setState(() {
          _isAiMode = false;
          _isCheckingApiKey = false;
        });
      }
    }
  }

  void _loadLessonsAndProgress() async {
    try {
      // 先加载课程数据
      _lessons = await _lessonManagerService.getLessons();
      print('✅ 单词测试页面加载了 ${_lessons.length} 个课程');
      
      // 根据测试模式设置默认范围
      await _setDefaultRangeBasedOnMode();
      
    } catch (e) {
      print('加载课程或进度失败: $e');
      // 如果加载失败，使用默认课程数据作为后备
      _lessons = List.from(defaultLessons);
      setState(() {
        _isLoadingProgress = false;
      });
    }
  }

  Future<void> _setDefaultRangeBasedOnMode() async {
    final progress = await _progressService.loadProgress();
    
    if (_settings.testMode == TestMode.recent) {
      // 最近模式：设置最近学习的5课
      if (progress != null) {
        // 有进度记录时，使用进度中的当前课程索引
        _currentLessonIndex = progress.currentLessonIndex;
        final currentLesson = _lessons[_currentLessonIndex];
        final currentLessonNumber = currentLesson.lesson;
        
        final selectedLessons = <int>[];
        for (int i = _currentLessonIndex; i >= math.max(0, _currentLessonIndex - 4); i--) {
          if (i < _lessons.length) {
            selectedLessons.add(_lessons[i].lesson);
          }
        }
        
        setState(() {
          _settings = _settings.copyWith(selectedLessons: selectedLessons);
          _isLoadingProgress = false;
        });
        
        print('最近模式（有进度）：当前课程第${currentLessonNumber}课，设置测试范围: $selectedLessons (从当前课程往前递减)');
      } else {
        // 没有进度记录时，使用课程列表中最后一个课程作为当前课程
        final currentLessonIndex = _lessons.length - 1;
        final currentLesson = _lessons[currentLessonIndex];
        final currentLessonNumber = currentLesson.lesson;
        
        final selectedLessons = <int>[];
        for (int i = currentLessonIndex; i >= math.max(0, currentLessonIndex - 4); i--) {
          selectedLessons.add(_lessons[i].lesson);
        }
        
        setState(() {
          _settings = _settings.copyWith(selectedLessons: selectedLessons);
          _isLoadingProgress = false;
        });
        
        print('最近模式（无进度）：当前课程第${currentLessonNumber}课，设置测试范围: $selectedLessons (从当前课程往前递减)');
      }
    } else if (_settings.testMode == TestMode.random) {
      // 随机模式：可以选择所有课程或特定课程
      setState(() {
        _settings = _settings.copyWith(selectedLessons: []);
        _isLoadingProgress = false;
      });
      
      print('随机模式：可选择所有课程或特定课程');
    } else if (_settings.testMode == TestMode.quick) {
      // 快速配对模式：不需要设置课程范围
      setState(() {
        _settings = _settings.copyWith(selectedLessons: []);
        _isLoadingProgress = false;
      });
      
      print('快速配对模式：直接进行配对测试');
    } else {
      // 默认情况：如果没有进度记录，使用前5课
      final selectedLessons = <int>[];
      for (int i = 1; i <= math.min(5, _lessons.length); i++) {
        selectedLessons.add(i);
      }
      
      setState(() {
        _settings = _settings.copyWith(selectedLessons: selectedLessons);
        _isLoadingProgress = false;
      });
      
      print('默认模式：设置测试范围: 前5课');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '单词测试',
          style: TextStyle(
            fontFamily: 'TimesNewRoman',
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          if (!_isTestCompleted && _questions.isEmpty)
            IconButton(
              icon: const Icon(Icons.settings),
              onPressed: () => _showSettingsDialog(),
              tooltip: '测试设置',
            ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: AppColors.gradientSecondary,
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_settings.testMode == TestMode.quick) {
      if (_isQuickMatchCompleted) {
        return _buildQuickMatchSummary();
      } else if (_currentGroup.isEmpty) {
        return _buildStartScreen();
      } else {
        return _buildQuickMatchScreen();
      }
    } else {
    if (_isTestCompleted) {
      return _buildTestSummary();
    } else if (_questions.isEmpty) {
      return _buildStartScreen();
    } else {
      return _buildTestScreen();
      }
    }
  }

  Widget _buildStartScreen() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        children: [
          const SizedBox(height: 40),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  spreadRadius: 1,
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.spellcheck,
                      size: 48,
                      color: Colors.blue[600],
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      '单词测试',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                        fontFamily: 'TimesNewRoman',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  '测试您的词汇掌握程度',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.black54,
                    fontFamily: 'TimesNewRoman',
                  ),
                ),
                const SizedBox(height: 24),
                _buildTestModeSelector(),
                const SizedBox(height: 16),
                _buildCurrentSettings(),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _showSettingsDialog(),
                        icon: const Icon(Icons.settings),
                        label: const Text('测试设置'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          side: BorderSide(color: Colors.blue[400]!),
                          foregroundColor: Colors.blue[600],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _startTest(),
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('开始测试'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue[600],
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTestModeSelector() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '选择测试模式',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.blue,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildModeCard(
                  '随机测试',
                  '从课程库随机选择单词',
                  Icons.shuffle,
                  Colors.orange,
                  TestMode.random,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildModeCard(
                  '最近学习',
                  '测试最近5课单词',
                  Icons.history,
                  Colors.green,
                  TestMode.recent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildModeCard(
                  '快速配对',
                  '点击配对单词含义',
                  Icons.flash_on,
                  Colors.purple,
                  TestMode.quick,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModeCard(String title, String subtitle, IconData icon, MaterialColor color, TestMode mode) {
    final isSelected = _settings.testMode == mode;
    return InkWell(
      onTap: () async {
        setState(() {
          _settings = _settings.copyWith(testMode: mode);
        });
        await _setDefaultRangeBasedOnMode();
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? color.shade50 : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 24,
              color: isSelected ? color.shade700 : Colors.grey.shade600,
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isSelected ? color.shade700 : Colors.grey.shade700,
              ),
              textAlign: TextAlign.center,
            ),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 10,
                color: isSelected ? color.shade600 : Colors.grey.shade600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentSettings() {
    if (_isLoadingProgress) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.blue[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.blue[200]!),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text(
              '正在加载学习进度...',
              style: TextStyle(
                fontSize: 14,
                color: Colors.black87,
              ),
            ),
          ],
        ),
      );
    }

    String modeDescription;
    String rangeDescription;
    
    switch (_settings.testMode) {
      case TestMode.random:
        modeDescription = "随机测试";
        if (_settings.selectedLessons.isEmpty) {
          rangeDescription = "所有课程";
        } else {
          final sortedLessons = List<int>.from(_settings.selectedLessons)..sort();
          if (sortedLessons.length <= 3) {
            rangeDescription = "第${sortedLessons.join('、')}课";
          } else {
            rangeDescription = "第${sortedLessons.first}课 到 第${sortedLessons.last}课 (${sortedLessons.length}课)";
          }
        }
        break;
      case TestMode.recent:
        modeDescription = "最近学习";
        if (_settings.selectedLessons.isEmpty) {
          rangeDescription = "无进度记录";
        } else {
          final sortedLessons = List<int>.from(_settings.selectedLessons)..sort((a, b) => b.compareTo(a));
          if (sortedLessons.length <= 3) {
            rangeDescription = "第${sortedLessons.join('、')}课";
          } else {
            rangeDescription = "第${sortedLessons.first}课 到 第${sortedLessons.last}课 (${sortedLessons.length}课)";
          }
        }
        break;
      case TestMode.quick:
        modeDescription = "快速配对";
        rangeDescription = "共 ${_quickTotalPairs} 题（每页10对）";
        break;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '当前设置',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.blue,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.games, size: 16, color: Colors.blue),
              const SizedBox(width: 8),
              Text(
                '测试模式: $modeDescription',
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
          if (_settings.testMode == TestMode.quick) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [10, 20, 50, 100].map((n) {
                final isSelected = _quickTotalPairs == n;
                return ChoiceChip(
                  label: Text('$n 题'),
                  selected: isSelected,
                  onSelected: (_) {
                    setState(() {
                      _quickTotalPairs = n;
                      _customPairsController.text = n.toString();
                    });
                  },
                  selectedColor: Colors.purple[100],
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.purple[800] : Colors.black87,
                    fontWeight: FontWeight.w600,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text(
                  '自定义题量：',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 100,
                  child: TextField(
                    controller: _customPairsController,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    decoration: InputDecoration(
                      hintText: '输入数字',
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Colors.purple[300]!),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Colors.grey[300]!),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Colors.purple[500]!, width: 2),
                      ),
                    ),
                    onChanged: (value) {
                      final number = int.tryParse(value);
                      if (number != null && number > 0 && number <= 200) {
                        setState(() {
                          _quickTotalPairs = number;
                        });
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '题（1-200）',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.info_outline, size: 14, color: Colors.grey),
                const SizedBox(width: 6),
                Text(
                  '每页配对 10 个（20 项）',
                  style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                ),
              ],
            ),
          ],
          if (_settings.testMode != TestMode.quick) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(Icons.translate, size: 16, color: Colors.blue),
              const SizedBox(width: 8),
              Text(
                '测试类型: ${_settings.testType == TestType.wordToChinese ? "英语→中文" : "英语→英语释义"}',
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
          ],
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(Icons.book, size: 16, color: Colors.blue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '测试范围: $rangeDescription',
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.black87,
                  ),
                ),
              ),
            ],
          ),
          if (_settings.testMode == TestMode.recent && _settings.selectedLessons.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.school, size: 16, color: Colors.green),
                const SizedBox(width: 8),
                Text(
                  '当前课程: 第${_settings.selectedLessons.first}课',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.green,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTestScreen() {
    final question = _questions[_currentQuestionIndex];
    final progress = (_currentQuestionIndex + 1) / _questions.length;

    return Stack(
      children: [
        // 主内容区域
        Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              // 进度条（精简版）
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '第 ${_currentQuestionIndex + 1} 题',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          '${_currentQuestionIndex + 1}/${_questions.length}',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: progress,
                      backgroundColor: Colors.grey[200],
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.blue[600]!),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              
              // 难度指示器（仅 AI 模式显示，精简版）
              if (_isAiMode) _buildDifficultyIndicator(),
              if (_isAiMode) const SizedBox(height: 12),

              // 题目卡片（使用 Expanded 自适应剩余空间）
              Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.1),
                    spreadRadius: 1,
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // 题目（单行紧凑版，包含例句）
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.blue[600]!, Colors.blue[400]!],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        // 单词显示（单行）
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            // 单词（绝对居中）
                            Center(
                              child: Text(
                                question.word,
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  fontFamily: 'TimesNewRoman',
                                ),
                              ),
                            ),
                            // 中文释义标签（左侧）
                            Positioned(
                              left: 0,
                              child: Text(
                                _settings.testType == TestType.wordToChinese
                                    ? '📖 中文释义'
                                    : '📖 英语释义',
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                        // 例句显示在单词下面（答题后，单行）
                        if (_showExampleSentence &&
                            _settings.testType == TestType.wordToChinese &&
                            question.exampleSentence != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: _buildInlineExampleSentence(question),
                          ),
                      ],
                    ),
                  ),

                  // 选项
                  const SizedBox(height: 16),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildOptionCard(question, 0),
                        const SizedBox(height: 10),
                        _buildOptionCard(question, 1),
                        const SizedBox(height: 10),
                        _buildOptionCard(question, 2),
                        const SizedBox(height: 10),
                        _buildOptionCard(question, 3),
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
        
        // 连击动画（悬浮在页面中央）
        if (_showCombo)
          Center(
            child: ScaleTransition(
              scale: CurvedAnimation(
                parent: _comboAnimationController!,
                curve: Curves.elasticOut,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFD700), Color(0xFFFF8C00)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(40),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.orange.withOpacity(0.6),
                      spreadRadius: 5,
                      blurRadius: 20,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.whatshot,
                      color: Colors.white,
                      size: 40,
                    ),
                    const SizedBox(width: 12),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'COMBO',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: Colors.white70,
                            letterSpacing: 2,
                          ),
                        ),
                        Text(
                          'x$_consecutiveCorrect',
                          style: const TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            height: 1,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildOptionCard(WordTestQuestion question, int index) {
    final isSelected = _selectedAnswer == index;
    final isCorrect = index == question.correctIndex;
    final isWrong = _isAnswered && isSelected && !isCorrect;

    Color cardColor = Colors.white;
    Color borderColor = Colors.grey[300]!;
    Color textColor = Colors.black87;

    if (_isAnswered) {
      if (isCorrect) {
        cardColor = Colors.green[50]!;
        borderColor = Colors.green[400]!;
        textColor = Colors.green[700]!;
      } else if (isWrong) {
        cardColor = Colors.red[50]!;
        borderColor = Colors.red[400]!;
        textColor = Colors.red[700]!;
      }
    } else if (isSelected) {
      cardColor = Colors.blue[50]!;
      borderColor = Colors.blue[400]!;
      textColor = Colors.blue[700]!;
    }

    return InkWell(
      onTap: _isAnswered ? null : () => _selectAnswer(index),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor, width: 2),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: borderColor,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  String.fromCharCode(65 + index), // A, B, C, D
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Row(
                children: [
            Expanded(
              child: Text(
                question.options[index],
                style: TextStyle(
                  fontSize: 16,
                  color: textColor,
                  fontWeight: FontWeight.w500,
                ),
                    ),
                  ),
                  if (_isAnswered && isCorrect && question.lessonTitle != null) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.book_outlined, size: 10, color: Colors.grey[600]),
                          const SizedBox(width: 2),
                          Text(
                            question.lessonTitle!,
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey[600],
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (_isAnswered && isCorrect)
              Icon(
                Icons.check_circle,
                color: Colors.green[600],
                size: 24,
              ),
            if (_isAnswered && isWrong)
              Icon(
                Icons.cancel,
                color: Colors.red[600],
                size: 24,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInlineExampleSentence(WordTestQuestion question) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.2),
      ),
      child: Row(
        children: [
          Icon(
            Icons.article,
            color: Colors.white,
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              question.exampleSentence!,
              style: const TextStyle(
                fontSize: 16,
                height: 1.3,
                color: Colors.white,
                fontFamily: 'TimesNewRoman',
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          if (_isPlayingTts)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor:
                    AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
          else
            Icon(
              Icons.volume_up,
              color: Colors.white,
              size: 16,
            ),
        ],
      ),
    );
  }

  Widget _buildTestSummary() {
    final accuracy = (_correctAnswers / _questions.length * 100).round();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        children: [
          const SizedBox(height: 40),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  spreadRadius: 1,
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                Icon(
                  accuracy >= 80 ? Icons.emoji_events : Icons.assessment,
                  size: 64,
                  color: accuracy >= 80 ? Colors.orange[600] : Colors.blue[600],
                ),
                const SizedBox(height: 16),
                const Text(
                  '测试完成！',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 24),

                // 成绩统计
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatCard(
                      '正确率',
                      '$accuracy%',
                      Icons.trending_up,
                      accuracy >= 80 ? Colors.green : Colors.orange,
                    ),
                    _buildStatCard(
                      '正确题数',
                      '$_correctAnswers/${_questions.length}',
                      Icons.check_circle,
                      Colors.blue,
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // 按钮
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _resetTest(),
                        icon: const Icon(Icons.refresh),
                        label: const Text('重新测试'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.home),
                        label: const Text('返回首页'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue[600],
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
      String label, String value, IconData icon, MaterialColor color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color[200]!),
      ),
      child: Column(
        children: [
          Icon(icon, size: 32, color: color[600]),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color[700],
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: color[600],
            ),
          ),
        ],
      ),
    );
  }

  void _showSettingsDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('测试设置'),
              content: SizedBox(
                width: double.maxFinite,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '测试类型',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Column(
                        children: [
                          RadioListTile<TestType>(
                            title: const Text('英语单词 → 中文释义'),
                            value: TestType.wordToChinese,
                            groupValue: _settings.testType,
                            onChanged: (value) {
                              setDialogState(() {
                                _settings = _settings.copyWith(testType: value);
                              });
                            },
                          ),
                          RadioListTile<TestType>(
                            title: const Text('英语单词 → 英语释义'),
                            value: TestType.wordToEnglish,
                            groupValue: _settings.testType,
                            onChanged: (value) {
                              setDialogState(() {
                                _settings = _settings.copyWith(testType: value);
                              });
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        '测试范围',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        height: 200,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey[300]!),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          children: [
                            // 全选/取消全选按钮
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.grey[50],
                                border: Border(
                                    bottom:
                                        BorderSide(color: Colors.grey[300]!)),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _settings.selectedLessons.isEmpty
                                          ? '已选择所有课程'
                                          : '已选择 ${_settings.selectedLessons.length} 个课程',
                                      style: const TextStyle(
                                          fontSize: 12, color: Colors.grey),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      setDialogState(() {
                                        if (_settings.selectedLessons.length ==
                                            _lessons.length) {
                                          // 如果全选了，则取消全选
                                          _settings = _settings
                                              .copyWith(selectedLessons: []);
                                        } else {
                                          // 否则全选
                                          _settings = _settings.copyWith(
                                            selectedLessons: _lessons
                                                .map((l) => l.lesson)
                                                .toList(),
                                          );
                                        }
                                      });
                                    },
                                    child: Text(
                                      _settings.selectedLessons.length ==
                                              _lessons.length
                                          ? '取消全选'
                                          : '全选',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // 课程列表
                            Expanded(
                              child: ListView.builder(
                                itemCount: _lessons.length,
                                // 性能优化
                                itemExtent: 48,
                                cacheExtent: 500,
                                addAutomaticKeepAlives: false,
                                physics: const BouncingScrollPhysics(),
                                itemBuilder: (context, index) {
                                  final lesson = _lessons[index];
                                  final isSelected =
                                      _settings.selectedLessons.isEmpty ||
                                          _settings.selectedLessons
                                              .contains(lesson.lesson);

                                  return CheckboxListTile(
                                    dense: true,
                                    title: Text(
                                      'Lesson ${lesson.lesson}: ${lesson.title}',
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                    subtitle: Text(
                                      '${lesson.vocabulary.length} 个单词',
                                      style: const TextStyle(
                                          fontSize: 11, color: Colors.grey),
                                    ),
                                    value: isSelected,
                                    onChanged: (bool? value) {
                                      setDialogState(() {
                                        List<int> newSelected = List.from(
                                            _settings.selectedLessons);

                                        if (value == true) {
                                          if (!newSelected
                                              .contains(lesson.lesson)) {
                                            newSelected.add(lesson.lesson);
                                          }
                                        } else {
                                          newSelected.remove(lesson.lesson);
                                        }

                                        _settings = _settings.copyWith(
                                            selectedLessons: newSelected);
                                      });
                                    },
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('取消'),
                ),
                ElevatedButton(
                  onPressed: () {
                    setState(() {});
                    Navigator.of(context).pop();
                  },
                  child: const Text('确定'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _startTest() {
    if (_settings.testMode == TestMode.quick) {
      _startQuickMatchTest();
    } else {
      _startNormalTest();
    }
  }

  void _startNormalTest() {
    final allVocabulary = <Vocabulary>[];

    // 根据测试模式和选择的课程收集词汇
    if (_settings.testMode == TestMode.random && _settings.selectedLessons.isEmpty) {
      // 随机模式且没有选择特定课程时，使用所有课程
      for (final lesson in _lessons) {
        allVocabulary.addAll(lesson.vocabulary);
      }
    } else if (_settings.selectedLessons.isNotEmpty) {
      // 有选择的课程时，只收集选中课程的词汇
      for (final lesson in _lessons) {
        if (_settings.selectedLessons.contains(lesson.lesson)) {
          allVocabulary.addAll(lesson.vocabulary);
        }
      }
    } else {
      // 最近学习模式但没有进度记录时，使用前5课
      final selectedLessons = <int>[];
      for (int i = 1; i <= math.min(5, _lessons.length); i++) {
        selectedLessons.add(i);
      }
      
      for (final lesson in _lessons) {
        if (selectedLessons.contains(lesson.lesson)) {
          allVocabulary.addAll(lesson.vocabulary);
        }
      }
    }

    print('收集到的词汇数量: ${allVocabulary.length}');
    print('测试类型: ${_settings.testType}');
    print('测试模式: ${_settings.testMode}');
    print('AI 模式: ${_isAiMode ? "开启" : "关闭"}');
    
    if (_settings.testMode == TestMode.random && _settings.selectedLessons.isEmpty) {
      print('选择的课程: 所有课程');
    } else if (_settings.selectedLessons.isNotEmpty) {
      print('选择的课程: ${_settings.selectedLessons}');
    } else {
      print('选择的课程: 前5课（最近学习模式默认）');
    }

    if (allVocabulary.isEmpty) {
      AppSnackBar.showWarning(
        context,
        '选择的课程中没有词汇',
      );
      return;
    }

    // 使用所有词汇生成题目（题目数量等于词汇数量）
    allVocabulary.shuffle();
    final selectedVocabulary = allVocabulary.toList();

    _questions = selectedVocabulary.map((vocab) {
      final question = _generateQuestion(vocab, allVocabulary);
      print('生成题目: ${question.word} -> 正确答案: ${question.correctAnswer}');
      print('选项: ${question.options}');
      return question;
    }).toList();

    setState(() {
      _currentQuestionIndex = 0;
      _correctAnswers = 0;
      _isAnswered = false;
      _selectedAnswer = null;
      _isTestCompleted = false;
      _answerResults.clear();
      _consecutiveCorrect = 0;
      _showCombo = false;
      _testStartTime = DateTime.now();
      
      // 重置难度管理器
      _difficultyManager.reset(initialDifficulty: DifficultyLevel.easy);
    });
  }

  void _startQuickMatchTest() {
    final allVocabulary = <Vocabulary>[];

    // 收集所有词汇
    for (final lesson in _lessons) {
      allVocabulary.addAll(lesson.vocabulary);
    }

    if (allVocabulary.length < 10) {
      AppSnackBar.showWarning(
        context,
        '词汇数量不足，至少需要10个词汇进行配对测试',
      );
      return;
    }

    // 按选择的题量生成词对（_quickTotalPairs），每对1个单词
    final pairsNeeded = _quickTotalPairs;
    allVocabulary.shuffle();
    final selectedVocabulary = allVocabulary.take(pairsNeeded).toList();

    // 生成配对项目
    _quickMatchItems.clear();
    _wordAttemptCounts.clear(); // 清空尝试次数记录
    for (int i = 0; i < selectedVocabulary.length; i++) {
      final vocab = selectedVocabulary[i];
      final meaningParts = vocab.meaning.split(';');
      final meaning = meaningParts.length > 1 ? meaningParts[1].trim() : meaningParts[0].trim();
      
      _quickMatchItems.add(QuickMatchItem(
        word: vocab.word,
        meaning: meaning,
        isWord: true,
        pairId: i,
      ));
      
      _quickMatchItems.add(QuickMatchItem(
        word: vocab.word,
        meaning: meaning,
        isWord: false,
        pairId: i,
      ));
    }

    // 打乱顺序
    _quickMatchItems.shuffle();

    // 单页显示全部题量
    _totalGroups = 1;
    _currentGroupIndex = 0;
    _currentGroup = List.from(_quickMatchItems);
    _matchedPairs = 0;

    setState(() {
      _isQuickMatchCompleted = false;
    });

    print('快速配对测试开始，共${_quickMatchItems.length}个项目，${_totalGroups}组');
  }

  WordTestQuestion _generateQuestion(
      Vocabulary targetVocab, List<Vocabulary> allVocabulary) {
    final random = math.Random();
    
    // 查找单词来源的课程标题
    String? lessonTitle;
    for (final lesson in _lessons) {
      if (lesson.vocabulary.any((vocab) => vocab.word == targetVocab.word)) {
        lessonTitle = lesson.title;
        break;
      }
    }

    String questionWord;
    String correctAnswer;

    if (_settings.testType == TestType.wordToChinese) {
      // 英语单词 -> 中文释义
      questionWord = targetVocab.word;
      // 如果有分号，取分号后面的中文部分；否则取整个meaning
      final meaningParts = targetVocab.meaning.split(';');
      correctAnswer = meaningParts.length > 1
          ? meaningParts[1].trim()
          : meaningParts[0].trim();
    } else {
      // 英语单词 -> 英语释义
      questionWord = targetVocab.word;
      // 如果有分号，取分号前面的英语释义部分；否则取整个meaning
      final meaningParts = targetVocab.meaning.split(';');
      correctAnswer = meaningParts[0].trim();
    }

    // 生成错误选项
    final wrongOptions = <String>[];
    final otherVocabulary =
        allVocabulary.where((v) => v.word != targetVocab.word).toList();

    while (wrongOptions.length < 3 && otherVocabulary.isNotEmpty) {
      final randomVocab =
          otherVocabulary[random.nextInt(otherVocabulary.length)];
      String option;
      if (_settings.testType == TestType.wordToChinese) {
        // 英语单词 -> 中文释义，选项应该是中文
        final meaningParts = randomVocab.meaning.split(';');
        option = meaningParts.length > 1
            ? meaningParts[1].trim()
            : meaningParts[0].trim();
      } else {
        // 英语单词 -> 英语释义，选项应该是英语释义
        final meaningParts = randomVocab.meaning.split(';');
        option = meaningParts[0].trim();
      }

      if (!wrongOptions.contains(option) && option != correctAnswer) {
        wrongOptions.add(option);
      }
      otherVocabulary.remove(randomVocab);
    }

    // 补充选项（如果不够）
    while (wrongOptions.length < 3) {
      wrongOptions.add('选项 ${wrongOptions.length + 1}');
    }

    // 随机排列选项
    final allOptions = [correctAnswer, ...wrongOptions];
    allOptions.shuffle();
    final correctIndex = allOptions.indexOf(correctAnswer);

    return WordTestQuestion(
      word: questionWord,
      correctAnswer: correctAnswer,
      options: allOptions,
      correctIndex: correctIndex,
      exampleSentence: _findExampleSentence(targetVocab.word, allVocabulary),
      lessonNumber: _findLessonNumber(targetVocab.word),
      lessonTitle: lessonTitle,
    );
  }

  String? _findExampleSentence(String word, List<Vocabulary> allVocabulary) {
    // 在课程内容中查找包含该单词的句子
    for (final lesson in _lessons) {
      final sentences = lesson.content.split(RegExp(r'[.!?]+'));
      for (final sentence in sentences) {
        final trimmedSentence = sentence.trim();
        if (trimmedSentence.isEmpty) continue;

        // 检查句子是否包含目标单词（不区分大小写）
        final wordPattern =
            RegExp(r'\b' + RegExp.escape(word) + r'\b', caseSensitive: false);
        if (wordPattern.hasMatch(trimmedSentence)) {
          return trimmedSentence;
        }
      }
    }
    return null;
  }

  int _findLessonNumber(String word) {
    // 查找单词所属的课程编号
    for (final lesson in _lessons) {
      for (final vocab in lesson.vocabulary) {
        if (vocab.word.toLowerCase() == word.toLowerCase()) {
          return lesson.lesson;
        }
      }
    }
    return 1; // 默认返回第1课
  }


  void _selectAnswer(int index) async {
    if (_isAnswered) return;

    final question = _questions[_currentQuestionIndex];
    final isCorrect = index == question.correctIndex;

    setState(() {
      _selectedAnswer = index;
      _isAnswered = true;
      _answerResults.add(isCorrect);

      if (isCorrect) {
        _correctAnswers++;
        _consecutiveCorrect++;
        
        // 震动反馈
        HapticFeedback.mediumImpact();
        
        // 连续答对3题以上显示连击动画
        if (_consecutiveCorrect >= 3) {
          _showCombo = true;
          _comboAnimationController?.reset();
          _comboAnimationController?.forward();
          
          // 3秒后隐藏连击提示
          Future.delayed(const Duration(seconds: 3), () {
            if (mounted) {
              setState(() {
                _showCombo = false;
              });
            }
          });
        }
      } else {
        _consecutiveCorrect = 0;
        _showCombo = false;
        
        // 震动反馈（错误）
        HapticFeedback.vibrate();
      }
    });
    
    // AI 模式下记录难度调整
    if (_isAiMode) {
      final difficultyChanged = _difficultyManager.recordAnswer(isCorrect);
      
      if (difficultyChanged) {
        final newDifficulty = _difficultyManager.getDifficultyDescription();
        
        // 显示难度变化提示
        if (mounted) {
          final message = isCorrect 
              ? '🎉 难度提升！当前: $newDifficulty' 
              : '💪 难度调整！当前: $newDifficulty';
          
          AppSnackBar.showInfo(context, message);
        }
      }
    }
    
    // 答错时记录错题
    if (!isCorrect) {
      await _wrongAnswerService.addWrongAnswer(
        word: question.word,
        correctAnswer: question.correctAnswer,
        userAnswer: question.options[index],
        lessonNumber: question.lessonNumber,
        lessonTitle: question.lessonTitle,
        exampleSentence: question.exampleSentence,
      );
      
      debugPrint('✅ 已记录错题: ${question.word}');
      
      // AI 模式下生成答题反馈
      if (_isAiMode && mounted) {
        _generateAndShowFeedback(question, question.options[index]);
      }
    }

    // 在英语→中文模式下显示例句并朗读
    if (_settings.testType == TestType.wordToChinese &&
        question.exampleSentence != null) {
      _showExampleSentenceAndSpeak();
    } else {
      // 其他模式直接进入下一题
      _proceedToNextQuestion();
    }
  }

  void _showExampleSentenceAndSpeak() async {
    final question = _questions[_currentQuestionIndex];
    final isCorrect = _selectedAnswer == question.correctIndex;

    setState(() {
      _showExampleSentence = true;
    });

    // 等待一小段时间让动画显示
    await Future.delayed(const Duration(milliseconds: 500));

    // 开始朗读例句
    if (question.exampleSentence != null && _flutterTts != null) {
      setState(() {
        _isPlayingTts = true;
      });

      _ttsCompleter = Completer<void>();
      await _flutterTts!.speak(question.exampleSentence!);
      await _ttsCompleter!.future;
      _ttsCompleter = null;

      // 朗读完成后，根据答案正确性决定额外等待时间
      final additionalDelay = isCorrect ? 1000 : 2000; // 正确1秒，错误2秒
      await Future.delayed(Duration(milliseconds: additionalDelay));
    } else {
      // 如果没有例句，使用默认延时
      final delay = isCorrect ? 1000 : 2000;
      await Future.delayed(Duration(milliseconds: delay));
    }

    // 直接进入下一题，不再额外延时
    _goToNextQuestion();
  }

  void _proceedToNextQuestion() {
    final delay =
        _selectedAnswer == _questions[_currentQuestionIndex].correctIndex
            ? 1000
            : 2000;

    Future.delayed(Duration(milliseconds: delay), () {
      _goToNextQuestion();
    });
  }

  void _goToNextQuestion() {
    if (mounted) {
      if (_settings.testMode == TestMode.quick) {
        // 单页：配对完成即结束
        if (_matchedPairs >= _quickTotalPairs) {
          setState(() {
            _isQuickMatchCompleted = true;
          });
          // 生成快速配对AI总结
          _generateQuickMatchSummary();
        }
        return;
      }

      if (_currentQuestionIndex < _questions.length - 1) {
        setState(() {
          _currentQuestionIndex++;
          _isAnswered = false;
          _selectedAnswer = null;
          _showExampleSentence = false;
          _isPlayingTts = false;
        });
      } else {
        setState(() {
          _isTestCompleted = true;
          _showExampleSentence = false;
          _isPlayingTts = false;
        });
      }
    }
  }

  void _resetTest() {
    setState(() {
      _questions.clear();
      _currentQuestionIndex = 0;
      _correctAnswers = 0;
      _isAnswered = false;
      _selectedAnswer = null;
      _isTestCompleted = false;
      _answerResults.clear();
      _showExampleSentence = false;
      _isPlayingTts = false;
      _quickMatchItems.clear();
      _currentGroup.clear();
      _isQuickMatchCompleted = false;
      _matchedPairs = 0;
      _quickMatchAiSummary = null;
      _isGeneratingQuickMatchSummary = false;
      _wordAttemptCounts.clear();
      _showCelebration = false;
      _celebrationAnimationController?.reset();
    });
  }

  // 快速配对测试界面
  Widget _buildQuickMatchScreen() {
    final totalPairs = _quickTotalPairs;
    final matchedPairs = _matchedPairs;
    final remainingPairs = totalPairs - matchedPairs;
    final progress = matchedPairs / totalPairs;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.purple[50]!,
            Colors.blue[50]!,
            Colors.pink[50]!,
          ],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              // 顶部进度卡片
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      spreadRadius: 0,
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Colors.purple[400]!, Colors.purple[600]!],
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.flash_on,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '快速配对挑战',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '已配对 $matchedPairs / $totalPairs  ·  剩余 $remainingPairs 对',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                        // 进度百分比徽章
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: progress >= 1.0
                                  ? [Colors.green[400]!, Colors.green[600]!]
                                  : [Colors.orange[400]!, Colors.orange[600]!],
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${(progress * 100).toInt()}%',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // 进度条
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: progress,
                        backgroundColor: Colors.grey[200],
                        valueColor: AlwaysStoppedAnimation<Color>(
                          progress >= 1.0 ? Colors.green[500]! : Colors.purple[500]!,
                        ),
                        minHeight: 8,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              
              // 配对区域
              Expanded(
                child: SingleChildScrollView(
                  child: _buildQuickMatchGrid(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickMatchGrid() {
    final wordItems = _currentGroup.where((item) => item.isWord && !item.isMatched).toList();
    final meaningItems = _currentGroup.where((item) => !item.isWord && !item.isMatched).toList();

    return Column(
      children: [
        // 单词区域
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.purple.withOpacity(0.1),
                spreadRadius: 0,
                blurRadius: 20,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.blue[400]!, Colors.blue[600]!],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.blue.withOpacity(0.3),
                          spreadRadius: 0,
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.abc,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    '英语单词',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${wordItems.length}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue[700],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.start,
                children: wordItems.map((item) => _buildMatchItem(item)).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        
        // 含义区域
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.green.withOpacity(0.1),
                spreadRadius: 0,
                blurRadius: 20,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.green[400]!, Colors.green[600]!],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.green.withOpacity(0.3),
                          spreadRadius: 0,
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.translate,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    '中文含义',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${meaningItems.length}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.green[700],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.start,
                children: meaningItems.map((item) => _buildMatchItem(item)).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMatchItem(QuickMatchItem item) {
    Color? backgroundColor;
    Color borderColor;
    Color textColor;
    IconData? iconData;
    Color? iconColor;
    List<Color>? gradientColors;
    double scale = 1.0;

    if (item.isMatched) {
      // 已匹配：绿色渐变
      gradientColors = [Colors.green[400]!, Colors.green[600]!];
      borderColor = Colors.green[600]!;
      textColor = Colors.white;
      iconData = Icons.check_circle;
      iconColor = Colors.white;
      scale = 0.95;
    } else if (item.isSelected) {
      // 已选中：橙色渐变
      gradientColors = [Colors.orange[400]!, Colors.orange[600]!];
      borderColor = Colors.orange[600]!;
      textColor = Colors.white;
      iconData = Icons.radio_button_checked;
      iconColor = Colors.white;
      scale = 1.05;
    } else {
      // 未选中：白色
      backgroundColor = Colors.grey[50]!;
      borderColor = item.isWord ? Colors.blue[200]! : Colors.green[200]!;
      textColor = Colors.black87;
    }

    return AnimatedScale(
      scale: scale,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        transform: item.isShaking
            ? (Matrix4.identity()
              ..translate(4.0, 0.0)
              ..translate(-8.0, 0.0)
              ..translate(4.0, 0.0))
            : Matrix4.identity(),
        child: InkWell(
          onTap: item.isMatched 
              ? null 
              : () {
                  // 如果是单词，先朗读再选择
                  if (item.isWord) {
                    _ttsService.speakWord(item.word, id: 'quick_match_${item.word}');
                  }
                  _selectMatchItem(item);
                },
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              gradient: gradientColors != null
                  ? LinearGradient(
                      colors: gradientColors,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : null,
              color: gradientColors == null ? backgroundColor : null,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor, width: 2),
              boxShadow: [
                BoxShadow(
                  color: item.isSelected || item.isMatched
                      ? borderColor.withOpacity(0.4)
                      : Colors.black.withOpacity(0.05),
                  spreadRadius: 0,
                  blurRadius: item.isSelected ? 12 : 8,
                  offset: Offset(0, item.isSelected ? 4 : 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (iconData != null) ...[
                  Icon(
                    iconData,
                    color: iconColor,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    item.isWord ? item.word : item.meaning,
                    style: TextStyle(
                      fontSize: 15,
                      color: textColor,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _selectMatchItem(QuickMatchItem item) {
    setState(() {
      // 规则：必须先选上面的英语，再选下面的中文
      final selectedWord = _currentGroup.firstWhere(
        (i) => i.isSelected && i.isWord,
        orElse: () => QuickMatchItem(word: '', meaning: '', isWord: true, pairId: -1),
      );

      // 如果点击的是英文项
      if (item.isWord) {
        // 切换英文选中；确保只有一个英文处于选中
        for (final i in _currentGroup.where((x) => x.isWord)) {
          i.isSelected = false;
        }
        item.isSelected = true;
        return;
      }

      // 点击的是中文项，需要有已选中的英文
      final hasSelectedWord = selectedWord.pairId != -1;
      if (!hasSelectedWord) {
        // 没有选英文就点中文，给中文抖动一下
        item.isShaking = true;
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) setState(() => item.isShaking = false);
        });
        return;
      }

      // 有英文被选中时，判断是否配对
      final isPair = selectedWord.pairId == item.pairId;
      if (isPair) {
        // 成功：两者标记匹配，清除选择，计数+1
        selectedWord.isMatched = true;
        item.isMatched = true;
        selectedWord.isSelected = false;
        _matchedPairs++;
        // 检查是否完成所有配对
        if (_matchedPairs >= _quickTotalPairs) {
          _isQuickMatchCompleted = true;
          _showCelebration = true;
          
          // 播放庆祝动画
          _celebrationAnimationController?.forward();
          
          // 1秒后隐藏庆祝信息
          Future.delayed(const Duration(seconds: 1), () {
            if (mounted) {
              setState(() {
                _showCelebration = false;
              });
            }
          });
          
          // 生成快速配对AI总结
          _generateQuickMatchSummary();
        }
      } else {
        // 失败：抖动英文和中文，并清除选择
        selectedWord.isShaking = true;
        item.isShaking = true;
        
        // 记录配对失败次数（以单词为key）
        final word = selectedWord.word;
        _wordAttemptCounts[word] = (_wordAttemptCounts[word] ?? 0) + 1;
        
        Future.delayed(const Duration(milliseconds: 300), () {
          if (!mounted) return;
          setState(() {
            selectedWord.isShaking = false;
            item.isShaking = false;
            selectedWord.isSelected = false;
          });
        });
      }
    });
  }

  Widget _buildQuickMatchSummary() {
    final accuracy = 100; // 快速配对测试没有错误概念，配对成功就是100%

    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              const SizedBox(height: 16),
              // 压缩后的成绩和按钮容器
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      spreadRadius: 1,
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // 第一行：成绩统计
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildCompactStatCard(
                          '完成率',
                          '100%',
                          Icons.check_circle,
                          Colors.green,
                        ),
                        _buildCompactStatCard(
                          '配对对数',
                          '$_quickTotalPairs/$_quickTotalPairs',
                          Icons.flash_on,
                          Colors.purple,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // 第二行：操作按钮
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _resetTest(),
                            icon: const Icon(Icons.refresh, size: 18),
                            label: const Text('重新测试', style: TextStyle(fontSize: 14)),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.home, size: 18),
                            label: const Text('返回首页', style: TextStyle(fontSize: 14)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.purple[600],
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              
              // AI分析总结
              const SizedBox(height: 16),
              _buildQuickMatchAiSummary(),
            ],
          ),
        ),
        
        // 悬浮的庆祝动画
        if (_showCelebration && _celebrationAnimation != null)
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: AnimatedBuilder(
                  animation: _celebrationAnimation!,
                  builder: (context, child) {
                    return Transform.scale(
                      scale: _celebrationAnimation!.value,
                      child: Opacity(
                        opacity: 1.0 - (_celebrationAnimation!.value * 0.3),
                        child: Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.95),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.purple.withOpacity(0.3),
                                spreadRadius: 5,
                                blurRadius: 20,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.emoji_events,
                                size: 80,
                                color: Colors.purple[600],
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                '配对完成！',
                                style: TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// 构建紧凑的统计卡片
  Widget _buildCompactStatCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey[600],
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 构建快速配对AI分析总结
  Widget _buildQuickMatchAiSummary() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.purple[50]!, Colors.blue[50]!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.purple[200]!, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.psychology, color: Colors.purple[700], size: 24),
              const SizedBox(width: 8),
              Text(
                'AI 学习分析',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.purple[700],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          
          // 加载中或显示AI分析内容
          if (_isGeneratingQuickMatchSummary)
            Center(
              child: Column(
                children: [
                  CircularProgressIndicator(color: Colors.purple[600]),
                  const SizedBox(height: 12),
                  Text(
                    '正在生成AI分析...',
                    style: TextStyle(
                      color: Colors.purple[600],
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            )
          else if (_quickMatchAiSummary != null)
            MarkdownBody(
              data: _quickMatchAiSummary!,
              styleSheet: MarkdownStyleSheet(
                p: const TextStyle(fontSize: 16, height: 1.6, color: Colors.black87),
                h2: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.purple[700]),
                h3: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.purple[600]),
                listBullet: TextStyle(color: Colors.purple[600], fontSize: 16),
              ),
            )
          else
            Center(
              child: Column(
                children: [
                  Icon(Icons.wb_cloudy_outlined, color: Colors.grey[400], size: 48),
                  const SizedBox(height: 12),
                  Text(
                    '暂无AI分析',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
  
  // ============================================================================
  // AI 智能测试相关 UI 组件
  // ============================================================================
  
  /// 构建难度指示器
  Widget _buildDifficultyIndicator() {
    final difficulty = _difficultyManager.currentDifficulty;
    final difficultyDesc = _difficultyManager.getDifficultyDescription();
    final encouragement = _difficultyManager.getEncouragementMessage();
    
    // 根据难度设置渐变色
    List<Color> gradientColors;
    IconData difficultyIcon;
    
    switch (difficulty) {
      case DifficultyLevel.easy:
        gradientColors = [Colors.green[300]!, Colors.green[500]!];
        difficultyIcon = Icons.emoji_emotions;
        break;
      case DifficultyLevel.medium:
        gradientColors = [Colors.yellow[300]!, Colors.orange[400]!];
        difficultyIcon = Icons.psychology;
        break;
      case DifficultyLevel.hard:
        gradientColors = [Colors.orange[400]!, Colors.red[400]!];
        difficultyIcon = Icons.fitness_center;
        break;
      case DifficultyLevel.expert:
        gradientColors = [Colors.red[500]!, Colors.purple[600]!];
        difficultyIcon = Icons.school;
        break;
    }
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: gradientColors[1].withOpacity(0.3),
            spreadRadius: 0,
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.3),
              shape: BoxShape.circle,
            ),
            child: Icon(
              difficultyIcon,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '当前难度: $difficultyDesc',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  encouragement,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          // 显示连击数
          if (_consecutiveCorrect > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.local_fire_department,
                    color: gradientColors[1],
                    size: 16,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$_consecutiveCorrect',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: gradientColors[1],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
  
  
  /// 生成并显示 AI 反馈
  Future<void> _generateAndShowFeedback(
    WordTestQuestion question,
    String userAnswer,
  ) async {
    // 显示加载对话框
    if (!mounted) return;
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const LoadingFeedbackDialog(),
    );
    
    try {
      // 调用 AI 生成反馈
      final feedback = await _geminiTestGenerator.generateQuestionFeedback(
        word: question.word,
        correctAnswer: question.correctAnswer,
        userAnswer: userAnswer,
        isCorrect: false,
        context: question.exampleSentence,
      );
      
      // 关闭加载对话框
      if (mounted) {
        Navigator.of(context).pop();
      }
      
      // 显示反馈对话框
      if (feedback != null && mounted) {
        await showDialog(
          context: context,
          builder: (_) => QuestionFeedbackDialog(
            feedback: feedback,
            onContinue: () {
              // 对话框已由内部关闭，无需额外操作
            },
            showAddToWrongBook: false, // 已自动添加到错题本
          ),
        );
        
        // 对话框关闭后延迟1秒进入下一题
        if (mounted) {
          await Future.delayed(const Duration(seconds: 1));
          if (mounted) {
            _goToNextQuestion();
          }
        }
      }
    } catch (e) {
      debugPrint('❌ 生成 AI 反馈失败: $e');
      
      // 关闭加载对话框
      if (mounted) {
        Navigator.of(context).pop();
      }
      
      // 显示错误提示
      if (mounted) {
        AppSnackBar.showError(
          context,
          'AI 反馈生成失败，请稍后重试',
        );
      }
    }
  }

  /// 生成快速配对AI总结
  Future<void> _generateQuickMatchSummary() async {
    if (!mounted) return;
    
    debugPrint('📊 [快速配对] 开始生成AI分析总结');
    
    setState(() {
      _isGeneratingQuickMatchSummary = true;
    });

    try {
      // 从配对项中提取单词和释义
      final words = <Map<String, dynamic>>[];
      final processedPairIds = <int>{};
      
      for (var item in _quickMatchItems) {
        if (!processedPairIds.contains(item.pairId)) {
          final word = item.word;
          final attempts = _wordAttemptCounts[word] ?? 0;
          words.add({
            'word': word,
            'meaning': item.meaning,
            'attempts': attempts, // 配对失败次数
          });
          processedPairIds.add(item.pairId);
        }
      }

      debugPrint('📝 [快速配对] 准备分析 ${words.length} 个单词');

      // 按照尝试次数分类
      final easyWords = words.where((w) => w['attempts'] == 0).toList();
      final mediumWords = words.where((w) => w['attempts'] >= 1 && w['attempts'] <= 2).toList();
      final hardWords = words.where((w) => w['attempts'] >= 3).toList();

      // 构建简洁的单词列表（只显示单词，不显示次数）
      String buildSimpleWordList(List<Map<String, dynamic>> wordList) {
        return wordList.map((w) => w['word']).join(', ');
      }

      final prompt = '''
你是一位专业的英语教学专家。学生刚完成了快速配对练习，请用流畅的段落文字对这批词汇进行总结性分析。

## 📊 测试数据

**总词汇量**: ${words.length} 个
- ✅ 掌握良好（一次成功）：${easyWords.length}个 ${easyWords.isNotEmpty ? '(${buildSimpleWordList(easyWords)})' : ''}
- ⚠️ 需要加强（2-3次尝试）：${mediumWords.length}个 ${mediumWords.isNotEmpty ? '(${buildSimpleWordList(mediumWords)})' : ''}
- 🔴 较为困难（3次以上）：${hardWords.length}个 ${hardWords.isNotEmpty ? '(${buildSimpleWordList(hardWords)})' : ''}

---

## 📋 分析要求

### 📖 词汇特征总结（150-200字）

请用一段流畅的文字，自然地提及所有词汇，总结以下内容：

- 这批词汇整体涵盖哪些词性（动词、名词、形容词等），各占比例如何
- 主要属于什么主题范围（如日常交流、学术表达、商务用语等）
- 整体难度水平如何，是否包含基础词汇（A1-A2）、中级词汇（B1-B2）或高级词汇（C1-C2）
- 词汇之间有什么关联（同主题、词族、反义词等），举例说明
- 是否有值得注意的词根词缀规律或特殊用法

**要求**：用自然流畅的段落呈现，像在讲述一个故事，自然提到具体单词作为例子。

---

### 🎯 学习表现分析（120-150字）

基于配对表现（掌握良好${easyWords.length}个/${mediumWords.length}个需加强/${hardWords.length}个困难），用一段文字分析：

${mediumWords.isNotEmpty || hardWords.isNotEmpty ? '''
- 学生的整体掌握情况如何，优势在哪里
- 对于需要加强和困难的词汇，可能是什么原因造成的（如：形近词混淆、抽象词理解、多义词困扰、低频词不熟悉等）
- 学生在词汇学习上的具体薄弱环节是什么
- 给出2-3条具体可行的学习建议，帮助攻克困难词汇
''' : '''
- 学生的整体掌握情况非常好
- 词汇学习的优势特点
- 建议继续学习的方向
'''}

**要求**：用鼓励性的语气，像老师在和学生对话，给出实用的建议。

---

**格式要求**：
- 用 ## 标题区分两个部分
- 用自然流畅的段落，不要用列表
- 适当使用 emoji 点缀（📚 ✨ 💡 等）
- 用温和专业的语气，像在面对面交流
''';

      // 使用 GeminiService 调用AI（与全文分析相同的方式）
      final summary = await _geminiService.queryText(
        prompt,
        model: 'gemini-2.5-flash', // 使用 Flash 模型获得更详细的分析
      );

      debugPrint('✅ [快速配对] AI分析生成成功，内容长度: ${summary.length}');

      if (mounted) {
        setState(() {
          _quickMatchAiSummary = summary;
          _isGeneratingQuickMatchSummary = false;
        });
      }
    } catch (e, stackTrace) {
      debugPrint('❌ [快速配对] 生成AI总结失败: $e');
      debugPrint('堆栈信息: $stackTrace');
      
      if (mounted) {
        setState(() {
          _quickMatchAiSummary = null;
          _isGeneratingQuickMatchSummary = false;
        });
      }
    }
  }
}
