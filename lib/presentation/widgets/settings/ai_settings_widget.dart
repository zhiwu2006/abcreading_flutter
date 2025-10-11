import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/reading_preferences_provider.dart';
import '../../../services/ai/ai_analysis_cache_service.dart';
import '../../themes/app_colors.dart';
import '../common/app_snackbar.dart';

/// AI 分析设置界面
/// 
/// 提供自动分析开关和缓存管理功能
class AISettingsWidget extends StatelessWidget {
  const AISettingsWidget({super.key});
  
  @override
  Widget build(BuildContext context) {
    return Consumer<ReadingPreferencesProvider>(
      builder: (context, provider, child) {
        final autoAnalysisEnabled = provider.preferences.autoAnalysisEnabled;
        
        return ExpansionTile(
          leading: const Icon(Icons.auto_awesome, color: AppColors.primary),
          title: const Text(
            'AI 分析设置',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          subtitle: const Text(
            '自动分析和缓存管理',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          initiallyExpanded: false,
          children: [
            // 自动分析开关
            SwitchListTile(
              title: const Text('自动分析课程'),
              subtitle: const Text(
                '切换课程时自动进行 AI 分析\n（需要配置 API Key）',
                style: TextStyle(fontSize: 12),
              ),
              value: autoAnalysisEnabled,
              activeTrackColor: AppColors.primary,
              onChanged: (value) async {
                await provider.toggleAutoAnalysis();
                if (context.mounted) {
                  AppSnackBar.showSuccess(
                    context,
                    value ? '已开启自动分析' : '已关闭自动分析',
                  );
                }
              },
              secondary: Icon(
                autoAnalysisEnabled ? Icons.toggle_on : Icons.toggle_off,
                color: autoAnalysisEnabled ? AppColors.primary : Colors.grey,
                size: 32,
              ),
            ),
            
            const Divider(height: 1),
            
            // 缓存管理
            ListTile(
              leading: const Icon(Icons.storage, color: AppColors.secondary),
              title: const Text('缓存管理'),
              subtitle: const Text(
                '查看和清除已缓存的分析结果',
                style: TextStyle(fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showCacheManagement(context),
            ),
            
            const Divider(height: 1),
            
            // 帮助说明
            Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue[200]!),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, size: 20, color: Colors.blue[700]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '自动分析功能会在课程加载时后台分析内容，点击 AI 分析按钮时可立即查看结果。分析结果会缓存到本地，避免重复分析。',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.blue[900],
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
  
  /// 显示缓存管理对话框
  void _showCacheManagement(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => const _CacheManagementDialog(),
    );
  }
}

/// 缓存管理对话框
class _CacheManagementDialog extends StatefulWidget {
  const _CacheManagementDialog();
  
  @override
  State<_CacheManagementDialog> createState() => _CacheManagementDialogState();
}

class _CacheManagementDialogState extends State<_CacheManagementDialog> {
  final _cacheService = AIAnalysisCacheService();
  List<_CacheFileInfo> _cacheFiles = [];
  bool _isLoading = true;
  int _totalSize = 0;
  
  @override
  void initState() {
    super.initState();
    _loadCacheInfo();
  }
  
  Future<void> _loadCacheInfo() async {
    setState(() => _isLoading = true);
    
    try {
      final cacheDir = await _cacheService.getCacheDirectory();
      final files = cacheDir.listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.json'))
          .toList();
      
      final cacheFiles = <_CacheFileInfo>[];
      int totalSize = 0;
      
      for (final file in files) {
        final stat = await file.stat();
        final size = stat.size;
        totalSize += size;
        
        // 从文件名提取课程编号
        final filename = file.path.split('/').last;
        final match = RegExp(r'lesson_(\d+)_cache\.json').firstMatch(filename);
        final lessonNumber = match != null ? int.parse(match.group(1)!) : 0;
        
        cacheFiles.add(_CacheFileInfo(
          file: file,
          lessonNumber: lessonNumber,
          size: size,
          modifiedTime: stat.modified,
        ));
      }
      
      // 按课程编号排序
      cacheFiles.sort((a, b) => a.lessonNumber.compareTo(b.lessonNumber));
      
      if (mounted) {
        setState(() {
          _cacheFiles = cacheFiles;
          _totalSize = totalSize;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        AppSnackBar.showError(context, '加载缓存信息失败: $e');
      }
    }
  }
  
  Future<void> _clearAllCache() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认清除'),
        content: Text('确定要清除所有缓存吗？\n共 ${_cacheFiles.length} 个文件，${_formatSize(_totalSize)}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('清除'),
          ),
        ],
      ),
    );
    
    if (confirmed == true) {
      await _cacheService.clearAllCaches();
      if (mounted) {
        AppSnackBar.showSuccess(context, '已清除所有缓存');
        _loadCacheInfo();
      }
    }
  }
  
  Future<void> _clearSingleCache(int lessonNumber) async {
    await _cacheService.clearCache(lessonNumber);
    if (mounted) {
      AppSnackBar.showSuccess(context, '已清除 Lesson $lessonNumber 的缓存');
      _loadCacheInfo();
    }
  }
  
  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  
  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);
    
    if (difference.inDays > 0) return '${difference.inDays} 天前';
    if (difference.inHours > 0) return '${difference.inHours} 小时前';
    if (difference.inMinutes > 0) return '${difference.inMinutes} 分钟前';
    return '刚刚';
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
                const Icon(Icons.storage, color: Colors.white),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '缓存管理',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '查看和管理 AI 分析缓存',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_cacheFiles.isNotEmpty)
                  IconButton(
                    onPressed: _clearAllCache,
                    icon: const Icon(Icons.delete_sweep, color: Colors.white),
                    tooltip: '清除所有',
                  ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ],
            ),
          ),
          
          // 统计信息
          if (!_isLoading)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                border: Border(
                  bottom: BorderSide(color: Colors.grey[300]!),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildStatItem(
                    icon: Icons.folder,
                    label: '缓存文件',
                    value: '${_cacheFiles.length}',
                  ),
                  _buildStatItem(
                    icon: Icons.storage,
                    label: '总大小',
                    value: _formatSize(_totalSize),
                  ),
                ],
              ),
            ),
          
          // 缓存列表
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _cacheFiles.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.folder_open,
                              size: 64,
                              color: Colors.grey[400],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              '暂无缓存',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(8),
                        itemCount: _cacheFiles.length,
                        itemBuilder: (context, index) {
                          final cache = _cacheFiles[index];
                          return Card(
                            margin: const EdgeInsets.symmetric(
                              vertical: 4,
                              horizontal: 8,
                            ),
                            child: ListTile(
                leading: CircleAvatar(
                backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                child: Text(
                                  cache.lessonNumber.toString(),
                                  style: TextStyle(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              title: Text('Lesson ${cache.lessonNumber}'),
                              subtitle: Text(
                                '${_formatSize(cache.size)} • ${_formatTime(cache.modifiedTime)}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline, size: 20),
                                onPressed: () => _clearSingleCache(cache.lessonNumber),
                                color: Colors.red,
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Column(
      children: [
        Icon(icon, color: AppColors.primary, size: 24),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }
}

/// 缓存文件信息
class _CacheFileInfo {
  final File file;
  final int lessonNumber;
  final int size;
  final DateTime modifiedTime;
  
  _CacheFileInfo({
    required this.file,
    required this.lessonNumber,
    required this.size,
    required this.modifiedTime,
  });
}

