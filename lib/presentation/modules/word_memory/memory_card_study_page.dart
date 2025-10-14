import 'package:flutter/material.dart';
import 'dart:math' as math;
import '../../../models/word_memory_card.dart';
import '../../../models/study_session.dart';
import '../../../services/memory/memory_algorithm_service.dart';
import '../../../services/memory/memory_card_service.dart';
import '../../../services/memory/ai_memory_assistant.dart';
import '../../../services/tts_service.dart';
import '../../../presentation/themes/app_colors.dart';

/// 记忆卡片学习页面
/// 
/// 翻卡交互式学习界面
class MemoryCardStudyPage extends StatefulWidget {
  final List<WordMemoryCard> cards;
  final bool isReview;

  const MemoryCardStudyPage({
    super.key,
    required this.cards,
    this.isReview = false,
  });

  @override
  State<MemoryCardStudyPage> createState() => _MemoryCardStudyPageState();
}

class _MemoryCardStudyPageState extends State<MemoryCardStudyPage>
    with SingleTickerProviderStateMixin {
  final _algorithmService = MemoryAlgorithmService();
  final _cardService = MemoryCardService();
  final _aiAssistant = AIMemoryAssistant();
  final _ttsService = TTSService();

  late List<WordMemoryCard> _cards;
  late StudySession _session;
  int _currentIndex = 0;
  bool _showAnswer = false;
  bool _isLoadingAI = false;
  String? _memoryTechnique;
  
  late AnimationController _flipController;
  late Animation<double> _flipAnimation;

  @override
  void initState() {
    super.initState();
    _cards = List.from(widget.cards)..shuffle(); // 打乱顺序
    _session = StudySession.create(
      type: widget.isReview ? SessionType.review : SessionType.newWords,
    );
    
    _flipController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    _flipAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _flipController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _flipController.dispose();
    _ttsService.stop();
    super.dispose();
  }

  WordMemoryCard get _currentCard => _cards[_currentIndex];
  bool get _isLastCard => _currentIndex >= _cards.length - 1;
  double get _progress => (_currentIndex + 1) / _cards.length;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isReview ? '复习模式' : '学习新词',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.volume_up),
            onPressed: _playPronunciation,
            tooltip: '发音',
          ),
        ],
      ),
      body: Column(
        children: [
          _buildProgressBar(),
          Expanded(
            child: _buildCardContent(),
          ),
          if (_showAnswer) _buildAnswerButtons(),
        ],
      ),
    );
  }

  /// 进度条
  Widget _buildProgressBar() {
    return Container(
      color: AppColors.primary,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_currentIndex + 1} / ${_cards.length}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                '正确率: ${_session.accuracy.toStringAsFixed(0)}%',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: _progress,
            backgroundColor: Colors.white30,
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
          ),
        ],
      ),
    );
  }

  /// 卡片内容
  Widget _buildCardContent() {
    return GestureDetector(
      onTap: _flipCard,
      child: Container(
        margin: const EdgeInsets.all(20),
        child: AnimatedBuilder(
          animation: _flipAnimation,
          builder: (context, child) {
            final angle = _flipAnimation.value * math.pi;
            final transform = Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateY(angle);
            
            return Transform(
              transform: transform,
              alignment: Alignment.center,
              child: angle < math.pi / 2
                  ? _buildCardFront()
                  : Transform(
                      transform: Matrix4.identity()..rotateY(math.pi),
                      alignment: Alignment.center,
                      child: _buildCardBack(),
                    ),
            );
          },
        ),
      ),
    );
  }

  /// 卡片正面（单词）
  Widget _buildCardFront() {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: AppColors.gradientPrimary,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            '单词',
            style: TextStyle(
              fontSize: 18,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            _currentCard.word,
            style: const TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
            textAlign: TextAlign.center,
          ),
          if (_currentCard.pronunciation != null) ...[
            const SizedBox(height: 12),
            Text(
              _currentCard.pronunciation!,
              style: const TextStyle(
                fontSize: 20,
                color: Colors.white70,
              ),
            ),
          ],
          const SizedBox(height: 40),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              '点击翻转查看释义',
              style: TextStyle(
                fontSize: 16,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 卡片背面（释义 + AI记忆技巧）
  Widget _buildCardBack() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.all(24),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 单词和释义
            Center(
              child: Column(
                children: [
                  Text(
                    _currentCard.word,
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _currentCard.meaning,
                    style: const TextStyle(
                      fontSize: 20,
                      color: Colors.black87,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            
            // 例句
            if (_currentCard.exampleSentence != null) ...[
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 12),
              const Row(
                children: [
                  Icon(Icons.format_quote, color: AppColors.info, size: 20),
                  SizedBox(width: 8),
                  Text(
                    '例句',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.info,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                _currentCard.exampleSentence!,
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.grey[700],
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
            
            // AI记忆技巧
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.lightbulb, color: AppColors.warning, size: 20),
                const SizedBox(width: 8),
                const Text(
                  'AI记忆技巧',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.warning,
                  ),
                ),
                const Spacer(),
                if (!_isLoadingAI && _memoryTechnique == null)
                  TextButton.icon(
                    onPressed: _generateMemoryTechnique,
                    icon: const Icon(Icons.auto_awesome, size: 16),
                    label: const Text('生成'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (_isLoadingAI)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_memoryTechnique != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.warningBackground,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _memoryTechnique!,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.black87,
                  ),
                ),
              )
            else
              Text(
                '点击"生成"按钮获取AI记忆技巧',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[600],
                  fontStyle: FontStyle.italic,
                ),
              ),
            
            const SizedBox(height: 24),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.infoBackground,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Text(
                  '点击翻转返回正面',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.info,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 答题按钮
  Widget _buildAnswerButtons() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            '你对这个单词的掌握程度？',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildAnswerButton(
                  label: '😕\n不认识',
                  quality: 0,
                  color: Colors.red,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildAnswerButton(
                  label: '🤔\n想起来了',
                  quality: 2,
                  color: Colors.orange,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildAnswerButton(
                  label: '😊\n很熟悉',
                  quality: 3,
                  color: Colors.blue,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildAnswerButton(
                  label: '⭐\n完全掌握',
                  quality: 4,
                  color: Colors.green,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAnswerButton({
    required String label,
    required int quality,
    required Color color,
  }) {
    return ElevatedButton(
      onPressed: () => _onAnswer(quality),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  // ==================== 功能方法 ====================

  /// 翻转卡片
  void _flipCard() {
    if (_showAnswer) {
      _flipController.reverse();
    } else {
      _flipController.forward();
    }
    setState(() {
      _showAnswer = !_showAnswer;
      if (_showAnswer) {
        _memoryTechnique = _currentCard.memoryTechnique;
      }
    });
  }

  /// 发音
  Future<void> _playPronunciation() async {
    await _ttsService.speak(_currentCard.word);
  }

  /// 生成记忆技巧
  Future<void> _generateMemoryTechnique() async {
    setState(() => _isLoadingAI = true);
    
    try {
      final technique = await _aiAssistant.generateMemoryTechnique(
        word: _currentCard.word,
        meaning: _currentCard.meaning,
        exampleSentence: _currentCard.exampleSentence,
      );
      
      final association = technique['association'] as String?;
      final mnemonic = technique['mnemonic'] as String?;
      
      final combinedTechnique = [
        if (association != null) association,
        if (mnemonic != null) '口诀：$mnemonic',
      ].join('\n\n');
      
      setState(() {
        _memoryTechnique = combinedTechnique.isNotEmpty 
            ? combinedTechnique 
            : '暂无记忆技巧';
        _isLoadingAI = false;
      });
      
      // 保存到卡片
      final updatedCard = _currentCard.copyWith(
        memoryTechnique: combinedTechnique,
        rootAnalysis: technique['rootAnalysis'] as String?,
        relatedWords: (technique['relatedWords'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList(),
      );
      await _cardService.updateCard(updatedCard);
      _cards[_currentIndex] = updatedCard;
    } catch (e) {
      debugPrint('❌ 生成记忆技巧失败: $e');
      setState(() {
        _memoryTechnique = '生成失败，请稍后重试';
        _isLoadingAI = false;
      });
    }
  }

  /// 答题
  Future<void> _onAnswer(int quality) async {
    // 更新卡片状态
    final updatedCard = _algorithmService.updateCardAfterReview(
      _currentCard,
      quality,
    );
    await _cardService.updateCard(updatedCard);
    
    // 更新会话
    _session = _session.recordAnswer(
      cardId: _currentCard.id,
      isCorrect: quality >= 2,
      score: quality,
    );
    
    // 下一张卡片或结束
    if (_isLastCard) {
      _finishSession();
    } else {
      setState(() {
        _currentIndex++;
        _showAnswer = false;
        _memoryTechnique = null;
        _flipController.reset();
      });
    }
  }

  /// 结束学习会话
  Future<void> _finishSession() async {
    _session = _session.end();
    
    if (mounted) {
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text(
            '学习完成！',
            style: TextStyle(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.celebration, size: 64, color: AppColors.success),
              const SizedBox(height: 16),
              Text(
                '学习了 ${_session.cardsStudied} 个单词',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                '正确率: ${_session.accuracy.toStringAsFixed(1)}%',
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 8),
              Text(
                '用时: ${(_session.totalDuration.inSeconds / 60).toStringAsFixed(1)} 分钟',
                style: const TextStyle(fontSize: 16),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('完成'),
            ),
          ],
        ),
      );
      
      Navigator.of(context).pop();
    }
  }
}

