import 'package:flutter/material.dart';
import 'dart:async';
import '../modules/lesson_editor/lesson_editor_module.dart';
import '../../models/lesson.dart';
import '../widgets/common/common_widgets.dart';
import '../themes/app_colors.dart';
import '../../core/mixins/loading_state_mixin.dart';
import '../../services/memory/memory_card_service.dart';

class EnhancedLessonListPage extends StatefulWidget {
  final bool selectMode; // 选择模式（用于单词记忆系统导入）
  
  const EnhancedLessonListPage({
    super.key,
    this.selectMode = false,
  });

  @override
  State<EnhancedLessonListPage> createState() => _EnhancedLessonListPageState();
}

class _EnhancedLessonListPageState extends State<EnhancedLessonListPage>
    with LoadingStateMixin {
  final AutoSyncService _autoSyncService = AutoSyncService.instance;
  final LessonManagerService _lessonManager = LessonManagerService.instance;
  final SupabaseService _supabaseService = SupabaseService.instance;

  List<Lesson> _lessons = [];
  StreamSubscription<Map<String, dynamic>>? _syncSubscription;
  String _lastSyncMessage = '';
  DateTime? _lastSyncTime;
  Set<int> _selectedLessonNumbers = {}; // 选择模式下选中的课程号

  @override
  void initState() {
    super.initState();
    _initializeData();
    _setupSyncListener();
  }

  @override
  void dispose() {
    _syncSubscription?.cancel();
    super.dispose();
  }

  /// 初始化数据（使用 LoadingStateMixin）
  Future<void> _initializeData() async {
    await executeWithLoading(
      () async {
        print('📚 开始加载课程列表...');

        // 确保自动同步服务已初始化
        if (!_autoSyncService.getStatus()['is_initialized']) {
          await _autoSyncService.forceReinitialize();
        }

        // 设置课程管理器为混合模式（优先远程数据）
        _lessonManager.setSource(LessonSource.mixed);

        // 加载课程数据
        await _loadLessons();

        print('✅ 课程列表加载完成，共 ${_lessons.length} 个课程');
      },
      errorPrefix: '初始化失败',
    );
  }

  /// 加载课程数据
  Future<void> _loadLessons() async {
    try {
      final lessons = await _lessonManager.getLessons();
      setState(() {
        _lessons = lessons;
      });
      clearError(); // 使用 Mixin 方法
    } catch (e) {
      print('❌ 加载课程失败: $e');
      setError('加载课程失败: $e'); // 使用 Mixin 方法
    }
  }

  /// 设置同步状态监听器
  void _setupSyncListener() {
    _syncSubscription = _autoSyncService.syncStatusStream.listen((status) {
      if (mounted) {
        setState(() {
          _lastSyncMessage = status['message'] ?? '';
          _lastSyncTime = DateTime.tryParse(status['timestamp'] ?? '');
        });

        // 如果同步成功，重新加载课程列表
        if (status['success'] == true && 
            (status['type'] == 'initial_sync_completed' || 
             status['type'] == 'auto_sync_completed' ||
             status['type'] == 'manual_sync_completed' ||
             status['type'] == 'smart_sync_completed')) {
          print('🔄 检测到同步完成，重新加载课程列表...');
          _loadLessons();
        }

        // 显示同步状态消息
        _showSyncStatusMessage(status);
      }
    });
  }

  /// 显示同步状态消息
  void _showSyncStatusMessage(Map<String, dynamic> status) {
    final type = status['type'] as String?;
    final success = status['success'] as bool? ?? false;
    final message = status['message'] as String? ?? '';

    // 只显示重要的同步消息
    if (type == 'initial_sync_completed' || 
        type == 'manual_sync_completed' ||
        (type == 'auto_sync_completed' && (status['changed_count'] ?? 0) > 0)) {
      
      if (success) {
        AppSnackBar.showSuccess(
          context,
          message,
          duration: const Duration(seconds: 3),
        );
      } else {
        AppSnackBar.showError(
          context,
          message,
          duration: const Duration(seconds: 3),
        );
      }
    }
  }

  /// 手动刷新数据（使用 LoadingStateMixin）
  Future<void> _refreshData() async {
    await executeWithLoading(
      () async {
        // 触发手动同步
        final syncResult = await _autoSyncService.manualSync();
        
        if (syncResult['success']) {
          // 同步成功后重新加载课程
          await _loadLessons();
        } else {
          // 同步失败，仍然尝试加载本地数据
          await _loadLessons();
          
          if (mounted) {
            AppSnackBar.showWarning(
              context,
              '⚠️ 同步失败，显示本地数据: ${syncResult['message']}',
            );
          }
        }
      },
      errorPrefix: '刷新失败',
      onError: (error) {
        if (mounted) {
          AppSnackBar.showError(context, '❌ $error');
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.selectMode ? '选择课程导入单词' : '课程列表'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        actions: [
          if (widget.selectMode && _selectedLessonNumbers.isNotEmpty)
            TextButton(
              onPressed: _confirmImport,
              child: Text(
                '导入 (${_selectedLessonNumbers.length})',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            )
          else ...[
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: isLoading ? null : _refreshData,
              tooltip: '刷新数据',
            ),
            if (!widget.selectMode)
              IconButton(
                icon: const Icon(Icons.settings),
                onPressed: () => _showSyncSettings(),
                tooltip: '同步设置',
              ),
          ],
        ],
      ),
      body: Column(
        children: [
          if (!widget.selectMode) _buildSyncStatusBar(),
          Expanded(
            child: _buildContent(),
          ),
        ],
      ),
    );
  }

  /// 构建同步状态栏
  Widget _buildSyncStatusBar() {
    final syncStatus = _autoSyncService.getStatus();
    final isConnected = syncStatus['supabase_connected'] as bool;
    final isAutoSyncEnabled = syncStatus['is_auto_sync_enabled'] as bool;
    final currentSource = syncStatus['lesson_manager_source'] as String;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isConnected ? Colors.green[50] : Colors.orange[50],
        border: Border(
          bottom: BorderSide(
            color: isConnected ? Colors.green[200]! : Colors.orange[200]!,
          ),
        ),
      ),
      child: Row(
        children: [
          Icon(
            isConnected ? Icons.cloud_done : Icons.cloud_off,
            color: isConnected ? Colors.green : Colors.orange,
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isConnected ? '已连接到 Supabase' : '未连接到 Supabase',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isConnected ? Colors.green[700] : Colors.orange[700],
                  ),
                ),
                if (_lastSyncMessage.isNotEmpty) ...[
                  Text(
                    _lastSyncMessage,
                    style: TextStyle(
                      fontSize: 10,
                      color: isConnected ? Colors.green[600] : Colors.orange[600],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (isConnected) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: isAutoSyncEnabled ? Colors.blue[100] : Colors.grey[200],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                isAutoSyncEnabled ? '自动同步' : '手动模式',
                style: TextStyle(
                  fontSize: 10,
                  color: isAutoSyncEnabled ? Colors.blue[700] : Colors.grey[600],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 构建主要内容（使用 LoadingStateMixin）
  Widget _buildContent() {
    return buildContentWrapper(
      content: _buildLessonList(),
      hasData: _lessons.isNotEmpty,
      loadingMessage: '正在加载课程数据...',
      emptyMessage: '暂无课程数据\n\n请尝试手动同步',
      errorTitle: '加载失败',
      onRetry: _refreshData,
    );
  }

  /// 构建课程列表
  Widget _buildLessonList() {
    return RefreshIndicator(
      onRefresh: _refreshData,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _lessons.length,
        // 性能优化
        itemExtent: 120,
        cacheExtent: 1000,
        addAutomaticKeepAlives: false,
        physics: const BouncingScrollPhysics(),
        itemBuilder: (context, index) {
          final lesson = _lessons[index];
          return _buildLessonCard(lesson, index);
        },
      ),
    );
  }

  /// 构建课程卡片
  Widget _buildLessonCard(Lesson lesson, int index) {
    final isSelected = _selectedLessonNumbers.contains(lesson.lesson);
    
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: widget.selectMode && isSelected 
            ? AppColors.infoBackground 
            : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: widget.selectMode && isSelected 
            ? Border.all(color: AppColors.primary, width: 2)
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: () => widget.selectMode 
            ? _toggleLessonSelection(lesson.lesson)
            : _openLesson(lesson),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              if (widget.selectMode)
                Container(
                  width: 24,
                  height: 24,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.primary : Colors.transparent,
                    border: Border.all(
                      color: isSelected ? AppColors.primary : Colors.grey,
                      width: 2,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: isSelected 
                      ? const Icon(Icons.check, color: Colors.white, size: 16)
                      : null,
                ),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.blue[100],
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Center(
                  child: Text(
                    '${lesson.lesson}',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.blue[700],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lesson.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${lesson.vocabulary.length} 个生词',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                widget.selectMode 
                    ? (isSelected ? Icons.check_circle : Icons.circle_outlined)
                    : Icons.arrow_forward_ios,
                color: widget.selectMode && isSelected 
                    ? AppColors.primary 
                    : Colors.grey[400],
                size: widget.selectMode ? 24 : 16,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 切换课程选择状态
  void _toggleLessonSelection(int lessonNumber) {
    setState(() {
      if (_selectedLessonNumbers.contains(lessonNumber)) {
        _selectedLessonNumbers.remove(lessonNumber);
      } else {
        _selectedLessonNumbers.add(lessonNumber);
      }
    });
  }

  /// 确认导入选中的课程
  Future<void> _confirmImport() async {
    if (_selectedLessonNumbers.isEmpty) return;
    
    final selectedLessons = _lessons
        .where((l) => _selectedLessonNumbers.contains(l.lesson))
        .toList();
    
    // 导入到记忆系统
    final cardService = MemoryCardService();
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(
          child: CircularProgressIndicator(),
        ),
      );
      
      final totalImported = await cardService.importFromLessons(selectedLessons);
      
      if (mounted) {
        Navigator.pop(context); // 关闭加载对话框
        Navigator.pop(context, totalImported); // 返回导入数量
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // 关闭加载对话框
        AppSnackBar.showError(context, '导入失败: $e');
      }
    }
  }

  /// 打开课程详情
  void _openLesson(Lesson lesson) {
    // 这里可以导航到课程详情页面
    AppSnackBar.showInfo(
      context,
      '打开课程: ${lesson.title}',
      duration: const Duration(seconds: 1),
    );
  }

  /// 显示同步设置对话框
  void _showSyncSettings() {
    final syncStatus = _autoSyncService.getStatus();
    
    // 构建同步状态信息
    final statusInfo = StringBuffer();
    statusInfo.writeln('Supabase 连接: ${syncStatus['supabase_connected'] ? '已连接' : '未连接'}');
    statusInfo.writeln('自动同步: ${syncStatus['is_auto_sync_enabled'] ? '已启用' : '已禁用'}');
    statusInfo.writeln('同步间隔: ${syncStatus['sync_interval_minutes']} 分钟');
    statusInfo.writeln('数据源: ${_getSourceName(syncStatus['lesson_manager_source'])}');
    if (_lastSyncTime != null) {
      statusInfo.writeln('最后同步: ${_formatDateTime(_lastSyncTime!)}');
    }
    statusInfo.write('课程数量: ${_lessons.length}');
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('同步设置'),
        content: Text(
          statusInfo.toString(),
          style: const TextStyle(fontSize: 14, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _refreshData();
            },
            child: const Text('手动同步'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  /// 获取数据源名称
  String _getSourceName(String source) {
    switch (source) {
      case 'LessonSource.local':
        return '本地数据';
      case 'LessonSource.remote':
        return '远程数据';
      case 'LessonSource.mixed':
        return '智能混合';
      default:
        return '未知';
    }
  }

  /// 格式化时间
  String _formatDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return '刚刚';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes}分钟前';
    } else if (difference.inDays < 1) {
      return '${difference.inHours}小时前';
    } else {
      return '${difference.inDays}天前';
    }
  }
}