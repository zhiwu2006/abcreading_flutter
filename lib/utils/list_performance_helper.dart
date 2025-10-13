import 'package:flutter/material.dart';

/// 列表性能优化助手
/// 提供ListView渲染性能优化的工具方法和最佳实践配置
class ListPerformanceHelper {
  /// 计算最优缓存范围
  /// 根据列表项数量动态调整缓存范围，提升滚动流畅度
  static double calculateOptimalCacheExtent(int itemCount) {
    if (itemCount < 50) {
      return 500.0;  // 小列表：缓存5屏左右
    } else if (itemCount < 200) {
      return 1000.0; // 中等列表：缓存10屏左右
    } else {
      return 1500.0; // 大列表：缓存15屏左右
    }
  }
  
  /// 判断是否应该使用固定项高度
  /// 固定高度能显著提升长列表性能
  static bool shouldUseItemExtent(int itemCount) {
    return itemCount > 30; // 超过30项建议使用固定高度
  }
  
  /// 构建优化的 ListView
  /// 自动应用性能优化配置
  static Widget buildOptimizedListView({
    required int itemCount,
    required IndexedWidgetBuilder itemBuilder,
    double? itemExtent,
    ScrollController? controller,
    EdgeInsets? padding,
    ScrollPhysics? physics,
    bool shrinkWrap = false,
    Key? key,
  }) {
    return ListView.builder(
      key: key,
      controller: controller,
      itemCount: itemCount,
      itemBuilder: itemBuilder,
      padding: padding,
      physics: physics,
      shrinkWrap: shrinkWrap,
      
      // 性能优化参数
      itemExtent: itemExtent,
      cacheExtent: calculateOptimalCacheExtent(itemCount),
      addAutomaticKeepAlives: false,     // 不自动保持子组件状态
      addRepaintBoundaries: true,        // 添加重绘边界，减少重绘范围
      addSemanticIndexes: true,          // 保持语义索引，提升可访问性
    );
  }
  
  /// 构建优化的分隔符 ListView
  static Widget buildOptimizedSeparatedListView({
    required int itemCount,
    required IndexedWidgetBuilder itemBuilder,
    required IndexedWidgetBuilder separatorBuilder,
    ScrollController? controller,
    EdgeInsets? padding,
    ScrollPhysics? physics,
    bool shrinkWrap = false,
    Key? key,
  }) {
    return ListView.separated(
      key: key,
      controller: controller,
      itemCount: itemCount,
      itemBuilder: itemBuilder,
      separatorBuilder: separatorBuilder,
      padding: padding,
      physics: physics,
      shrinkWrap: shrinkWrap,
      
      // 性能优化参数
      cacheExtent: calculateOptimalCacheExtent(itemCount),
      addAutomaticKeepAlives: false,
      addRepaintBoundaries: true,
    );
  }
  
  /// 性能优化建议
  static Map<String, dynamic> getOptimizationRecommendations(int itemCount) {
    return {
      'useItemExtent': shouldUseItemExtent(itemCount),
      'cacheExtent': calculateOptimalCacheExtent(itemCount),
      'addAutomaticKeepAlives': false,
      'addRepaintBoundaries': true,
      'recommendation': itemCount > 100 
          ? '建议使用固定项高度和虚拟滚动优化' 
          : itemCount > 30
              ? '建议使用固定项高度提升性能'
              : '当前列表大小适中，无需特殊优化',
    };
  }
}

/// 性能监控mixin
/// 用于监控列表构建和滚动性能
mixin ListPerformanceMonitor<T extends StatefulWidget> on State<T> {
  final Stopwatch _buildStopwatch = Stopwatch();
  int _buildCount = 0;
  
  @override
  void initState() {
    super.initState();
    _buildStopwatch.start();
  }
  
  @override
  void dispose() {
    _buildStopwatch.stop();
    super.dispose();
  }
  
  /// 记录构建开始
  void recordBuildStart() {
    _buildCount++;
    if (_buildCount % 10 == 0) {
      print('[性能] ${widget.runtimeType} 已构建 $_buildCount 次');
    }
  }
  
  /// 获取构建统计
  Map<String, dynamic> getBuildStats() {
    return {
      'buildCount': _buildCount,
      'totalTime': _buildStopwatch.elapsed,
      'averageTime': _buildCount > 0 
          ? _buildStopwatch.elapsed.inMilliseconds / _buildCount 
          : 0,
    };
  }
}

