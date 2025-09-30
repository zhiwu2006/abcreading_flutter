import 'package:flutter/foundation.dart';
import '../../../../../models/lesson.dart';
import '../database/supabase_service.dart';
import 'lesson_manager_service.dart';

/// 增量同步服务 - 只同步变化的数据，不进行全量清空
class IncrementalSyncService {
  static final IncrementalSyncService _instance = IncrementalSyncService._internal();
  factory IncrementalSyncService() => _instance;
  IncrementalSyncService._internal();

  static IncrementalSyncService get instance => _instance;

  final SupabaseService _supabaseService = SupabaseService.instance;
  final LessonManagerService _lessonManager = LessonManagerService.instance;

  /// 同步删除的课程到远程数据库（优化版本）
  Future<Map<String, dynamic>> syncDeletedLessons(List<int> deletedLessonNumbers) async {
    final result = <String, dynamic>{
      'success': false,
      'message': '',
      'deleted_count': 0,
    };

    if (deletedLessonNumbers.isEmpty) {
      result['message'] = '没有课程需要删除';
      result['success'] = true;
      return result;
    }

    try {
      print('🔄 开始增量同步删除的课程: $deletedLessonNumbers');

      // 检查 Supabase 连接
      if (!_supabaseService.isInitialized) {
        result['message'] = 'Supabase 服务未初始化';
        return result;
      }

      // 性能优化：如果删除的课程数量较少，使用批量删除
      if (deletedLessonNumbers.length <= 5) {
        return await _deleteLessonsIndividually(deletedLessonNumbers);
      } else {
        return await _deleteLessonsInBatches(deletedLessonNumbers);
      }

    } catch (e) {
      result['message'] = '增量同步删除失败: $e';
      print('❌ 增量同步删除异常: $e');
    }

    return result;
  }

  /// 逐个删除课程（适用于少量课程）
  Future<Map<String, dynamic>> _deleteLessonsIndividually(List<int> lessonNumbers) async {
    final result = <String, dynamic>{
      'success': false,
      'message': '',
      'deleted_count': 0,
    };

    int successCount = 0;
    int failedCount = 0;
    final List<String> errors = [];

    for (final lessonNumber in lessonNumbers) {
      try {
        final deleteSuccess = await _supabaseService.deleteLesson(lessonNumber);
        if (deleteSuccess) {
          successCount++;
          print('✅ 已从远程删除课程 $lessonNumber');
        } else {
          failedCount++;
          errors.add('删除课程 $lessonNumber 失败');
          print('❌ 删除课程 $lessonNumber 失败');
        }
      } catch (e) {
        failedCount++;
        errors.add('删除课程 $lessonNumber 异常: $e');
        print('❌ 删除课程 $lessonNumber 异常: $e');
      }
    }

    result['success'] = failedCount == 0;
    result['deleted_count'] = successCount;
    result['failed_count'] = failedCount;
    result['errors'] = errors;

    if (result['success']) {
      result['message'] = '成功删除 $successCount 个课程';
      print('✅ 增量同步删除完成: $successCount 个课程');
    } else {
      result['message'] = '部分删除失败: 成功 $successCount 个，失败 $failedCount 个';
      print('⚠️ 增量同步删除部分失败: 成功 $successCount 个，失败 $failedCount 个');
    }

    return result;
  }

