import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 可拖动的悬浮按钮
/// 
/// 支持在屏幕上自由拖动并记住位置
class DraggableFloatingButton extends StatefulWidget {
  final VoidCallback onPressed;
  final IconData icon;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final String tooltip;
  final String positionKey; // 用于保存位置的键
  
  const DraggableFloatingButton({
    super.key,
    required this.onPressed,
    required this.icon,
    this.backgroundColor,
    this.foregroundColor,
    required this.tooltip,
    this.positionKey = 'draggable_button_position',
  });
  
  @override
  State<DraggableFloatingButton> createState() => _DraggableFloatingButtonState();
}

class _DraggableFloatingButtonState extends State<DraggableFloatingButton> {
  Offset _position = const Offset(12, 12); // 默认位置（右上角）
  bool _isDragging = false;
  
  @override
  void initState() {
    super.initState();
    _loadPosition();
  }
  
  /// 加载保存的位置
  Future<void> _loadPosition() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final x = prefs.getDouble('${widget.positionKey}_x');
      final y = prefs.getDouble('${widget.positionKey}_y');
      
      if (x != null && y != null) {
        setState(() {
          _position = Offset(x, y);
        });
      }
    } catch (e) {
      print('加载按钮位置失败: $e');
    }
  }
  
  /// 保存位置
  Future<void> _savePosition() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('${widget.positionKey}_x', _position.dx);
      await prefs.setDouble('${widget.positionKey}_y', _position.dy);
    } catch (e) {
      print('保存按钮位置失败: $e');
    }
  }
  
  @override
  Widget build(BuildContext context) {
    // 获取屏幕尺寸以限制拖动范围
    final size = MediaQuery.of(context).size;
    const buttonSize = 48.0; // mini FAB 的大小
    
    return Positioned(
      left: _position.dx,
      top: _position.dy,
      child: GestureDetector(
        onPanStart: (_) {
          setState(() => _isDragging = true);
        },
        onPanUpdate: (details) {
          setState(() {
            // 限制按钮在屏幕范围内
            final newX = (_position.dx + details.delta.dx)
                .clamp(0.0, size.width - buttonSize);
            final newY = (_position.dy + details.delta.dy)
                .clamp(0.0, size.height - buttonSize);
            _position = Offset(newX, newY);
          });
        },
        onPanEnd: (_) {
          setState(() => _isDragging = false);
          _savePosition();
        },
        child: AnimatedScale(
          scale: _isDragging ? 1.1 : 1.0,
          duration: const Duration(milliseconds: 150),
          child: FloatingActionButton(
            mini: true,
            onPressed: _isDragging ? null : widget.onPressed,
            backgroundColor: widget.backgroundColor,
            foregroundColor: widget.foregroundColor,
            tooltip: widget.tooltip,
            elevation: _isDragging ? 8 : 4,
            child: Icon(widget.icon),
          ),
        ),
      ),
    );
  }
}

