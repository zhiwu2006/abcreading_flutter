import '../../../../../models/lesson.dart';
import '../../../../../data/default_lessons.dart';
import '../database/supabase_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

enum LessonSource {
  local,    // 本地数据
  remote,   // 远程数据
  mixed,    // 混合模式（优先远程，回退本地）
}

class LessonManagerService {
  static final LessonManagerService _instance = LessonManagerService._internal();
  factory LessonManagerService() => _instance;
  LessonManagerService._internal();

  static LessonManagerService get instance => _instance;

  final SupabaseService _supabaseService = SupabaseService.instance;
  LessonSource _currentSource = LessonSource.mixed;
  List<Lesson>? _cachedRemoteLessons;
  List<Lesson>? _cachedLocalLessons;

  /// 获取当前数据源
  LessonSource get currentSource => _currentSource;

  /// 设置数据源
  void setSource(LessonSource source) {
    _currentSource = source;
    _clearCache();
  }

  /// 清除缓存
  void _clearCache() {
    _cachedRemoteLessons = null;
    _cachedLocalLessons = null;
  }

  /// 获取课程列表
  Future<List<Lesson>> getLessons() async {
    switch (_currentSource) {
      case LessonSource.local:
        return await getLocalLessons();
      case LessonSource.remote:
        return await getRemoteLessons();
      case LessonSource.mixed:
        return await getMixedLessons();
    }
  }

  /// 获取本地课程
  Future<List<Lesson>> getLocalLessons() async {
    if (_cachedLocalLessons != null) {
      print('📋 使用内存缓存的本地课程，共 ${_cachedLocalLessons!.length} 个');
      return _cachedLocalLessons!;
    }

    try {
      // 首先尝试从本地存储加载缓存的课程
      final prefs = await SharedPreferences.getInstance();
      final cachedLessonsJson = prefs.getString('cached_lessons');
      
      if (cachedLessonsJson != null && cachedLessonsJson.isNotEmpty) {
        final List<dynamic> lessonsList = json.decode(cachedLessonsJson);
        _cachedLocalLessons = lessonsList.map((json) => Lesson.fromJson(json)).toList();
        
        // 去重处理
        _cachedLocalLessons = _removeDuplicateLessons(_cachedLocalLessons!);
        
        print('✅ 从本地缓存加载了 ${_cachedLocalLessons!.length} 个课程（已去重）');
        
        // 验证缓存数据的有效性
        if (_cachedLocalLessons!.isNotEmpty) {
          print('📊 缓存课程示例: ${_cachedLocalLessons!.first.title}');
          return _cachedLocalLessons!;
        }
      }
    } catch (e) {
      print('⚠️ 加载本地缓存课程失败: $e');
    }

    // 如果没有有效缓存，使用默认课程
    _cachedLocalLessons = List.from(defaultLessons);
    // 对默认课程也进行去重处理
    _cachedLocalLessons = _removeDuplicateLessons(_cachedLocalLessons!);
    print('⚠️ 没有找到有效的本地缓存，使用默认课程数据，共 ${_cachedLocalLessons!.length} 个课程（已去重）');
    return _cachedLocalLessons!;
  }

  /// 获取远程课程
  Future<List<Lesson>> getRemoteLessons() async {
    if (_cachedRemoteLessons != null) {
      return _cachedRemoteLessons!;
    }

    if (!_supabaseService.isInitialized) {
      throw Exception('Supabase 未初始化，无法获取远程课程');
    }

    try {
      final response = await _supabaseService.client
          .from('lessons')
          .select()
          .order('lesson_number');

      if (response.isEmpty) {
        print('⚠️ 远程数据库中没有课程数据');
        return [];
      }

      _cachedRemoteLessons = response.map<Lesson>((json) => Lesson.fromSupabaseJson(json)).toList();
      
      // 去重处理
      _cachedRemoteLessons = _removeDuplicateLessons(_cachedRemoteLessons!);
      
      print('✅ 从远程加载了 ${_cachedRemoteLessons!.length} 个课程（已去重）');
      return _cachedRemoteLessons!;
    } catch (e) {
      print('❌ 获取远程课程失败: $e');
      throw Exception('获取远程课程失败: $e');
    }
  }

