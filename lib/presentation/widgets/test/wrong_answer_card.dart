import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../models/wrong_answer_record.dart';
import '../../themes/app_colors.dart';

/// 错题卡片组件
class WrongAnswerCard extends StatelessWidget {
  final WrongAnswerRecord record;
  final VoidCallback onDelete;
  final VoidCallback onMarkReviewed;
  final VoidCallback onViewExplanation;

  const WrongAnswerCard({
    super.key,
    required this.record,
    required this.onDelete,
    required this.onMarkReviewed,
    required this.onViewExplanation,
  });

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: Key(record.id),
      direction: DismissDirection.endToStart,
      background: _buildDismissBackground(),
      confirmDismiss: (direction) async {
        return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('确认删除'),
            content: Text('确定要删除"${record.word}"的错题记录吗？'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('取消'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('删除'),
              ),
            ],
          ),
        );
      },
      onDismissed: (direction) {
        onDelete();
      },
      child: Card(
        margin: const EdgeInsets.only(bottom: 12),
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: record.isReviewed ? Colors.green[200]! : Colors.red[200]!,
            width: 2,
          ),
        ),
        child: InkWell(
          onTap: onViewExplanation,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // 左侧：错误次数徽章
                _buildErrorBadge(),
                const SizedBox(width: 16),
                // 中间：单词和答案信息
                Expanded(
                  child: _buildContent(),
                ),
                // 右侧：操作按钮
                _buildActions(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDismissBackground() {
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 20),
      decoration: BoxDecoration(
        color: Colors.red,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Icon(Icons.delete, color: Colors.white, size: 28),
          SizedBox(width: 8),
          Text(
            '删除',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBadge() {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.red[300]!, Colors.red[500]!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.red.withOpacity(0.3),
            spreadRadius: 1,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '${record.wrongCount}',
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const Text(
            '次',
            style: TextStyle(
              fontSize: 10,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    final dateFormat = DateFormat('MM-dd HH:mm');
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 单词
        Row(
          children: [
            Text(
              record.word,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
                fontFamily: 'TimesNewRoman',
              ),
            ),
            const SizedBox(width: 8),
            if (record.isReviewed)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.green[100],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '已复习',
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.green[700],
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        
        // 正确答案
        Row(
          children: [
            Icon(Icons.check_circle, size: 16, color: Colors.green[600]),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                record.correctAnswer,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.green[700],
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        
        // 错误答案
        Row(
          children: [
            Icon(Icons.cancel, size: 16, color: Colors.red[600]),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                record.userAnswer,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.red[700],
                  decoration: TextDecoration.lineThrough,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        
        // 来源和时间
        Row(
          children: [
            Icon(Icons.book_outlined, size: 12, color: Colors.grey[600]),
            const SizedBox(width: 4),
            Text(
              record.lessonTitle ?? 'Lesson ${record.lessonNumber}',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(width: 12),
            Icon(Icons.access_time, size: 12, color: Colors.grey[600]),
            const SizedBox(width: 4),
            Text(
              dateFormat.format(record.timestamp),
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildActions(BuildContext context) {
    return Column(
      children: [
        IconButton(
          onPressed: onViewExplanation,
          icon: Icon(
            Icons.psychology,
            color: AppColors.primary,
          ),
          tooltip: '查看解析',
          iconSize: 24,
        ),
        if (!record.isReviewed)
          IconButton(
            onPressed: onMarkReviewed,
            icon: Icon(
              Icons.check_circle_outline,
              color: Colors.green[600],
            ),
            tooltip: '标记已复习',
            iconSize: 24,
          ),
        IconButton(
          onPressed: onDelete,
          icon: Icon(
            Icons.delete_outline,
            color: Colors.red[600],
          ),
          tooltip: '删除',
          iconSize: 24,
        ),
      ],
    );
  }
}

