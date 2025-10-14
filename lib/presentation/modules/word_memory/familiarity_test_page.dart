import 'package:flutter/material.dart';
import 'dart:math' as math;
import '../../../services/memory/familiarity_test_service.dart';
import '../../../services/tts_service.dart';
import '../../widgets/common/common_widgets.dart';
import 'test_result_page.dart';

/// 词汇熟悉度测试页面
/// 
/// 通过卡片滑动快速筛选单词熟悉度
class FamiliarityTestPage extends StatefulWidget {
  const FamiliarityTestPage({super.key});

  @override
  State<FamiliarityTestPage> createState() => _FamiliarityTestPageState();
}

class _FamiliarityTestPageState extends State<FamiliarityTestPage>
    with SingleTickerProviderStateMixin {
  final _testService = FamiliarityTestService();
  final _ttsService = TTSService();

  List<String> _words = [];
  int _currentIndex = 0;
  TestProgress? _progress;
  bool _isLoading = true;

  // 卡片拖动
  Offset _dragPosition = Offset.zero;
  double _dragAngle = 0.0;
  bool _isDragging = false;

  // 动画控制器
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _initializeTTS();
    _loadTest();
  }

  /// 初始化TTS服务
  Future<void> _initializeTTS() async {
    await _ttsService.initialize();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _ttsService.stop();
    super.dispose();
  }

  /// 加载测试数据
  Future<void> _loadTest() async {
    setState(() => _isLoading = true);

    try {
      // 获取测试进度
      final progress = await _testService.getCurrentTest();
      final words = await _testService.getTestWords();

      if (progress == null || words.isEmpty) {
        // 没有测试，返回
        if (mounted) {
          Navigator.pop(context);
          AppSnackBar.showError(context, '测试数据加载失败');
        }
        return;
      }

      // 过滤出未测试的单词
      final remainingWords =
          words.where((w) => !progress.results.containsKey(w)).toList();

      setState(() {
        _progress = progress;
        _words = remainingWords;
        _currentIndex = 0;
        _isLoading = false;
      });

      debugPrint('📖 加载测试: ${words.length}词, 已测${progress.currentIndex}');
      
      // 朗读第一个单词
      if (remainingWords.isNotEmpty) {
        _speakCurrentWord();
      }
    } catch (e) {
      debugPrint('❌ 加载测试失败: $e');
      if (mounted) {
        Navigator.pop(context);
        AppSnackBar.showError(context, '加载失败: $e');
      }
    }
  }

  /// 记录熟悉度并移动到下一个
  Future<void> _recordAndNext(FamiliarityLevel level) async {
    if (_currentIndex >= _words.length) return;

    final word = _words[_currentIndex];

    try {
      // 记录熟悉度
      await _testService.recordFamiliarity(word, level);

      // 更新进度
      final updatedProgress = await _testService.getCurrentTest();
      if (updatedProgress != null) {
        setState(() {
          _progress = updatedProgress;
        });
      }

      // 移动到下一个
      if (_currentIndex + 1 >= _words.length) {
        // 测试完成
        await _completeTest();
      } else {
        setState(() {
          _currentIndex++;
          _resetCardPosition();
        });
        
        // 朗读新单词
        _speakCurrentWord();
      }
    } catch (e) {
      debugPrint('❌ 记录失败: $e');
      AppSnackBar.showError(context, '记录失败');
    }
  }

  /// 完成测试
  Future<void> _completeTest() async {
    try {
      final results = await _testService.completeTest();

      if (mounted) {
        // 导航到结果页面
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => TestResultPage(results: results),
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ 完成测试失败: $e');
      if (mounted) {
        AppSnackBar.showError(context, '完成测试失败');
      }
    }
  }

  /// 重置卡片位置
  void _resetCardPosition() {
    _dragPosition = Offset.zero;
    _dragAngle = 0.0;
    _isDragging = false;
  }

  /// 撤销上一个操作
  Future<void> _undo() async {
    try {
      final undoneWord = await _testService.undoLast();

      if (undoneWord != null && _currentIndex > 0) {
        setState(() {
          _currentIndex--;
          _resetCardPosition();
        });

        // 更新进度
        final updatedProgress = await _testService.getCurrentTest();
        if (updatedProgress != null) {
          setState(() {
            _progress = updatedProgress;
          });
        }

        // 朗读撤销后的单词
        _speakCurrentWord();
        
        AppSnackBar.showSuccess(context, '已撤销');
      }
    } catch (e) {
      debugPrint('❌ 撤销失败: $e');
    }
  }

  /// 暂停测试
  Future<void> _pauseTest() async {
    final confirm = await AppDialog.showConfirm(
      context,
      title: '暂停测试',
      message: '进度已自动保存，下次可以继续测试',
      confirmText: '确定',
      cancelText: '取消',
    );

    if (confirm == true && mounted) {
      Navigator.pop(context);
    }
  }

  /// 朗读当前单词
  void _speakCurrentWord() {
    if (_currentIndex < _words.length) {
      final word = _words[_currentIndex];
      _ttsService.speakWord(word, id: 'familiarity_test_$_currentIndex');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        body: Container(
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
          child: const Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: Container(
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
          child: Column(
            children: [
              _buildHeader(),
              _buildProgressBar(),
              Expanded(
                child: _buildCardArea(),
              ),
              _buildHintArea(),
            ],
          ),
        ),
      ),
    );
  }
  
  /// 头部
  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
              onPressed: _pauseTest,
              padding: const EdgeInsets.all(8),
              constraints: const BoxConstraints(),
            ),
          ),
          const Expanded(
            child: Text(
              '词汇熟悉度测试',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
          // 撤销按钮
          Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: IconButton(
              icon: const Icon(Icons.undo, color: Colors.white, size: 20),
              onPressed: _currentIndex > 0 ? _undo : null,
              padding: const EdgeInsets.all(8),
              constraints: const BoxConstraints(),
            ),
          ),
          const SizedBox(width: 8),
          // 暂停按钮
          Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: IconButton(
              icon: const Icon(Icons.pause, color: Colors.white, size: 20),
              onPressed: _pauseTest,
              padding: const EdgeInsets.all(8),
              constraints: const BoxConstraints(),
            ),
          ),
        ],
      ),
    );
  }

  /// 进度条和统计信息（合并）
  Widget _buildProgressBar() {
    if (_progress == null) return const SizedBox.shrink();

    final total = _progress!.totalWords;
    final current = _progress!.currentIndex;
    final percentage = (current / total * 100).toStringAsFixed(1);
    final stats = _progress!.statistics;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // 进度信息和统计信息在一行
          Row(
            children: [
              // 进度文字
              Text(
                '$current/$total',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(width: 8),
              // 进度条
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: current / total,
                    backgroundColor: Colors.grey.shade200,
                    valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF667eea)),
                    minHeight: 4,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // 百分比
              Text(
                '$percentage%',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(width: 16),
              // 统计信息（简洁版）
              _buildStatItem('✓', stats[FamiliarityLevel.familiar] ?? 0, const Color(0xFF00b894)),
              const SizedBox(width: 12),
              _buildStatItem('?', stats[FamiliarityLevel.uncertain] ?? 0, const Color(0xFFfdcb6e)),
              const SizedBox(width: 12),
              _buildStatItem('✗', stats[FamiliarityLevel.unfamiliar] ?? 0, const Color(0xFFff7675)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String icon, int count, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          icon,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(width: 2),
        Text(
          count.toString(),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  /// 卡片区域
  Widget _buildCardArea() {
    if (_currentIndex >= _words.length) {
      return const Center(
        child: Text('测试完成！'),
      );
    }

    final word = _words[_currentIndex];

    return GestureDetector(
      onPanStart: (_) {
        setState(() => _isDragging = true);
      },
      onPanUpdate: (details) {
        setState(() {
          _dragPosition += details.delta;
          // 计算旋转角度（限制在-15到15度之间）
          _dragAngle = (_dragPosition.dx / 1000 * 15).clamp(-15.0, 15.0);
        });
      },
      onPanEnd: (details) {
        setState(() => _isDragging = false);

        // 判断滑动方向和距离
        final dx = _dragPosition.dx;
        final dy = _dragPosition.dy;
        final distance = math.sqrt(dx * dx + dy * dy);

        if (distance > 100) {
          // 左滑：认识
          if (dx < -50 && dy.abs() < 100) {
            _animateCardOut(Offset(-800, _dragPosition.dy), () {
              _recordAndNext(FamiliarityLevel.familiar);
            });
            return;
          }
          // 右滑：不认识
          else if (dx > 50 && dy.abs() < 100) {
            _animateCardOut(Offset(800, _dragPosition.dy), () {
              _recordAndNext(FamiliarityLevel.unfamiliar);
            });
            return;
          }
          // 上滑：不确定
          else if (dy < -50 && dx.abs() < 100) {
            _animateCardOut(Offset(_dragPosition.dx, -800), () {
              _recordAndNext(FamiliarityLevel.uncertain);
            });
            return;
          }
        }

        // 滑动距离不够，回弹
        _animateCardBack();
      },
      child: Center(
        child: Stack(
          alignment: Alignment.center,
          children: [
            // 下一张卡片（预览）
            if (_currentIndex + 1 < _words.length)
              Transform.scale(
                scale: 0.9,
                child: _buildCard(_words[_currentIndex + 1], isNext: true),
              ),

            // 当前卡片
            Transform.translate(
              offset: _dragPosition,
              child: Transform.rotate(
                angle: _dragAngle * math.pi / 180,
                child: _buildCard(word),
              ),
            ),

            // 滑动指示器
            if (_isDragging) _buildSwipeIndicators(),
          ],
        ),
      ),
    );
  }

  /// 构建单个卡片
  Widget _buildCard(String word, {bool isNext = false}) {
    final screenWidth = MediaQuery.of(context).size.width;
    final cardWidth = screenWidth * 0.6;  // 屏幕宽度的60%
    final cardHeight = cardWidth * 1.3;   // 保持宽高比
    
    return Container(
      width: cardWidth,
      height: cardHeight,
      decoration: BoxDecoration(
        gradient: isNext
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.grey.shade100,
                  Colors.grey.shade200,
                ],
              )
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white,
                  Color(0xFFF8F9FF),
                ],
              ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isNext ? 0.05 : 0.15),
            blurRadius: isNext ? 10 : 35,
            offset: Offset(0, isNext ? 5 : 18),
            spreadRadius: isNext ? 0 : -5,
          ),
        ],
      ),
      child: Stack(
        children: [
          // 装饰圆圈
          if (!isNext) ...[
            Positioned(
              top: -40,
              right: -40,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF667eea).withOpacity(0.1),
                      const Color(0xFF764ba2).withOpacity(0.1),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -25,
              left: -25,
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF667eea).withOpacity(0.08),
                      const Color(0xFF764ba2).withOpacity(0.08),
                    ],
                  ),
                ),
              ),
            ),
          ],
          // 单词
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 单词图标
                  if (!isNext)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                        ),
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF667eea).withOpacity(0.3),
                            blurRadius: 16,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.school,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                  SizedBox(height: isNext ? 20 : 28),
                  // 单词文本
                  Text(
                    word,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: isNext ? 36 : 50,
                      fontWeight: FontWeight.bold,
                      color: isNext ? Colors.grey.shade400 : const Color(0xFF2D3436),
                      letterSpacing: 1.2,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 14),
                  // 分隔线
                  if (!isNext)
                    Container(
                      width: 50,
                      height: 3,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                        ),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                ],
              ),
            ),
          ),
          // 朗读按钮
          if (!isNext)
            Positioned(
              bottom: 20,
              right: 20,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _speakCurrentWord,
                  borderRadius: BorderRadius.circular(25),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF667eea).withOpacity(0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.volume_up,
                      color: Color(0xFF667eea),
                      size: 24,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 滑动指示器
  Widget _buildSwipeIndicators() {
    final dx = _dragPosition.dx;
    final dy = _dragPosition.dy;

    Color? indicatorColor;
    IconData? indicatorIcon;
    String? indicatorText;

    if (dx < -50 && dy.abs() < 100) {
      // 左滑：认识
      indicatorColor = const Color(0xFF00b894);
      indicatorIcon = Icons.check_circle_rounded;
      indicatorText = '认识';
    } else if (dx > 50 && dy.abs() < 100) {
      // 右滑：不认识
      indicatorColor = const Color(0xFFff7675);
      indicatorIcon = Icons.cancel_rounded;
      indicatorText = '不认识';
    } else if (dy < -50 && dx.abs() < 100) {
      // 上滑：不确定
      indicatorColor = const Color(0xFFfdcb6e);
      indicatorIcon = Icons.help_rounded;
      indicatorText = '不确定';
    }

    if (indicatorColor == null) return const SizedBox.shrink();

    return Positioned(
      top: 60,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
        decoration: BoxDecoration(
          color: indicatorColor,
          borderRadius: BorderRadius.circular(25),
          boxShadow: [
            BoxShadow(
              color: indicatorColor.withOpacity(0.4),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(indicatorIcon, color: Colors.white, size: 28),
            const SizedBox(width: 10),
            Text(
              indicatorText!,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 提示区域
  Widget _buildHintArea() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _HintItem(
            icon: Icons.arrow_back,
            label: '认识',
            color: const Color(0xFF00b894),
          ),
          Container(
            width: 1,
            height: 24,
            color: Colors.grey.shade300,
          ),
          _HintItem(
            icon: Icons.arrow_forward,
            label: '不认识',
            color: const Color(0xFFff7675),
          ),
          Container(
            width: 1,
            height: 24,
            color: Colors.grey.shade300,
          ),
          _HintItem(
            icon: Icons.arrow_upward,
            label: '不确定',
            color: const Color(0xFFfdcb6e),
          ),
        ],
      ),
    );
  }


  /// 卡片飞出动画
  void _animateCardOut(Offset target, VoidCallback onComplete) {
    final animation = Tween<Offset>(
      begin: _dragPosition,
      end: target,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeOut,
      ),
    );

    animation.addListener(() {
      setState(() {
        _dragPosition = animation.value;
      });
    });

    _animationController.forward(from: 0).then((_) {
      onComplete();
      _animationController.reset();
    });
  }

  /// 卡片回弹动画
  void _animateCardBack() {
    final animation = Tween<Offset>(
      begin: _dragPosition,
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.elasticOut,
      ),
    );

    animation.addListener(() {
      setState(() {
        _dragPosition = animation.value;
        _dragAngle = (_dragPosition.dx / 1000 * 15).clamp(-15.0, 15.0);
      });
    });

    _animationController.forward(from: 0).then((_) {
      _animationController.reset();
      _resetCardPosition();
    });
  }
}

/// 提示项组件
class _HintItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _HintItem({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 16),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w500,
            color: Colors.grey.shade700,
          ),
        ),
      ],
    );
  }
}

