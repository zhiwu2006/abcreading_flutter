import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:io';
import '../../../../models/lesson.dart';
import '../../../../data/default_lessons.dart';
import 'services/data_management/lesson_manager_service.dart';
import 'services/data_management/incremental_sync_service.dart';
import 'lesson_detail_editor_page.dart';
import '../../widgets/common/common_widgets.dart';
import '../../themes/app_colors.dart';
import '../../../../core/utils/form_validators.dart';


class LessonEditorPage extends StatefulWidget {
  const LessonEditorPage({super.key});

  @override
  State<LessonEditorPage> createState() => _LessonEditorPageState();
}

class _LessonEditorPageState extends State<LessonEditorPage> {
  final TextEditingController _jsonController = TextEditingController();
  List<Lesson> _localLessons = [];
  bool _isLoading = false;
  String? _errorMessage;
  
  // 多选功能相关状态
  bool _isMultiSelectMode = false;
  Set<int> _selectedLessonIds = <int>{};
  
  // 排序功能相关状态（只保留按编号排序）
  bool _isAscending = true; // true: 升序, false: 降序

  @override
  void initState() {
    super.initState();
    _loadLocalLessons();
  }

  @override
  void dispose() {
    _jsonController.dispose();
    super.dispose();
  }

  /// 验证JSON格式
  bool _isValidJson(String jsonString) {
    try {
      jsonDecode(jsonString);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 规范化可能带前导零的课号，如 000/001/010 -> 0/1/10
  String _normalizeLessonNumbersInRawJson(String raw) {
    // 仅替换数值型的 lesson 字段，不动字符串
    return raw.replaceAllMapped(
      RegExp(r'"lesson"\s*:\s*(\d+)'),
      (m) {
        final parsed = int.tryParse(m.group(1) ?? '0') ?? 0;
        return '"lesson": $parsed';
      },
    );
  }

  /// 验证课程数据（使用 FormValidators 工具）
  List<String> _validateLessons(List<Lesson> lessons) {
    final errors = <String>[];
    
    for (int i = 0; i < lessons.length; i++) {
      final lesson = lessons[i];
      final prefix = '第${i + 1}个课程';
      
      // 验证课程编号
      final lessonNumberResult = FormValidators.validatePositiveInteger(
        lesson.lesson.toString(),
        fieldName: '$prefix的课程编号',
      );
      if (!lessonNumberResult.isValid) {
        errors.add(lessonNumberResult.errorMessage);
      }
      
      // 验证标题
      final titleResult = FormValidators.validateNotEmpty(
        lesson.title,
        fieldName: '$prefix的课程标题',
      );
      if (!titleResult.isValid) {
        errors.add(titleResult.errorMessage);
      }
      
      // 验证内容
      final contentResult = FormValidators.validateNotEmpty(
        lesson.content,
        fieldName: '$prefix的课程内容',
      );
      if (!contentResult.isValid) {
        errors.add(contentResult.errorMessage);
      }
      
      // 验证词汇
      for (int j = 0; j < lesson.vocabulary.length; j++) {
        final vocab = lesson.vocabulary[j];
        
        final wordResult = FormValidators.validateVocabularyWord(
          vocab.word,
          index: j + 1,
        );
        if (!wordResult.isValid) {
          errors.add('$prefix: ${wordResult.errorMessage}');
        }
        
        final meaningResult = FormValidators.validateVocabularyMeaning(
          vocab.meaning,
          index: j + 1,
        );
        if (!meaningResult.isValid) {
          errors.add('$prefix: ${meaningResult.errorMessage}');
        }
      }
      
      // 验证问题
      for (int j = 0; j < lesson.questions.length; j++) {
        final question = lesson.questions[j];
        
        final questionResult = FormValidators.validateQuestionText(
          question.question,
          index: j + 1,
        );
        if (!questionResult.isValid) {
          errors.add('$prefix: ${questionResult.errorMessage}');
        }
        
        final optionsResult = FormValidators.validateQuestionOptions(
          {
            'A': question.options.a,
            'B': question.options.b,
            'C': question.options.c,
            'D': question.options.d,
          },
          index: j + 1,
        );
        if (!optionsResult.isValid) {
          errors.add('$prefix: ${optionsResult.errorMessage}');
        }
        
        final answerResult = FormValidators.validateQuestionAnswer(
          question.answer,
          index: j + 1,
        );
        if (!answerResult.isValid) {
          errors.add('$prefix: ${answerResult.errorMessage}');
        }
      }
    }
    
    return errors;
  }

  Future<void> _loadLocalLessons() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 强制同步远程数据到本地缓存，确保数据一致性
      print('🔄 课程编辑器：强制同步远程数据到本地缓存...');
      final syncSuccess = await LessonManagerService.instance.syncRemoteToLocal();
      if (syncSuccess) {
        print('✅ 课程编辑器：本地缓存已同步');
      } else {
        print('⚠️ 课程编辑器：同步失败，使用现有缓存');
      }
      
      // 强制刷新缓存，确保获取最新数据
      await LessonManagerService.instance.forceReloadLocalCache();
      // 使用混合模式，与主界面保持一致
      final lessons = await LessonManagerService.instance.getLessons();
      setState(() {
        _localLessons = lessons;
        _isLoading = false;
      });
      _sortLessons();
    } catch (e) {
      setState(() {
        _errorMessage = '加载课程失败: $e';
        _isLoading = false;
      });
    }
  }

