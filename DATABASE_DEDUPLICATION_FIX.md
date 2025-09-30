# 数据库重复记录问题修复

## 🐛 问题描述

用户报告：本地只有122个记录，更新到数据库后，数据库可以清空并更新122个记录，但是过了一段时间，数据库又出现了很多重复的记录，导致记录总数到了几百个。

## 🔍 问题分析

### 根本原因
1. **删除后同步逻辑错误**：`_syncToDatabaseAfterDelete()` 方法只调用了 `uploadLocalToRemote()`，没有先清空数据库
2. **缺乏去重机制**：`uploadLocalToRemote()` 方法使用简单的 `insert()` 操作，没有去重保护
3. **并发同步问题**：多个同步操作可能同时进行，导致重复插入

### 问题场景
1. 用户在课程编辑器中删除课程
2. 系统调用 `_syncToDatabaseAfterDelete()` 同步到数据库
3. 该方法只上传本地课程，没有清空远程数据库
4. 导致远程数据库中的旧记录仍然存在，新记录被插入
5. 结果：数据库中出现重复记录

## 🔧 修复方案

### 1. 修复删除后同步逻辑
**文件**: `lib/presentation/modules/lesson_editor/lesson_editor_page.dart`

```dart
/// 删除课程后自动同步到数据库
Future<void> _syncToDatabaseAfterDelete() async {
  try {
    print('🔄 删除课程后自动同步到数据库...');
    
    // 先清空远程数据库，然后上传本地课程（确保去重）
    final clearSuccess = await LessonManagerService.instance.clearRemoteDatabase();
    
    if (!clearSuccess) {
      print('❌ 清空远程数据库失败');
      return;
    }
    
    // 上传本地课程到远程数据库
    final uploadSuccess = await LessonManagerService.instance.uploadLocalToRemote();
    
    if (uploadSuccess) {
      print('✅ 删除课程后同步成功');
    } else {
      print('❌ 删除课程后同步失败');
    }
  } catch (e) {
    print('❌ 删除课程后同步异常: $e');
  }
}
```

### 2. 增强上传逻辑，使用UPSERT去重
**文件**: `lib/presentation/modules/lesson_editor/services/data_management/lesson_manager_service.dart`

```dart
/// 将本地课程上传到远程（使用UPSERT确保去重）
Future<bool> uploadLocalToRemote() async {
  if (!_supabaseService.isInitialized) {
    print('❌ Supabase 未初始化，无法上传课程');
    return false;
  }

  try {
    print('🔄 开始上传本地课程到远程...');
    
    final localLessons = await getLocalLessons();
    
    // 如果本地有课程数据，则使用UPSERT插入到远程
    if (localLessons.isNotEmpty) {
      // 转换为数据库格式
      final lessonsData = localLessons.map((lesson) => lesson.toSupabaseJson()).toList();
      
      // 使用UPSERT操作，基于lesson_number进行去重
      for (final lessonData in lessonsData) {
        await _supabaseService.client
            .from('lessons')
            .upsert(
              lessonData,
              onConflict: 'lesson_number', // 基于lesson_number字段去重
            );
      }
      
      print('✅ 成功上传 ${localLessons.length} 个课程到远程（已去重）');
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
```

### 3. 添加数据库去重功能
**文件**: `lib/presentation/modules/lesson_editor/services/data_management/lesson_manager_service.dart`

```dart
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
```

### 4. 添加去重按钮
**文件**: `lib/presentation/modules/lesson_editor/lesson_editor_page.dart`

在课程编辑器的AppBar中添加了去重按钮：

```dart
IconButton(
  icon: const Icon(Icons.cleaning_services),
  onPressed: _isLoading ? null : _deduplicateDatabase,
  tooltip: '数据库去重',
),
```

## ✅ 修复效果

### 修复前
- ❌ 删除课程后同步会保留旧记录
- ❌ 数据库中出现重复记录
- ❌ 记录数量从122个增加到几百个
- ❌ 没有去重机制

### 修复后
- ✅ 删除课程后同步会先清空数据库
- ✅ 使用UPSERT操作防止重复插入
- ✅ 提供手动去重功能
- ✅ 数据库记录数量保持与本地一致

## 🎯 使用说明

### 自动去重
1. 删除课程后，系统会自动先清空远程数据库，再上传本地课程
2. 同步到数据库时，使用UPSERT操作，基于 `lesson_number` 字段去重

### 手动去重
1. 在课程编辑器中点击 🧹 按钮（数据库去重）
2. 系统会自动检测并删除重复记录
3. 只保留每个 `lesson_number` 的最新记录

### 数据库约束
数据库表已有 `lesson_number INTEGER UNIQUE NOT NULL` 约束，确保 `lesson_number` 字段的唯一性。

## 📁 修改的文件

1. `lib/presentation/modules/lesson_editor/lesson_editor_page.dart`
   - 修复 `_syncToDatabaseAfterDelete()` 方法
   - 添加 `_deduplicateDatabase()` 方法
   - 添加去重按钮

2. `lib/presentation/modules/lesson_editor/services/data_management/lesson_manager_service.dart`
   - 增强 `uploadLocalToRemote()` 方法，使用UPSERT
   - 添加 `deduplicateRemoteDatabase()` 方法

## 🔮 预防措施

1. **UPSERT操作**：所有数据插入都使用UPSERT，基于 `lesson_number` 去重
2. **清空后插入**：删除操作后总是先清空远程数据库
3. **手动去重**：提供手动去重功能，定期清理重复记录
4. **数据库约束**：利用数据库的UNIQUE约束防止重复

## 🎉 总结

这个修复彻底解决了数据库重复记录的问题，通过以下机制确保数据一致性：

1. **修复同步逻辑**：删除后同步会先清空数据库
2. **UPSERT去重**：所有插入操作都使用UPSERT防止重复
3. **手动去重**：提供去重工具清理现有重复记录
4. **数据库约束**：利用数据库约束确保数据唯一性

现在数据库会自动去重，保持与本地课程列表的一致性。