  /// 获取混合模式课程（优先远程，回退本地）
  Future<List<Lesson>> getMixedLessons() async {
    try {
      // 首先尝试获取远程课程
      final remoteLessons = await getRemoteLessons();
      if (remoteLessons.isNotEmpty) {
        print('✅ 混合模式：使用远程课程数据（已去重）');
        return remoteLessons;
      }
    } catch (e) {
      print('⚠️ 混合模式：远程课程获取失败，回退到本地数据: $e');
    }

    // 远程获取失败，使用本地课程
    final localLessons = await getLocalLessons();
    print('✅ 混合模式：使用本地课程数据（已去重）');
    return localLessons;
  }

  /// 将远程课程同步到本地
  Future<bool> syncRemoteToLocal() async {
    try {
      print('🔄 开始同步远程课程到本地...');
      
      // 清除远程缓存以获取最新数据
      _cachedRemoteLessons = null;
      
      final remoteLessons = await getRemoteLessons();
      if (remoteLessons.isEmpty) {
        print('⚠️ 远程没有课程数据可同步');
        return false;
      }

      // 对远程课程进行去重
      final uniqueRemoteLessons = _removeDuplicateLessons(remoteLessons);
      
      // 保存到本地缓存
      final prefs = await SharedPreferences.getInstance();
      final lessonsJson = json.encode(uniqueRemoteLessons.map((lesson) => lesson.toJson()).toList());
      await prefs.setString('cached_lessons', lessonsJson);
      await prefs.setString('last_sync_time', DateTime.now().toIso8601String());

      // 立即更新内存缓存
      _cachedLocalLessons = List.from(uniqueRemoteLessons);
      
      print('✅ 成功同步 ${uniqueRemoteLessons.length} 个课程到本地（已去重）');
      print('📝 本地缓存已更新');
      print('🔍 内存缓存课程示例: ${_cachedLocalLessons!.isNotEmpty ? _cachedLocalLessons!.first.title : "无"}');
      return true;
    } catch (e) {
      print('❌ 同步远程课程到本地失败: $e');
      return false;
    }
  }

  /// 获取远程数据库中的课程数量
  Future<int> getRemoteLessonCount() async {
    if (!_supabaseService.isInitialized) {
      print('❌ Supabase 未初始化，无法获取远程课程数量');
      return 0;
    }

    try {
      return await _supabaseService.getLessonCount();
    } catch (e) {
      print('❌ 获取远程课程数量异常: $e');
      return 0;
    }
  }

  /// 清空远程数据库
  Future<bool> clearRemoteDatabase() async {
    if (!_supabaseService.isInitialized) {
      print('❌ Supabase 未初始化，无法清空远程数据库');
      return false;
    }

    try {
      print('🗑️ 开始清空远程数据库...');
      
      final success = await _supabaseService.clearAllLessons();
      
      if (success) {
        print('✅ 远程数据库已清空');
        // 清除远程缓存
        _cachedRemoteLessons = null;
      } else {
        print('❌ 清空远程数据库失败');
      }
      
      return success;
    } catch (e) {
      print('❌ 清空远程数据库异常: $e');
      return false;
    }
  }

  /// 将本地课程上传到远程（使用普通插入，避免ON CONFLICT问题）
  Future<bool> uploadLocalToRemote() async {
    if (!_supabaseService.isInitialized) {
      print('❌ Supabase 未初始化，无法上传课程');
      return false;
    }

    try {
      print('🔄 开始上传本地课程到远程...');
      
      final localLessons = await getLocalLessons();
      
      // 如果本地有课程数据，则插入到远程
      if (localLessons.isNotEmpty) {
        // 转换为数据库格式
        final lessonsData = localLessons.map((lesson) => lesson.toSupabaseJson()).toList();
        
        // 使用普通插入操作，避免ON CONFLICT问题
        final response = await _supabaseService.client
            .from('lessons')
            .insert(lessonsData);
        
        print('✅ 成功上传 ${localLessons.length} 个课程到远程');
      } else {
        print('✅ 本地无课程数据，无需上传');
      }

      // 清除远程缓存以便重新加载
      _cachedRemoteLessons = null;
      
      return true;
    } catch (e) {
      print('❌ 上传本地课程到远程失败: $e');
      return false;
    }
  }

