import 'package:flutter/foundation.dart';
import 'ai/gemini_test_generator.dart';

/// 自适应难度管理器
/// 
/// 根据学生答题表现动态调整测试难度
class AdaptiveDifficultyManager {
  // 当前难度
  DifficultyLevel _currentDifficulty = DifficultyLevel.easy;
  
  // 连续答对次数
  int _consecutiveCorrect = 0;
  
  // 连续答错次数
  int _consecutiveWrong = 0;
  
  // 总答题数
  int _totalAnswered = 0;
  
  // 总正确数
  int _totalCorrect = 0;
  
  // 难度调整历史
  final List<DifficultyChange> _history = [];
  
  // 难度调整阈值
  static const int _upgradeThreshold = 3;  // 连续答对3题提升难度
  static const int _downgradeThreshold = 2; // 连续答错2题降低难度
  
  /// 获取当前难度
  DifficultyLevel get currentDifficulty => _currentDifficulty;
  
  /// 获取正确率
  double get accuracy => _totalAnswered > 0 
      ? _totalCorrect / _totalAnswered 
      : 0.0;
  
  /// 获取难度调整历史
  List<DifficultyChange> get history => List.unmodifiable(_history);
  
  /// 记录答题结果并更新难度
  /// 
  /// [isCorrect] 是否答对
  /// 返回值：是否调整了难度
  bool recordAnswer(bool isCorrect) {
    _totalAnswered++;
    
    if (isCorrect) {
      _totalCorrect++;
      _consecutiveCorrect++;
      _consecutiveWrong = 0;
      
      // 检查是否需要提升难度
      if (_shouldUpgrade()) {
        _upgradeDifficulty();
        return true;
      }
    } else {
      _consecutiveWrong++;
      _consecutiveCorrect = 0;
      
      // 检查是否需要降低难度
      if (_shouldDowngrade()) {
        _downgradeDifficulty();
        return true;
      }
    }
    
    return false;
  }
  
  /// 重置管理器状态
  void reset({DifficultyLevel? initialDifficulty}) {
    _currentDifficulty = initialDifficulty ?? DifficultyLevel.easy;
    _consecutiveCorrect = 0;
    _consecutiveWrong = 0;
    _totalAnswered = 0;
    _totalCorrect = 0;
    _history.clear();
    
    debugPrint('🔄 难度管理器已重置，初始难度: $_currentDifficulty');
  }
  
  /// 手动设置难度
  void setDifficulty(DifficultyLevel difficulty) {
    if (_currentDifficulty != difficulty) {
      _addToHistory(
        oldDifficulty: _currentDifficulty,
        newDifficulty: difficulty,
        reason: '手动调整',
      );
      _currentDifficulty = difficulty;
      _consecutiveCorrect = 0;
      _consecutiveWrong = 0;
      
      debugPrint('🎚️ 手动设置难度: $difficulty');
    }
  }
  
  /// 获取难度描述
  String getDifficultyDescription() {
    switch (_currentDifficulty) {
      case DifficultyLevel.easy:
        return '简单 😊';
      case DifficultyLevel.medium:
        return '中等 🤔';
      case DifficultyLevel.hard:
        return '困难 💪';
      case DifficultyLevel.expert:
        return '专家 🎓';
    }
  }
  
  /// 获取难度颜色
  String getDifficultyColor() {
    switch (_currentDifficulty) {
      case DifficultyLevel.easy:
        return '#4CAF50'; // 绿色
      case DifficultyLevel.medium:
        return '#FFC107'; // 黄色
      case DifficultyLevel.hard:
        return '#FF9800'; // 橙色
      case DifficultyLevel.expert:
        return '#F44336'; // 红色
    }
  }
  
  /// 获取鼓励信息
  String getEncouragementMessage() {
    if (_consecutiveCorrect >= 5) {
      return '🔥 连对 $_consecutiveCorrect 题！太棒了！';
    } else if (_consecutiveCorrect >= 3) {
      return '✨ 连对 $_consecutiveCorrect 题！继续加油！';
    } else if (_consecutiveWrong >= 2) {
      return '💪 别灰心，仔细思考！';
    } else if (accuracy >= 0.9) {
      return '🌟 正确率高达 ${(accuracy * 100).toStringAsFixed(0)}%！';
    } else if (accuracy >= 0.7) {
      return '👍 表现不错，继续努力！';
    } else {
      return '📚 慢慢来，认真学习！';
    }
  }
  