  /// 批量删除课程（适用于大量课程）
  Future<Map<String, dynamic>> _deleteLessonsInBatches(List<int> lessonNumbers) async {
    final result = <String, dynamic>{
      'success': false,
      'message': '',
      'deleted_count': 0,
    };

    const batchSize = 10; // 每批处理10个课程
    int totalSuccessCount = 0;
    int totalFailedCount = 0;
    final List<String> allErrors = [];

    // 分批处理
    for (int i = 0; i < lessonNumbers.length; i += batchSize) {
      final batch = lessonNumbers.skip(i).take(batchSize).toList();
      print('🔄 处理第 ${(i ~/ batchSize) + 1} 批，共 ${batch.length} 个课程');

      int successCount = 0;
      int failedCount = 0;

      for (final lessonNumber in batch) {
        try {
          final deleteSuccess = await _supabaseService.deleteLesson(lessonNumber);
          if (deleteSuccess) {
            successCount++;
          } else {
            failedCount++;
            allErrors.add('删除课程 $lessonNumber 失败');
          }
        } catch (e) {
          failedCount++;
          allErrors.add('删除课程 $lessonNumber 异常: $e');
        }
      }

      totalSuccessCount += successCount;
      totalFailedCount += failedCount;

      print('✅ 第 ${(i ~/ batchSize) + 1} 批完成: 成功 $successCount 个，失败 $failedCount 个');

      // 批次间稍作延迟，避免过于频繁的请求
      if (i + batchSize < lessonNumbers.length) {
        await Future.delayed(const Duration(milliseconds: 100));
      }
    }

    result['success'] = totalFailedCount == 0;
    result['deleted_count'] = totalSuccessCount;
    result['failed_count'] = totalFailedCount;
    result['errors'] = allErrors;

    if (result['success']) {
      result['message'] = '成功删除 $totalSuccessCount 个课程';
      print('✅ 批量增量同步删除完成: $totalSuccessCount 个课程');
    } else {
      result['message'] = '部分删除失败: 成功 $totalSuccessCount 个，失败 $totalFailedCount 个';
      print('⚠️ 批量增量同步删除部分失败: 成功 $totalSuccessCount 个，失败 $totalFailedCount 个');
    }

    return result;
  }

  /// 同步新增的课程到远程数据库
  Future<Map<String, dynamic>> syncAddedLessons(List<Lesson> addedLessons) async {
    final result = <String, dynamic>{
      'success': false,
      'message': '',
      'added_count': 0,
    };

    if (addedLessons.isEmpty) {
      result['message'] = '没有课程需要添加';
      result['success'] = true;
      return result;
    }

    try {
      print('🔄 开始增量同步新增的课程: ${addedLessons.length} 个');

      // 检查 Supabase 连接
      if (!_supabaseService.isInitialized) {
        result['message'] = 'Supabase 服务未初始化';
        return result;
      }

      // 批量插入课程
      final insertSuccess = await _supabaseService.insertLessons(addedLessons);
      
      if (insertSuccess) {
        result['success'] = true;
        result['added_count'] = addedLessons.length;
        result['message'] = '成功添加 ${addedLessons.length} 个课程';
        print('✅ 增量同步新增完成: ${addedLessons.length} 个课程');
      } else {
        result['message'] = '添加课程失败';
        print('❌ 增量同步新增失败');
      }

    } catch (e) {
      result['message'] = '增量同步新增失败: $e';
      print('❌ 增量同步新增异常: $e');
    }

    return result;
  }

  /// 同步更新的课程到远程数据库
  Future<Map<String, dynamic>> syncUpdatedLessons(List<Lesson> updatedLessons) async {
    final result = <String, dynamic>{
      'success': false,
      'message': '',
      'updated_count': 0,
    };

    if (updatedLessons.isEmpty) {
      result['message'] = '没有课程需要更新';
      result['success'] = true;
      return result;
    }

    try {
      print('🔄 开始增量同步更新的课程: ${updatedLessons.length} 个');

      // 检查 Supabase 连接
      if (!_supabaseService.isInitialized) {
        result['message'] = 'Supabase 服务未初始化';
        return result;
      }

      int successCount = 0;
      int failedCount = 0;
      final List<String> errors = [];

      // 逐个更新课程
      for (final lesson in updatedLessons) {
        try {
          final updateSuccess = await _supabaseService.updateLesson(lesson);
          if (updateSuccess) {
            successCount++;
            print('✅ 已更新课程 ${lesson.lesson}');
          } else {
            failedCount++;
            errors.add('更新课程 ${lesson.lesson} 失败');
            print('❌ 更新课程 ${lesson.lesson} 失败');
          }
        } catch (e) {
          failedCount++;
          errors.add('更新课程 ${lesson.lesson} 异常: $e');
          print('❌ 更新课程 ${lesson.lesson} 异常: $e');
        }
      }

      result['success'] = failedCount == 0;
      result['updated_count'] = successCount;
      result['failed_count'] = failedCount;
      result['errors'] = errors;

      if (result['success']) {
        result['message'] = '成功更新 $successCount 个课程';
        print('✅ 增量同步更新完成: $successCount 个课程');
      } else {
        result['message'] = '部分更新失败: 成功 $successCount 个，失败 $failedCount 个';
        print('⚠️ 增量同步更新部分失败: 成功 $successCount 个，失败 $failedCount 个');
      }

    } catch (e) {
      result['message'] = '增量同步更新失败: $e';
      print('❌ 增量同步更新异常: $e');
    }

    return result;
  }