  /// 上传指定课程到远程数据库
  Future<bool> uploadLessonsToRemote(List<Lesson> lessons) async {
    if (!_supabaseService.isInitialized) {
      print('❌ Supabase 未初始化，无法上传课程');
      return false;
    }

    try {
      if (lessons.isEmpty) {
        print('✅ 没有课程需要上传');
        return true;
      }

      print('🔄 开始上传 ${lessons.length} 个课程到远程...');
      
      // 转换为数据库格式
      final lessonsData = lessons.map((lesson) => lesson.toSupabaseJson()).toList();
      
      // 使用普通插入操作（无唯一约束时）
      final response = await _supabaseService.client.from('lessons').insert(lessonsData);
      
      print('✅ 成功上传 ${lessons.length} 个课程到远程');
      
      // 清除远程缓存
      _cachedRemoteLessons = null;
      
      return true;
    } catch (e) {
      print('❌ 上传课程到远程失败: $e');
      return false;
    }
  }

  /// 批量 Upsert 远程课程（优先使用 onConflict: 'lesson_number'，失败则回退为存在则更新/不存在则插入）
  Future<bool> upsertRemoteLessons(List<Lesson> lessons) async {
    if (!_supabaseService.isInitialized) {
      print('❌ Supabase 未初始化，无法 upsert 课程');
      return false;
    }

    if (lessons.isEmpty) return true;

    try {
      final data = lessons.map((l) => l.toSupabaseJson()).toList();
      // 优先尝试 upsert（需要远端 lesson_number 唯一索引）
      await _supabaseService.client
          .from('lessons')
          .upsert(data, onConflict: 'lesson_number');
      _cachedRemoteLessons = null;
      print('✅ 批量 upsert ${lessons.length} 个课程成功');
      return true;
    } catch (e) {
      final errText = e.toString();
      final conflictNotSupported = errText.contains('42P10') || errText.contains('ON CONFLICT');
      print('⚠️ upsert 失败，尝试回退策略: $e');

      try {
        // 回退：查询已存在的 lesson_number
        final lessonNumbers = lessons.map((l) => l.lesson).toList();
        final existing = await _supabaseService.client
            .from('lessons')
            .select('lesson_number')
            .filter('lesson_number', 'in', lessonNumbers);

        final existingSet = <int>{};
        for (final row in (existing as List)) {
          final lessonNum = (row['lesson_number'] as num).toInt();
          existingSet.add(lessonNum);
        }

        final toUpdate = <Lesson>[];
        final toInsert = <Lesson>[];
        for (final l in lessons) {
          if (existingSet.contains(l.lesson)) {
            toUpdate.add(l);
          } else {
            toInsert.add(l);
          }
        }

        if (toInsert.isNotEmpty) {
          await _supabaseService.client.from('lessons').insert(
              toInsert.map((l) => l.toSupabaseJson()).toList());
        }

        for (final l in toUpdate) {
          await _supabaseService.client
              .from('lessons')
              .update(l.toSupabaseJson())
              .eq('lesson_number', l.lesson);
        }

        _cachedRemoteLessons = null;
        print('✅ 回退策略完成：插入 ${toInsert.length}，更新 ${toUpdate.length}');
        return true;
      } catch (fallbackErr) {
        print('❌ 回退策略失败: $fallbackErr');
        return false;
      }
    }
  }

  /// 批量删除远程课程
  Future<bool> deleteRemoteLessons(List<int> lessonNumbers) async {
    if (!_supabaseService.isInitialized) {
      print('❌ Supabase 未初始化，无法批量删除课程');
      return false;
    }
    if (lessonNumbers.isEmpty) return true;

    try {
      await _supabaseService.client
          .from('lessons')
          .delete()
          .filter('lesson_number', 'in', lessonNumbers);

      _cachedRemoteLessons = null;
      print('✅ 批量删除远程课程 ${lessonNumbers.length} 个');
      return true;
    } catch (e) {
      print('❌ 批量删除远程课程失败: $e');
      return false;
    }
  }