  /// 获取统计摘要
  Map<String, dynamic> getSummary() {
    return {
      'currentDifficulty': _currentDifficulty.toString(),
      'totalAnswered': _totalAnswered,
      'totalCorrect': _totalCorrect,
      'accuracy': accuracy,
      'consecutiveCorrect': _consecutiveCorrect,
      'consecutiveWrong': _consecutiveWrong,
      'difficultyChanges': _history.length,
    };
  }
  
  // ============================================================================
  // 私有方法
  // ============================================================================
  
  /// 检查是否应该提升难度
  bool _shouldUpgrade() {
    // 已经是最高难度，不能再提升
    if (_currentDifficulty == DifficultyLevel.expert) {
      return false;
    }
    
    // 连续答对达到阈值
    if (_consecutiveCorrect >= _upgradeThreshold) {
      return true;
    }
    
    // 总体正确率很高且已答题足够多
    if (_totalAnswered >= 10 && accuracy >= 0.85) {
      return true;
    }
    
    return false;
  }
  
  /// 检查是否应该降低难度
  bool _shouldDowngrade() {
    // 已经是最低难度，不能再降低
    if (_currentDifficulty == DifficultyLevel.easy) {
      return false;
    }
    
    // 连续答错达到阈值
    if (_consecutiveWrong >= _downgradeThreshold) {
      return true;
    }
    
    // 总体正确率较低且已答题足够多
    if (_totalAnswered >= 10 && accuracy < 0.5) {
      return true;
    }
    
    return false;
  }
  
  /// 提升难度
  void _upgradeDifficulty() {
    final oldDifficulty = _currentDifficulty;
    
    switch (_currentDifficulty) {
      case DifficultyLevel.easy:
        _currentDifficulty = DifficultyLevel.medium;
        break;
      case DifficultyLevel.medium:
        _currentDifficulty = DifficultyLevel.hard;
        break;
      case DifficultyLevel.hard:
        _currentDifficulty = DifficultyLevel.expert;
        break;
      case DifficultyLevel.expert:
        return; // 已经是最高难度
    }
    
    _addToHistory(
      oldDifficulty: oldDifficulty,
      newDifficulty: _currentDifficulty,
      reason: '连续答对 $_consecutiveCorrect 题',
    );
    
    _consecutiveCorrect = 0;
    debugPrint('⬆️ 难度提升: $oldDifficulty → $_currentDifficulty');
  }
  
  /// 降低难度
  void _downgradeDifficulty() {
    final oldDifficulty = _currentDifficulty;
    
    switch (_currentDifficulty) {
      case DifficultyLevel.expert:
        _currentDifficulty = DifficultyLevel.hard;
        break;
      case DifficultyLevel.hard:
        _currentDifficulty = DifficultyLevel.medium;
        break;
      case DifficultyLevel.medium:
        _currentDifficulty = DifficultyLevel.easy;
        break;
      case DifficultyLevel.easy:
        return; // 已经是最低难度
    }
    
    _addToHistory(
      oldDifficulty: oldDifficulty,
      newDifficulty: _currentDifficulty,
      reason: '连续答错 $_consecutiveWrong 题',
    );
    
    _consecutiveWrong = 0;
    debugPrint('⬇️ 难度降低: $oldDifficulty → $_currentDifficulty');
  }
  
  /// 添加到历史记录
  void _addToHistory({
    required DifficultyLevel oldDifficulty,
    required DifficultyLevel newDifficulty,
    required String reason,
  }) {
    _history.add(DifficultyChange(
      oldDifficulty: oldDifficulty,
      newDifficulty: newDifficulty,
      reason: reason,
      timestamp: DateTime.now(),
      questionNumber: _totalAnswered,
    ));
  }
}

/// 难度变更记录
class DifficultyChange {
  final DifficultyLevel oldDifficulty;
  final DifficultyLevel newDifficulty;
  final String reason;
  final DateTime timestamp;
  final int questionNumber;
  
  const DifficultyChange({
    required this.oldDifficulty,
    required this.newDifficulty,
    required this.reason,
    required this.timestamp,
    required this.questionNumber,
  });
  
  @override
  String toString() {
    return 'Q$questionNumber: $oldDifficulty → $newDifficulty ($reason)';
  }
}