  /// 清除所有缓存
  Future<void> _clearAllCache() async {
    try {
      print('🗑️ 清除所有课程缓存...');
      
      // 清除LessonManagerService的缓存
      LessonManagerService.instance.setSource(LessonSource.local);
      
      // 清除SharedPreferences中的缓存
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('cached_lessons');
      await prefs.remove('last_sync_time');
      
      print('✅ 所有缓存已清除');
    } catch (e) {
      print('❌ 清除缓存失败: $e');
    }
  }

  /// 重新加载课程（不清除缓存）
  Future<void> _reloadLessonsWithoutClearingCache() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // 强制刷新缓存，确保获取最新数据
      await LessonManagerService.instance.forceReloadLocalCache();
      
      // 直接获取本地课程，确保获取最新数据
      final lessons = await LessonManagerService.instance.getLocalLessons();
      
      setState(() {
        _localLessons = lessons;
        _isLoading = false;
        _errorMessage = null; // 清除错误信息
      });
      
      _sortLessons();
      
      print('🔄 课程列表已更新，当前课程数量: ${_localLessons.length}');
    } catch (e) {
      print('❌ 重新加载课程失败: $e');
      setState(() {
        _errorMessage = '重新加载课程失败: $e';
        _isLoading = false;
      });
    }
  }

  /// 强制重新加载课程列表（用于删除后立即更新）
  Future<void> _forceReloadAfterDelete() async {
    try {
      print('🔄 强制重新加载课程列表...');
      
      // 清除所有缓存
      await LessonManagerService.instance.refreshAll();
      
      // 重新加载课程
      final lessons = await LessonManagerService.instance.getLocalLessons();
      
      print('📊 重新加载前课程数量: ${_localLessons.length}');
      print('📊 重新加载后课程数量: ${lessons.length}');
      
      setState(() {
        _localLessons = lessons;
        _isLoading = false;
        _errorMessage = null;
      });
      
      _sortLessons();
      
      print('✅ 强制重新加载完成，当前课程数量: ${_localLessons.length}');
      
      // 打印课程列表详情用于调试
      if (_localLessons.isNotEmpty) {
        print('📋 当前课程列表: ${_localLessons.map((l) => '第${l.lesson}课: ${l.title}').join(', ')}');
      } else {
        print('📋 当前课程列表为空');
      }
    } catch (e) {
      print('❌ 强制重新加载失败: $e');
      setState(() {
        _errorMessage = '重新加载失败: $e';
        _isLoading = false;
      });
    }
  }

  /// 清除缓存并重新加载
  Future<void> _clearAllCacheAndReload() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // 显示清除缓存提示
      if (mounted) {
        AppSnackBar.showWarning(
          context,
          '🗑️ 正在清除缓存并重新加载...',
          duration: const Duration(seconds: 2),
        );
      }

      // 清除所有缓存
      await _clearAllCache();
      
      // 重新加载课程
      await _loadLocalLessons();
      
      if (mounted) {
        AppSnackBar.showSuccess(
          context,
          '✅ 缓存已清除，重新加载了 ${_localLessons.length} 个课程',
          duration: const Duration(seconds: 3),
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showError(
          context,
          '❌ 清除缓存失败: $e',
          duration: const Duration(seconds: 3),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // 排序课程列表（只按编号排序）
  void _sortLessons() {
    setState(() {
      _localLessons.sort((a, b) {
        final comparison = a.lesson.compareTo(b.lesson);
        return _isAscending ? comparison : -comparison;
      });
    });
  }

  // 切换排序方向（升序/降序）
  void _toggleSortDirection() {
    setState(() {
      _isAscending = !_isAscending;
    });
    _sortLessons();
  }

  // 显示排序选项对话框（简化版）
  Future<void> _showSortDialog() async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('排序选项'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.numbers, color: Colors.blue),
              title: const Text('课程编号'),
              trailing: Icon(
                _isAscending ? Icons.arrow_upward : Icons.arrow_downward,
                color: Colors.blue,
              ),
              onTap: () {
                _toggleSortDirection();
                Navigator.pop(context);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  // 获取排序标签
  String _getSortLabel() {
    return '${_isAscending ? '↑' : '↓'} 编号';
  }

  Future<void> _importFromFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json', 'txt'],
      );

      if (result != null) {
        File file = File(result.files.single.path!);
        String contents = await file.readAsString();
        _jsonController.text = contents;
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ 文件导入成功，请检查内容后点击解析'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ 文件导入失败: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _pasteFromClipboard() async {
    try {
      ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
      if (data != null && data.text != null) {
        _jsonController.text = data.text!;
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ 剪贴板内容已粘贴，请检查后点击解析'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ 粘贴失败: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _parseAndImportLessons() async {
    if (_jsonController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('⚠️ 请先输入或导入课程数据'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // 大文本解析移动到后台 isolate，避免主线程卡顿
    final raw = _jsonController.text.trim();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 尝试解析JSON（后台）
      dynamic jsonData;
      try {
        jsonData = await compute(jsonDecode, raw);
      } catch (e) {
        // 若因为如 000 这样的前导零导致失败，则先做一次规范化再解析
        final normalizedRaw = _normalizeLessonNumbersInRawJson(raw);
        jsonData = await compute(jsonDecode, normalizedRaw);
      }
      List<Lesson> newLessons = [];

      if (jsonData is List) {
        // 如果是课程数组
        for (var item in jsonData) {
          if (item is Map<String, dynamic>) {
            newLessons.add(Lesson.fromJson(item));
          }
        }
      } else if (jsonData is Map<String, dynamic>) {
        // 如果是单个课程
        newLessons.add(Lesson.fromJson(jsonData));
      } else {
        throw Exception('不支持的数据格式');
      }

      if (newLessons.isEmpty) {
        throw Exception('没有找到有效的课程数据');
      }

      // 严格模式：保留输入课号，不自动分配；若<=0或冲突则直接报错
      try {
        final localExisting = await LessonManagerService.instance.getLocalLessons();
        final existingLessonNumbers = localExisting.map((l) => l.lesson).toSet();

        final conflicts = <int>[];
        final invalid = <int>[];

        for (final l in newLessons) {
          if (l.lesson <= 0) invalid.add(l.lesson);
          if (existingLessonNumbers.contains(l.lesson)) conflicts.add(l.lesson);
        }

        if (invalid.isNotEmpty) {
          throw Exception('无效课号(必须>0): ${invalid.join(', ')}');
        }
        if (conflicts.isNotEmpty) {
          throw Exception('课号冲突(已存在): ${conflicts.join(', ')}');
        }
      } catch (_) {
        rethrow;
      }

      // 验证课程数据
      final validationErrors = _validateLessons(newLessons);
      if (validationErrors.isNotEmpty) {
        throw Exception('数据验证失败:\n${validationErrors.join('\n')}');
      }

      setState(() {
        _isLoading = false;
      });

      // 显示预览对话框
      final confirmed = await _showPreviewDialog(newLessons);
      
      if (confirmed == true) {
        // 用户确认导入
        await _importLessons(newLessons);
      }

    } catch (e) {
      setState(() {
        _errorMessage = '解析失败: $e';
        _isLoading = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ 解析失败: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<bool?> _showPreviewDialog(List<Lesson> lessons) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('课程预览 (${lessons.length}个)'),
        content: SizedBox(
          width: double.maxFinite,
          height: 300,
          child: ListView.builder(
            itemCount: lessons.length,
            // 性能优化
            itemExtent: 60,
            cacheExtent: 300,
            addAutomaticKeepAlives: false,
            physics: const BouncingScrollPhysics(),
            itemBuilder: (context, index) {
              final lesson = lessons[index];
              return ListTile(
                leading: CircleAvatar(child: Text('${lesson.lesson}')),
                title: Text(lesson.title),
                subtitle: Text('词汇: ${lesson.vocabulary.length} | 句子: ${lesson.sentences.length} | 题目: ${lesson.questions.length}'),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('确认导入'),
          ),
        ],
      ),
    );
  }

  Future<void> _importLessons(List<Lesson> newLessons) async {
    setState(() {
      _isLoading = true;
    });

    try {
      // 导入前快照：仅看本地缓存，避免被远程/混合源干扰
      final beforeList = await LessonManagerService.instance.getLocalLessons();
      final beforeNumbers = beforeList.map((l) => l.lesson).toSet();

      // 使用 LessonManagerService 添加课程（会同步到本地缓存）
      final success = await LessonManagerService.instance.addLessons(newLessons);
      
      if (success) {
        // 只刷新本地列表，避免立刻触发远程覆盖
        final afterList = await LessonManagerService.instance.getLocalLessons();
        setState(() {
          _localLessons = afterList;
        });
        final afterNumbers = afterList.map((l) => l.lesson).toSet();

        // 实际新增的课号 = 导入后集合 - 导入前集合
        final addedNumbers = afterNumbers.difference(beforeNumbers);
        final addedLessons = afterList.where((l) => addedNumbers.contains(l.lesson)).toList();

        // 未新增（被判定为重复或被覆盖）的课号
        final requestedNumbers = newLessons.map((l) => l.lesson).toSet();
        final notAddedNumbers = requestedNumbers.difference(addedNumbers);
        
        // 显示导入结果
        String message = '✅ 成功导入 ${addedLessons.length} 个课程到本地缓存';
        if (notAddedNumbers.isNotEmpty) {
          message += '\n⚠️ 跳过重复/冲突: ${notAddedNumbers.join(', ')}';
        }
        message += '\n💡 提示：使用同步按钮可将更改上传到数据库';

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(message),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      } else {
        throw Exception('所有课程都已存在或导入失败');
      }

      // 清空输入框
      _jsonController.clear();

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ 导入失败: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteLesson(Lesson lesson) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除课程'),
        content: Text('确定要删除第${lesson.lesson}课"${lesson.title}"吗？\n\n此操作将从本地缓存中删除，使用同步按钮可同步到数据库。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('删除'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() {
        _isLoading = true;
      });

      try {
        // 使用 LessonManagerService 删除课程（会从本地缓存删除）
        final success = await LessonManagerService.instance.deleteLesson(lesson.lesson);
        
        if (success) {
          // 强制重新加载课程列表，确保UI立即更新
          await _forceReloadAfterDelete();
          
          // 增量同步删除的课程到数据库
          await _syncDeletedLessonToDatabase(lesson.lesson);
          
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('✅ 已删除第${lesson.lesson}课\n🔄 已自动同步到数据库'),
                backgroundColor: Colors.green,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        } else {
          throw Exception('删除操作失败');
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('❌ 删除失败: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } finally {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // 多选功能方法
  void _toggleMultiSelectMode() {
    setState(() {
      _isMultiSelectMode = !_isMultiSelectMode;
      if (!_isMultiSelectMode) {
        _selectedLessonIds.clear();
      }
    });
  }

  void _toggleLessonSelection(int lessonId) {
    setState(() {
      if (_selectedLessonIds.contains(lessonId)) {
        _selectedLessonIds.remove(lessonId);
      } else {
        _selectedLessonIds.add(lessonId);
      }
    });
  }

  void _selectAllLessons() {
    setState(() {
      _selectedLessonIds = _localLessons.map((lesson) => lesson.lesson).toSet();
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedLessonIds.clear();
    });
  }

  Future<void> _deleteSelectedLessons() async {
    if (_selectedLessonIds.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('批量删除课程'),
        content: Text('确定要删除选中的 ${_selectedLessonIds.length} 个课程吗？\n\n此操作将从本地缓存中删除，使用同步按钮可同步到数据库。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('删除'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() {
        _isLoading = true;
      });

      try {
        // 使用 LessonManagerService 批量删除课程（会从本地缓存删除）
        final lessonNumbersToDelete = _selectedLessonIds.toList();
        final success = await LessonManagerService.instance.deleteLessons(lessonNumbersToDelete);
        
        if (success) {
          // 强制重新加载课程列表，确保UI立即更新
          await _forceReloadAfterDelete();
          
          // 增量同步删除的课程到数据库
          await _syncDeletedLessonsToDatabase(lessonNumbersToDelete);
          
          setState(() {
            _selectedLessonIds.clear();
          });
          
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('✅ 已删除 ${lessonNumbersToDelete.length} 个课程\n🔄 已自动同步到数据库'),
                backgroundColor: Colors.green,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        } else {
          throw Exception('批量删除操作失败');
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('❌ 批量删除失败: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } finally {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _exportSelectedLessons() async {
    if (_selectedLessonIds.isEmpty) return;

    final selectedLessons = _localLessons
        .where((lesson) => _selectedLessonIds.contains(lesson.lesson))
        .toList();

    final jsonString = json.encode(selectedLessons.map((lesson) => lesson.toJson()).toList());

    await Clipboard.setData(ClipboardData(text: jsonString));

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ 已复制 ${selectedLessons.length} 个课程到剪贴板'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  // 数据库同步功能（增量同步）
  Future<void> _syncToDatabase() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // 显示同步开始提示
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('🔄 正在增量同步到数据库...'),
            backgroundColor: Colors.blue,
            duration: Duration(seconds: 2),
          ),
        );
      }

      // 获取本地和远程课程数据
      final localLessons = await LessonManagerService.instance.getLocalLessons();
      final remoteLessons = await LessonManagerService.instance.getRemoteLessons();
      
      print('📊 本地课程数量: ${localLessons.length}');
      print('📊 远程课程数量: ${remoteLessons.length}');
      
      // 计算需要同步的课程
      final syncResult = await _calculateSyncChanges(localLessons, remoteLessons);
      
      if (syncResult['hasChanges']) {
        print('🔄 发现 ${syncResult['changes']['toAdd'].length} 个新增课程，${syncResult['changes']['toUpdate'].length} 个更新课程，${syncResult['changes']['toDelete'].length} 个删除课程');
        
        // 执行增量同步
        await _performIncrementalSync(syncResult['changes']);
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ 增量同步完成\n新增: ${syncResult['changes']['toAdd'].length}, 更新: ${syncResult['changes']['toUpdate'].length}, 删除: ${syncResult['changes']['toDelete'].length}'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ 数据已是最新，无需同步'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
        }
        print('✅ 本地和远程数据一致，无需同步');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ 增量同步失败: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
      print('❌ 增量同步失败: $e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// 同步策略开关：是否删除远端多余课程（默认关闭，避免误删）
  static const bool _deleteRemoteExtras = false;

  /// 计算同步变更
  Future<Map<String, dynamic>> _calculateSyncChanges(List<Lesson> localLessons, List<Lesson> remoteLessons) async {
    final toAdd = <Lesson>[];
    final toUpdate = <Lesson>[];
    final toDelete = <Lesson>[];
    
    // 创建远程课程的映射，便于查找
    final remoteMap = <int, Lesson>{};
    for (final lesson in remoteLessons) {
      remoteMap[lesson.lesson] = lesson;
    }
    
    // 检查本地课程
    for (final localLesson in localLessons) {
      final remoteLesson = remoteMap[localLesson.lesson];
      
      if (remoteLesson == null) {
        // 本地有但远程没有，需要添加
        toAdd.add(localLesson);
      } else {
        // 比较内容是否有变化
        if (_hasLessonChanged(localLesson, remoteLesson)) {
          toUpdate.add(localLesson);
        }
        // 从映射中移除，剩下的就是需要删除的
        remoteMap.remove(localLesson.lesson);
      }
    }
    
    // 远程独有的课程是否需要删除
    if (_deleteRemoteExtras) {
      toDelete.addAll(remoteMap.values);
    }
    
    final changes = {
      'toAdd': toAdd,
      'toUpdate': toUpdate,
      'toDelete': toDelete,
    };
    
    return {
      'hasChanges': toAdd.isNotEmpty || toUpdate.isNotEmpty || toDelete.isNotEmpty,
      'changes': changes,
    };
  }

  /// 检查课程是否有变化
  bool _hasLessonChanged(Lesson local, Lesson remote) {
    if (local.title != remote.title) return true;
    if (local.content != remote.content) return true;
    if (local.vocabulary.length != remote.vocabulary.length) return true;
    if (local.sentences.length != remote.sentences.length) return true;
    if (local.questions.length != remote.questions.length) return true;
    // 深比较（稳定且相对高效）
    return jsonEncode(local.toJson()) != jsonEncode(remote.toJson());
  }

  /// 执行增量同步
  Future<void> _performIncrementalSync(Map<String, dynamic> changes) async {
    final toAdd = changes['toAdd'] as List<Lesson>;
    final toUpdate = changes['toUpdate'] as List<Lesson>;
    final toDelete = changes['toDelete'] as List<Lesson>;
    
    // 删除课程（批量）
    if (toDelete.isNotEmpty) {
      print('🗑️ 删除 ${toDelete.length} 个课程...');
      await LessonManagerService.instance
          .deleteRemoteLessons(toDelete.map((e) => e.lesson).toList());
    }
    
    // 添加/更新 —— 优先用批量 upsert
    if (toAdd.isNotEmpty || toUpdate.isNotEmpty) {
      final all = <Lesson>[]
        ..addAll(toAdd)
        ..addAll(toUpdate);
      print('🔄 批量 upsert 课程，总计 ${all.length} 个（新增 ${toAdd.length}，更新 ${toUpdate.length}）');
      await LessonManagerService.instance.upsertRemoteLessons(all);
    }
  }

  /// 同步单个删除的课程到数据库
  Future<void> _syncDeletedLessonToDatabase(int lessonNumber) async {
    try {
      print('🔄 同步删除的课程 $lessonNumber 到数据库...');
      
      final incrementalSync = IncrementalSyncService.instance;
      final syncResult = await incrementalSync.syncDeletedLessons([lessonNumber]);
      
      if (syncResult['success']) {
        print('✅ 课程 $lessonNumber 删除同步成功');
      } else {
        print('❌ 课程 $lessonNumber 删除同步失败: ${syncResult['message']}');
      }
    } catch (e) {
      print('❌ 课程 $lessonNumber 删除同步异常: $e');
    }
  }

  /// 同步批量删除的课程到数据库
  Future<void> _syncDeletedLessonsToDatabase(List<int> lessonNumbers) async {
    try {
      print('🔄 同步删除的课程 $lessonNumbers 到数据库...');
      
      final incrementalSync = IncrementalSyncService.instance;
      final syncResult = await incrementalSync.syncDeletedLessons(lessonNumbers);
      
      if (syncResult['success']) {
        final deletedCount = syncResult['deleted_count'] ?? 0;
        print('✅ 批量删除同步成功: $deletedCount 个课程');
      } else {
        print('❌ 批量删除同步失败: ${syncResult['message']}');
      }
    } catch (e) {
      print('❌ 批量删除同步异常: $e');
    }
  }

  /// 删除课程后自动同步到数据库（使用增量同步）
  Future<void> _syncToDatabaseAfterDelete() async {
    try {
      print('🔄 删除课程后增量同步到数据库...');
      
      // 使用智能增量同步，只同步变化的数据
      final incrementalSync = IncrementalSyncService.instance;
      final syncResult = await incrementalSync.smartIncrementalSync();
      
      if (syncResult['success']) {
        final changes = syncResult['changes'];
        final deletedCount = changes['deleted_lessons']?.length ?? 0;
        final addedCount = changes['added_lessons']?.length ?? 0;
        final updatedCount = changes['updated_lessons']?.length ?? 0;
        
        print('✅ 增量同步完成:');
        print('  - 删除: $deletedCount 个课程');
        print('  - 新增: $addedCount 个课程');
        print('  - 更新: $updatedCount 个课程');
      } else {
        print('❌ 增量同步失败: ${syncResult['message']}');
      }
    } catch (e) {
      print('❌ 增量同步异常: $e');
    }
  }

  /// 数据库去重操作
  Future<void> _deduplicateDatabase() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // 显示去重开始提示
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('🔄 正在执行数据库去重...'),
            backgroundColor: Colors.blue,
            duration: Duration(seconds: 2),
          ),
        );
      }

      // 执行去重操作
      final success = await LessonManagerService.instance.deduplicateRemoteDatabase();
      
      if (success) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ 数据库去重完成'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 3),
            ),
          );
        }
        print('✅ 数据库去重操作完成');
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('❌ 数据库去重失败'),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 3),
            ),
          );
        }
        print('❌ 数据库去重操作失败');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ 数据库去重异常: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
      print('❌ 数据库去重异常: $e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _syncFromDatabase() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // 从远程数据库同步到本地
      final success = await LessonManagerService.instance.syncRemoteToLocal();
      
      if (success) {
        // 重新加载本地课程列表
        await _loadLocalLessons();
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ 成功从数据库同步 ${_localLessons.length} 个课程'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      } else {
        throw Exception('同步失败，请检查网络连接和数据库配置');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ 从数据库同步失败: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _showSyncDialog() async {
    final action = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('数据库同步'),
        content: const Text('请选择同步方向：'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'from_db'),
            child: const Text('从数据库同步到本地'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, 'to_db'),
            child: const Text('上传本地到数据库'),
          ),
        ],
      ),
    );

    if (action == 'to_db') {
      await _syncToDatabase();
    } else if (action == 'from_db') {
      await _syncFromDatabase();
    }
  }

  Future<void> _navigateToLessonDetail(Lesson lesson) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LessonDetailEditorPage(lesson: lesson),
      ),
    );

    // 如果从详情页面返回，重新加载课程列表
    if (result == true || mounted) {
      await _loadLocalLessons();
    }
  }

  /// 显示课程预览
  Future<void> _showLessonPreview(Lesson lesson) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('第${lesson.lesson}课预览'),
        content: SizedBox(
          width: double.maxFinite,
          height: 400,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '标题: ${lesson.title}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text('内容: ${lesson.content}'),
                const SizedBox(height: 12),
                Text('词汇 (${lesson.vocabulary.length}个):'),
                ...lesson.vocabulary.take(3).map((vocab) => 
                  Text('• ${vocab.word}: ${vocab.meaning}')),
                if (lesson.vocabulary.length > 3)
                  Text('... 还有${lesson.vocabulary.length - 3}个词汇'),
                const SizedBox(height: 8),
                Text('句子 (${lesson.sentences.length}个):'),
                ...lesson.sentences.take(2).map((sentence) => 
                  Text('• ${sentence.text}')),
                if (lesson.sentences.length > 2)
                  Text('... 还有${lesson.sentences.length - 2}个句子'),
                const SizedBox(height: 8),
                Text('问题 (${lesson.questions.length}个):'),
                ...lesson.questions.take(2).map((question) => 
                  Text('• ${question.question}')),
                if (lesson.questions.length > 2)
                  Text('... 还有${lesson.questions.length - 2}个问题'),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _navigateToLessonDetail(lesson);
            },
            child: const Text('编辑'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          '课程编辑器',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (_isMultiSelectMode) ...[
            IconButton(
              icon: const Icon(Icons.select_all),
              onPressed: _selectAllLessons,
              tooltip: '全选',
            ),
            IconButton(
              icon: const Icon(Icons.clear),
              onPressed: _clearSelection,
              tooltip: '清除选择',
            ),
            IconButton(
              icon: const Icon(Icons.file_download),
              onPressed: _selectedLessonIds.isNotEmpty ? _exportSelectedLessons : null,
              tooltip: '导出选中',
            ),
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: _selectedLessonIds.isNotEmpty ? _deleteSelectedLessons : null,
              tooltip: '删除选中',
            ),
          ],
          IconButton(
            icon: Icon(_isMultiSelectMode ? Icons.check_box : Icons.check_box_outline_blank),
            onPressed: _toggleMultiSelectMode,
            tooltip: _isMultiSelectMode ? '退出多选' : '多选模式',
          ),
          IconButton(
            icon: const Icon(Icons.sort),
            onPressed: _isLoading ? null : _showSortDialog,
            tooltip: '排序课程',
          ),
          IconButton(
            icon: const Icon(Icons.cleaning_services),
            onPressed: _isLoading ? null : _deduplicateDatabase,
            tooltip: '数据库去重',
          ),
          IconButton(
            icon: const Icon(Icons.cloud_upload),
            onPressed: _isLoading ? null : _syncToDatabase,
            tooltip: '同步到数据库',
          ),
          IconButton(
            icon: const Icon(Icons.clear_all),
            onPressed: _isLoading ? null : _clearAllCacheAndReload,
            tooltip: '清除缓存并重新加载',
          ),
          IconButton(
            icon: const Icon(Icons.help_outline),
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('课程导入格式说明'),
                  content: const Text('支持JSON格式的课程数据\n\n格式要求：\n• 单个课程对象\n• 课程数组\n\n必需字段：lesson, title, content, vocabulary, sentences, questions'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('知道了'),
                    ),
                  ],
                ),
              );
            },
            tooltip: '导入格式说明',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadLocalLessons,
            tooltip: '刷新课程列表',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // 课程列表
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    '本地课程列表 (${_localLessons.length})',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  GestureDetector(
                                    onTap: _showSortDialog,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.blue[50],
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: Colors.blue[200]!),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.numbers,
                                            size: 16,
                                            color: Colors.blue[700],
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            _getSortLabel(),
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.blue[700],
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Icon(
                                            Icons.keyboard_arrow_down,
                                            size: 16,
                                            color: Colors.blue[700],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (!_isMultiSelectMode)
                                Row(
                                  children: [
                                    TextButton.icon(
                                      onPressed: _isLoading ? null : _syncToDatabase,
                                      icon: const Icon(Icons.cloud_upload, size: 16),
                                      label: const Text('同步到数据库'),
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                        if (_isMultiSelectMode && _selectedLessonIds.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.blue[100],
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              '已选择 ${_selectedLessonIds.length} 个',
                              style: TextStyle(
                                color: Colors.blue[800],
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    
                    SizedBox(
                      height: 400,
                      child: _isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : _localLessons.isEmpty
                          ? const Center(
                              child: Text(
                                '暂无课程数据\n请使用下方导入功能添加课程',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 16,
                                ),
                              ),
                            )
                          : ListView.builder(
                              itemCount: _localLessons.length,
                              // 性能优化
                              itemExtent: 80,
                              cacheExtent: 1000,
                              addAutomaticKeepAlives: false,
                              physics: const BouncingScrollPhysics(),
                              itemBuilder: (context, index) {
                                final lesson = _localLessons[index];
                                final isSelected = _selectedLessonIds.contains(lesson.lesson);
                                
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  color: _isMultiSelectMode && isSelected 
                                      ? Colors.blue[50] 
                                      : null,
                                  child: ListTile(
                                    leading: _isMultiSelectMode
                                        ? Checkbox(
                                            value: isSelected,
                                            onChanged: (bool? value) {
                                              _toggleLessonSelection(lesson.lesson);
                                            },
                                          )
                                        : CircleAvatar(
                                            child: Text('${lesson.lesson}'),
                                          ),
                                    title: Text(lesson.title),
                                    subtitle: Text(
                                      '词汇: ${lesson.vocabulary.length} | 句子: ${lesson.sentences.length} | 题目: ${lesson.questions.length}',
                                    ),
                                    trailing: _isMultiSelectMode
                                        ? null
                                        : IconButton(
                                            icon: const Icon(Icons.delete_outline, color: Colors.red),
                                            onPressed: () => _deleteLesson(lesson),
                                            tooltip: '删除课程',
                                          ),
                                    onTap: _isMultiSelectMode
                                        ? () => _toggleLessonSelection(lesson.lesson)
                                        : () => _navigateToLessonDetail(lesson),
                                    onLongPress: _isMultiSelectMode
                                        ? null
                                        : () => _showLessonPreview(lesson),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
            
            const SizedBox(height: 16),
            
            // 导入区域
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '导入新课程',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // 操作按钮
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _importFromFile,
                            icon: const Icon(Icons.file_upload),
                            label: const Text('导入文件'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _pasteFromClipboard,
                            icon: const Icon(Icons.content_paste),
                            label: const Text('粘贴内容'),
                          ),
                        ),
                      ],
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // JSON输入框
                    TextField(
                      controller: _jsonController,
                      maxLines: 6,
                      onChanged: (value) {
                        setState(() {}); // 更新按钮状态
                      },
                      decoration: InputDecoration(
                        hintText: '在此粘贴或输入课程JSON数据...',
                        border: const OutlineInputBorder(),
                        contentPadding: const EdgeInsets.all(12),
                        suffixIcon: _jsonController.text.trim().isNotEmpty
                            ? Icon(
                                _isValidJson(_jsonController.text) 
                                    ? Icons.check_circle 
                                    : Icons.error,
                                color: _isValidJson(_jsonController.text) 
                                    ? Colors.green 
                                    : Colors.red,
                              )
                            : null,
                        helperText: _jsonController.text.trim().isNotEmpty
                            ? (_isValidJson(_jsonController.text) 
                                ? 'JSON格式正确' 
                                : 'JSON格式错误')
                            : '支持单个课程对象或课程数组',
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // 解析按钮
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _isLoading ? null : _parseAndImportLessons,
                        icon: _isLoading 
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.analytics),
                        label: Text(_isLoading ? '解析中...' : '解析并导入'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _jsonController.text.trim().isNotEmpty 
                              ? Colors.green 
                              : Colors.grey,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                    
                    // 错误信息
                    if (_errorMessage != null)
                      Container(
                        margin: const EdgeInsets.only(top: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red[50],
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red[200]!),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline, color: Colors.red[600]),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: TextStyle(color: Colors.red[600]),
                              ),
                            ),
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
      bottomNavigationBar: _isMultiSelectMode && _selectedLessonIds.isNotEmpty
          ? Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withValues(alpha: 0.3),
                    spreadRadius: 1,
                    blurRadius: 5,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _exportSelectedLessons,
                      icon: const Icon(Icons.file_download),
                      label: Text('导出 (${_selectedLessonIds.length})'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _deleteSelectedLessons,
                      icon: const Icon(Icons.delete),
                      label: Text('删除 (${_selectedLessonIds.length})'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            )
          : null,
    );
  }
}