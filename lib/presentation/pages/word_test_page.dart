import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'dart:async';
import 'package:flutter_tts/flutter_tts.dart';
import '../../models/lesson.dart';
import '../../data/default_lessons.dart';
import '../../presentation/modules/lesson_editor/services/data_management/sync_progress_service.dart';
import '../../presentation/modules/lesson_editor/services/data_management/lesson_manager_service.dart';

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

class _WordTestPageState extends State<WordTestPage> {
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

  @override
  void initState() {
    super.initState();
    _initTts();
    _loadLessonsAndProgress();
  }

  @override
  void dispose() {
    _flutterTts?.stop();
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
        backgroundColor: const Color(0xFF3B82F6),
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
            colors: [Color(0xFFF8FAFC), Color(0xFFE0E7FF)],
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
                Icon(
                  Icons.spellcheck,
                  size: 64,
                  color: Colors.blue[600],
                ),
                const SizedBox(height: 16),
                const Text(
                  '单词测试',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                    fontFamily: 'TimesNewRoman',
                  ),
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

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        children: [
          // 进度条
          Container(
            padding: const EdgeInsets.all(16),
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
          const SizedBox(height: 24),

          // 题目卡片
          Container(
            width: double.infinity,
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
                // 题目
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blue[200]!),
                  ),
                  child: Column(
                    children: [
                      // 简化指示文字，只在第四题时显示完整描述
                      Text(
                        _currentQuestionIndex == 3
                            ? (_settings.testType == TestType.wordToChinese
                                ? '请选择正确的中文释义'
                                : '请选择正确的英语释义')
                            : (_settings.testType == TestType.wordToChinese
                                ? '中文释义'
                                : '英语释义'),
                        style: TextStyle(
                          fontSize: _currentQuestionIndex == 3 ? 14 : 12,
                          color: Colors.blue,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        question.word,
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                          fontFamily: 'TimesNewRoman',
                        ),
                      ),
                      // 例句显示在单词下面
                      if (_showExampleSentence &&
                          _settings.testType == TestType.wordToChinese &&
                          question.exampleSentence != null)
                        _buildInlineExampleSentence(question),
                    ],
                  ),
                ),

                // 选项
                const SizedBox(height: 24),
                _buildOptionCard(question, 0),
                const SizedBox(height: 12),
                if (_settings.testMode == TestMode.quick) ...[
                  // 快速配对数量选择
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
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
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.start,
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
                _buildOptionCard(question, 1),
                const SizedBox(height: 12),
                _buildOptionCard(question, 2),
                const SizedBox(height: 12),
                _buildOptionCard(question, 3),
              ],
            ),
          ),
        ],
      ),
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
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.green[200]!, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.article,
                color: Colors.green[600],
                size: 16,
              ),
              const SizedBox(width: 6),
              Text(
                '例句',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.green[600],
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              if (_isPlayingTts)
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.5,
                    valueColor:
                        AlwaysStoppedAnimation<Color>(Colors.green[600]!),
                  ),
                )
              else
                Icon(
                  Icons.volume_up,
                  color: Colors.green[600],
                  size: 16,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            question.exampleSentence!,
            style: const TextStyle(
              fontSize: 14,
              height: 1.4,
              color: Colors.black87,
              fontFamily: 'TimesNewRoman',
            ),
          ),
          if (question.lessonTitle != null) ...[
          const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.book_outlined, size: 12, color: Colors.grey[600]),
                const SizedBox(width: 4),
          Text(
                  question.lessonTitle!,
            style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[600],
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
    
    if (_settings.testMode == TestMode.random && _settings.selectedLessons.isEmpty) {
      print('选择的课程: 所有课程');
    } else if (_settings.selectedLessons.isNotEmpty) {
      print('选择的课程: ${_settings.selectedLessons}');
    } else {
      print('选择的课程: 前5课（最近学习模式默认）');
    }

    if (allVocabulary.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('选择的课程中没有词汇'),
          backgroundColor: Colors.orange,
        ),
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
    });
  }

  void _startQuickMatchTest() {
    final allVocabulary = <Vocabulary>[];

    // 收集所有词汇
    for (final lesson in _lessons) {
      allVocabulary.addAll(lesson.vocabulary);
    }

    if (allVocabulary.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('词汇数量不足，至少需要10个词汇进行配对测试'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // 按选择的题量生成词对（_quickTotalPairs），每对1个单词
    final pairsNeeded = _quickTotalPairs;
    allVocabulary.shuffle();
    final selectedVocabulary = allVocabulary.take(pairsNeeded).toList();

    // 生成配对项目
    _quickMatchItems.clear();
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


  void _selectAnswer(int index) {
    if (_isAnswered) return;

    setState(() {
      _selectedAnswer = index;
      _isAnswered = true;

      final isCorrect = index == _questions[_currentQuestionIndex].correctIndex;
      _answerResults.add(isCorrect);

      if (isCorrect) {
        _correctAnswers++;
      }
    });

    // 在英语→中文模式下显示例句并朗读
    if (_settings.testType == TestType.wordToChinese &&
        _questions[_currentQuestionIndex].exampleSentence != null) {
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
    });
  }

  // 快速配对测试界面
  Widget _buildQuickMatchScreen() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF667eea),
            Color(0xFF764ba2),
          ],
        ),
      ),
      child: SafeArea(
        child: Container(
          width: double.infinity,
          height: double.infinity,
          padding: const EdgeInsets.all(16.0),
          child: Container(
            width: double.infinity,
            height: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.95),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  spreadRadius: 0,
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF48BB78).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.touch_app,
                        color: Color(0xFF48BB78),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      '点击配对单词和含义',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2D3748),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Expanded(child: SingleChildScrollView(child: _buildQuickMatchGrid())),
              ],
            ),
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
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF667eea),
                Color(0xFF764ba2),
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF667eea).withOpacity(0.3),
                spreadRadius: 0,
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.translate,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    '英语单词',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: wordItems.map((item) => _buildMatchItem(item)).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        // 含义区域
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF48BB78),
                Color(0xFF38A169),
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF48BB78).withOpacity(0.3),
                spreadRadius: 0,
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.language,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    '中文含义',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: meaningItems.map((item) => _buildMatchItem(item)).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMatchItem(QuickMatchItem item) {
    Color backgroundColor = Colors.white;
    Color borderColor = Colors.white.withOpacity(0.3);
    Color textColor = const Color(0xFF2D3748);
    double elevation = 2;
    double scale = 1.0;

    if (item.isSelected) {
      backgroundColor = const Color(0xFFFFD93D);
      borderColor = const Color(0xFFFFD93D);
      textColor = const Color(0xFF2D3748);
      elevation = 8;
      scale = 1.05;
    } else if (item.isMatched) {
      backgroundColor = const Color(0xFF48BB78);
      borderColor = const Color(0xFF48BB78);
      textColor = Colors.white;
      elevation = 4;
    }

    return AnimatedScale(
      scale: scale,
      duration: const Duration(milliseconds: 200),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        child: InkWell(
          onTap: item.isMatched ? null : () => _selectMatchItem(item),
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            transform: item.isShaking
                ? (Matrix4.identity()
                  ..translate(4.0, 0.0)
                  ..translate(-8.0, 0.0)
                  ..translate(4.0, 0.0))
                : Matrix4.identity(),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor, width: 2),
              boxShadow: [
                BoxShadow(
                  color: backgroundColor.withOpacity(0.3),
                  spreadRadius: 0,
                  blurRadius: elevation,
                  offset: Offset(0, elevation / 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (item.isSelected) ...[
                  const Icon(
                    Icons.touch_app,
                    color: Color(0xFF2D3748),
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                ],
                if (item.isMatched) ...[
                  const Icon(
                    Icons.check_circle,
                    color: Colors.white,
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    item.isWord ? item.word : item.meaning,
                    style: TextStyle(
                      fontSize: 14,
                      color: textColor,
                      fontWeight: FontWeight.w600,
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
        if (_matchedPairs >= 10) {
          _isQuickMatchCompleted = true;
        }
      } else {
        // 失败：抖动英文和中文，并清除选择
        selectedWord.isShaking = true;
        item.isShaking = true;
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
                  Icons.emoji_events,
                  size: 64,
                  color: Colors.purple[600],
                ),
                const SizedBox(height: 16),
                const Text(
                  '配对完成！',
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
                      '完成率',
                      '100%',
                      Icons.check_circle,
                      Colors.green,
                    ),
                    _buildStatCard(
                      '配对对数',
                      '10/10',
                      Icons.flash_on,
                      Colors.purple,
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
                          backgroundColor: Colors.purple[600],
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
}