  /// 更新远程数据库中的课程
  Future<bool> updateRemoteLesson(Lesson lesson) async {
    if (!_supabaseService.isInitialized) {
      print('❌ Supabase 未初始化，无法更新课程');
      return false;
    }

    try {
      print('🔄 更新远程课程 ${lesson.lesson}...');
      
      // 转换为数据库格式
      final lessonData = lesson.toSupabaseJson();
      
      // 更新课程
      final response = await _supabaseService.client
          .from('lessons')
          .update(lessonData)
          .eq('lesson_number', lesson.lesson);
      
      print('✅ 成功更新远程课程 ${lesson.lesson}');
      
      // 清除远程缓存
      _cachedRemoteLessons = null;
      
      return true;
    } catch (e) {
      print('❌ 更新远程课程失败: $e');
      return false;
    }
  }

  /// 删除远程数据库中的课程
  Future<bool> deleteRemoteLesson(int lessonNumber) async {
    if (!_supabaseService.isInitialized) {
      print('❌ Supabase 未初始化，无法删除课程');
      return false;
    }

    try {
      print('🔄 删除远程课程 $lessonNumber...');
      
      // 删除课程
      final response = await _supabaseService.client
          .from('lessons')
          .delete()
          .eq('lesson_number', lessonNumber);
      
      print('✅ 成功删除远程课程 $lessonNumber');
      
      // 清除远程缓存
      _cachedRemoteLessons = null;
      
      return true;
    } catch (e) {
      print('❌ 删除远程课程失败: $e');
      return false;
    }
  }

  /// 刷新所有缓存
  Future<void> refreshAll() async {
    print('🔄 刷新所有课程缓存...');
    
    // 只清除内存缓存，保留本地存储的同步数据
    _cachedLocalLessons = null;
    _cachedRemoteLessons = null;
    
    // 预加载数据
    try {
      await getLocalLessons();
      if (_supabaseService.isInitialized) {
        await getRemoteLessons();
      }
    } catch (e) {
      print('⚠️ 刷新缓存时出现错误: $e');
    }
    
    print('✅ 课程缓存刷新完成');
  }

  /// 强制重新加载本地缓存数据
  Future<void> forceReloadLocalCache() async {
    print('🔄 强制重新加载本地缓存数据...');
    
    // 清除内存缓存
    _cachedLocalLessons = null;
    
    try {
      // 重新从 SharedPreferences 加载
      final prefs = await SharedPreferences.getInstance();
      final cachedLessonsJson = prefs.getString('cached_lessons');
      
      if (cachedLessonsJson != null && cachedLessonsJson.isNotEmpty) {
        final List<dynamic> lessonsList = json.decode(cachedLessonsJson);
        _cachedLocalLessons = lessonsList.map((json) => Lesson.fromJson(json)).toList();
        
        // 去重处理
        _cachedLocalLessons = _removeDuplicateLessons(_cachedLocalLessons!);
        
        print('✅ 强制重新加载了 ${_cachedLocalLessons!.length} 个缓存课程（已去重）');
        
        // 打印前几个课程的标题以验证数据
        if (_cachedLocalLessons!.isNotEmpty) {
          final firstFew = _cachedLocalLessons!.take(3).map((l) => l.title).join(', ');
          print('📋 缓存课程示例: $firstFew');
        }
      } else {
        print('⚠️ SharedPreferences 中没有找到缓存数据');
      }
    } catch (e) {
      print('❌ 强制重新加载缓存失败: $e');
    }
  }

  /// 删除单个课程
  Future<bool> deleteLesson(int lessonNumber) async {
    try {
      print('🗑️ 开始删除课程 $lessonNumber...');
      
      // 从内存缓存中删除
      if (_cachedLocalLessons != null) {
        final beforeCount = _cachedLocalLessons!.length;
        _cachedLocalLessons!.removeWhere((lesson) => lesson.lesson == lessonNumber);
        final afterCount = _cachedLocalLessons!.length;
        print('📊 内存缓存: 删除前 $beforeCount 个，删除后 $afterCount 个');
      }
      
      // 从本地存储中删除
      await _updateLocalCache();
      
      // 强制清除内存缓存，确保下次加载时从 SharedPreferences 重新读取
      _cachedLocalLessons = null;
      
      print('✅ 课程 $lessonNumber 删除完成，缓存已清除');
      return true;
    } catch (e) {
      print('❌ 删除课程 $lessonNumber 失败: $e');
      return false;
    }
  }