  /// 智能增量同步 - 自动检测变化并同步
  Future<Map<String, dynamic>> smartIncrementalSync() async {
    final result = <String, dynamic>{
      'success': false,
      'message': '',
      'changes': <String, dynamic>{},
    };

    try {
      print('🧠 开始智能增量同步...');

      // 检查 Supabase 连接
      if (!_supabaseService.isInitialized) {
        result['message'] = 'Supabase 服务未初始化';
        return result;
      }

      // 获取本地和远程数据
      final localLessons = await _lessonManager.getLocalLessons();
      final remoteLessons = await _lessonManager.getRemoteLessons();

      // 比较数据差异
      final differences = _compareLessons(localLessons, remoteLessons);
      result['changes'] = differences;

      if (differences['has_changes'] == false) {
        result['success'] = true;
        result['message'] = '数据已是最新，无需同步';
        print('✅ 数据已是最新，无需同步');
        return result;
      }

      // 执行增量同步
      final syncResults = <String, dynamic>{};

      // 同步删除的课程
      if (differences['deleted_lessons'].isNotEmpty) {
        final deleteResult = await syncDeletedLessons(differences['deleted_lessons']);
        syncResults['deleted'] = deleteResult;
      }

      // 同步新增的课程
      if (differences['added_lessons'].isNotEmpty) {
        final addResult = await syncAddedLessons(differences['added_lessons']);
        syncResults['added'] = addResult;
      }

      // 同步更新的课程
      if (differences['updated_lessons'].isNotEmpty) {
        final updateResult = await syncUpdatedLessons(differences['updated_lessons']);
        syncResults['updated'] = updateResult;
      }

      result['sync_results'] = syncResults;
      result['success'] = true;
      result['message'] = '智能增量同步完成';

      print('✅ 智能增量同步完成');

    } catch (e) {
      result['message'] = '智能增量同步失败: $e';
      print('❌ 智能增量同步异常: $e');
    }

    return result;
  }

  /// 比较本地和远程课程数据，找出差异
  Map<String, dynamic> _compareLessons(List<Lesson> localLessons, List<Lesson> remoteLessons) {
    final result = <String, dynamic>{
      'has_changes': false,
      'deleted_lessons': <int>[],
      'added_lessons': <Lesson>[],
      'updated_lessons': <Lesson>[],
    };

    // 创建远程课程的映射，以课程编号为键
    final remoteMap = <int, Lesson>{};
    for (final lesson in remoteLessons) {
      remoteMap[lesson.lesson] = lesson;
    }

    // 创建本地课程的映射，以课程编号为键
    final localMap = <int, Lesson>{};
    for (final lesson in localLessons) {
      localMap[lesson.lesson] = lesson;
    }

    // 找出删除的课程（远程有但本地没有）
    for (final lessonNumber in remoteMap.keys) {
      if (!localMap.containsKey(lessonNumber)) {
        result['deleted_lessons'].add(lessonNumber);
      }
    }

    // 找出新增和更新的课程
    for (final lesson in localLessons) {
      if (!remoteMap.containsKey(lesson.lesson)) {
        // 新增的课程
        result['added_lessons'].add(lesson);
      } else {
        // 检查是否有更新
        final remoteLesson = remoteMap[lesson.lesson]!;
        if (_isLessonChanged(lesson, remoteLesson)) {
          result['updated_lessons'].add(lesson);
        }
      }
    }

    // 判断是否有变化
    result['has_changes'] = result['deleted_lessons'].isNotEmpty ||
                           result['added_lessons'].isNotEmpty ||
                           result['updated_lessons'].isNotEmpty;

    print('📊 数据差异分析:');
    print('  - 删除: ${result['deleted_lessons'].length} 个');
    print('  - 新增: ${result['added_lessons'].length} 个');
    print('  - 更新: ${result['updated_lessons'].length} 个');

    return result;
  }

  /// 比较两个课程是否有变化
  bool _isLessonChanged(Lesson local, Lesson remote) {
    return local.title != remote.title ||
           local.content != remote.content ||
           local.vocabulary.length != remote.vocabulary.length ||
           local.sentences.length != remote.sentences.length ||
           local.questions.length != remote.questions.length;
  }
}