  /// 批量删除课程
  Future<bool> deleteLessons(List<int> lessonNumbers) async {
    try {
      print('🗑️ 开始批量删除 ${lessonNumbers.length} 个课程...');
      
      // 从内存缓存中删除
      if (_cachedLocalLessons != null) {
        final beforeCount = _cachedLocalLessons!.length;
        _cachedLocalLessons!.removeWhere((lesson) => lessonNumbers.contains(lesson.lesson));
        final afterCount = _cachedLocalLessons!.length;
        print('📊 内存缓存: 删除前 $beforeCount 个，删除后 $afterCount 个');
      }
      
      // 更新本地存储
      await _updateLocalCache();
      
      // 强制清除内存缓存，确保下次加载时从 SharedPreferences 重新读取
      _cachedLocalLessons = null;
      
      print('✅ 批量删除 ${lessonNumbers.length} 个课程完成，缓存已清除');
      return true;
    } catch (e) {
      print('❌ 批量删除课程失败: $e');
      return false;
    }
  }

  /// 添加新课程
  Future<bool> addLessons(List<Lesson> newLessons) async {
    try {
      print('➕ 开始添加 ${newLessons.length} 个课程...');
      
      // 检查重复课程
      final localLessons = await getLocalLessons();
      final existingLessonNumbers = localLessons.map((l) => l.lesson).toSet();
      final lessonsToAdd = newLessons.where((lesson) => !existingLessonNumbers.contains(lesson?.lesson)).toList();
      
      if (lessonsToAdd.isEmpty) {
        print('⚠️ 所有课程都已存在，无需添加');
        return false;
      }
      
      // 添加到内存缓存
      if (_cachedLocalLessons != null) {
        _cachedLocalLessons!.addAll(lessonsToAdd);
        _cachedLocalLessons!.sort((a, b) => (a?.lesson ?? 0).compareTo(b?.lesson ?? 0));
      }
      
      // 更新本地存储
      await _updateLocalCache();
      
      print('✅ 成功添加 ${lessonsToAdd.length} 个课程');
      return true;
    } catch (e) {
      print('❌ 添加课程失败: $e');
      return false;
    }
  }

  /// 去重课程列表
  List<Lesson> _removeDuplicateLessons(List<Lesson> lessons) {
    if (lessons.isEmpty) return lessons;
    
    // 使用课程编号作为唯一标识符进行去重
    final seen = <int>{};
    final uniqueLessons = <Lesson>[];
    
    for (final lesson in lessons) {
      if (lesson != null && !seen.contains(lesson.lesson)) {
        seen.add(lesson.lesson);
        uniqueLessons.add(lesson);
      }
    }
    
    // 按课程编号排序
    uniqueLessons.sort((a, b) => a.lesson.compareTo(b.lesson));
    
    final removedCount = lessons.length - uniqueLessons.length;
    if (removedCount > 0) {
      print('🔄 去重完成：移除了 $removedCount 个重复课程，保留 ${uniqueLessons.length} 个唯一课程');
    }
    
    return uniqueLessons;
  }

  /// 更新本地缓存到 SharedPreferences
  Future<void> _updateLocalCache() async {
    try {
      if (_cachedLocalLessons != null) {
        // 在保存前进行去重
        _cachedLocalLessons = _removeDuplicateLessons(_cachedLocalLessons!);
        
        final prefs = await SharedPreferences.getInstance();
        final lessonsJson = json.encode(_cachedLocalLessons!.map((lesson) => lesson?.toJson()).toList());
        await prefs.setString('cached_lessons', lessonsJson);
        await prefs.setString('last_sync_time', DateTime.now().toIso8601String());
        print('💾 本地缓存已更新，共 ${_cachedLocalLessons!.length} 个课程（已去重）');
      }
    } catch (e) {
      print('❌ 更新本地缓存失败: $e');
    }
  }

  /// 获取课程统计信息
  Future<Map<String, dynamic>> getLessonStats() async {
    final stats = <String, dynamic>{};
    
    try {
      // 获取本地课程数量
      final localLessons = await getLocalLessons();
      stats['local_count'] = localLessons.length;
    } catch (e) {
      stats['local_count'] = 0;
    }

    try {
      // 获取远程课程数量
      if (_supabaseService.isInitialized) {
        final remoteLessons = await getRemoteLessons();
        stats['remote_count'] = remoteLessons.length;
      } else {
        stats['remote_count'] = 0;
      }
    } catch (e) {
      stats['remote_count'] = 0;
    }

    // 获取最后同步时间
    try {
      final prefs = await SharedPreferences.getInstance();
      stats['last_sync_time'] = prefs.getString('last_sync_time');
    } catch (e) {
      stats['last_sync_time'] = null;
    }

    // 其他状态信息
    stats['current_source'] = _currentSource.toString().split('.').last;
    stats['supabase_connected'] = _supabaseService.isInitialized;

    return stats;
  }

  /// 数据库去重 - 清理重复的课程记录
  Future<bool> deduplicateRemoteDatabase() async {
    if (!_supabaseService.isInitialized) {
      print('❌ Supabase 未初始化，无法执行去重');
      return false;
    }

    try {
      print('🔄 开始数据库去重操作...');
      
      // 1. 获取所有远程课程
      final response = await _supabaseService.client
          .from('lessons')
          .select('*')
          .order('lesson_number');
      
      if (response.isEmpty) {
        print('✅ 数据库中没有课程记录，无需去重');
        return true;
      }
      
      print('📊 发现 ${response.length} 个课程记录');
      
      // 2. 按lesson_number分组，找出重复记录
      final Map<int, List<Map<String, dynamic>>> groupedLessons = {};
      for (final lesson in response) {
        final lessonNumber = lesson['lesson_number'] as int;
        if (!groupedLessons.containsKey(lessonNumber)) {
          groupedLessons[lessonNumber] = [];
        }
        groupedLessons[lessonNumber]!.add(lesson);
      }
      
      // 3. 找出有重复的lesson_number
      final duplicateNumbers = groupedLessons.entries
          .where((entry) => entry.value.length > 1)
          .map((entry) => entry.key)
          .toList();
      
      if (duplicateNumbers.isEmpty) {
        print('✅ 没有发现重复记录，数据库已去重');
        return true;
      }
      
      print('🔍 发现 ${duplicateNumbers.length} 个重复的课程编号: $duplicateNumbers');
      
      // 4. 删除重复记录，只保留最新的
      int deletedCount = 0;
      for (final lessonNumber in duplicateNumbers) {
        final duplicates = groupedLessons[lessonNumber]!;
        
        // 按created_at排序，保留最新的
        duplicates.sort((a, b) {
          final aTime = DateTime.parse(a['created_at'] as String);
          final bTime = DateTime.parse(b['created_at'] as String);
          return bTime.compareTo(aTime); // 降序，最新的在前
        });
        
        // 删除除第一个（最新）之外的所有记录
        for (int i = 1; i < duplicates.length; i++) {
          final id = duplicates[i]['id'];
          await _supabaseService.client
              .from('lessons')
              .delete()
              .eq('id', id);
          deletedCount++;
          print('🗑️ 删除重复记录 ID: $id (课程编号: $lessonNumber)');
        }
      }
      
      print('✅ 去重完成，删除了 $deletedCount 个重复记录');
      
      // 5. 验证去重结果
      final finalResponse = await _supabaseService.client
          .from('lessons')
          .select('lesson_number')
          .order('lesson_number');
      
      final uniqueNumbers = finalResponse.map((l) => l['lesson_number'] as int).toSet();
      print('📊 去重后数据库中有 ${uniqueNumbers.length} 个唯一课程');
      
      // 清除缓存
      _cachedRemoteLessons = null;
      
      return true;
    } catch (e) {
      print('❌ 数据库去重失败: $e');
      return false;
    }
  }
}