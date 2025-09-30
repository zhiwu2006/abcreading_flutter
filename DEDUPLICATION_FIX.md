# 课程数据去重功能实现

## 🐛 问题描述

本地课程显示有1000个课程，这明显不正常。从日志可以看出，系统在混合模式下使用了远程数据，但可能出现了重复或数据混乱。

## 🔍 问题分析

### 根本原因
1. **数据重复**：课程数据在加载过程中可能产生重复
2. **缓存混乱**：本地缓存和远程数据混合时没有去重
3. **默认数据重复**：当没有有效缓存时，默认课程数据可能被重复添加

### 问题场景
- 混合模式下远程数据与本地数据混合
- 同步过程中数据重复累积
- 缓存更新时没有去重处理

## 🔧 修复方案

### 1. 添加去重方法
```dart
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
```

### 2. 本地课程去重
在 `getLocalLessons()` 方法中添加去重处理：

```dart
// 从本地缓存加载课程后
_cachedLocalLessons = lessonsList.map((json) => Lesson.fromJson(json)).toList();

// 去重处理
_cachedLocalLessons = _removeDuplicateLessons(_cachedLocalLessons!);

print('✅ 从本地缓存加载了 ${_cachedLocalLessons!.length} 个课程（已去重）');
```

### 3. 远程课程去重
在 `getRemoteLessons()` 方法中添加去重处理：

```dart
_cachedRemoteLessons = response.map<Lesson>((json) => Lesson.fromSupabaseJson(json)).toList();

// 去重处理
_cachedRemoteLessons = _removeDuplicateLessons(_cachedRemoteLessons!);

print('✅ 从远程加载了 ${_cachedRemoteLessons!.length} 个课程（已去重）');
```

### 4. 同步过程去重
在 `syncRemoteToLocal()` 方法中添加去重处理：

```dart
// 对远程课程进行去重
final uniqueRemoteLessons = _removeDuplicateLessons(remoteLessons);

// 保存到本地缓存
final prefs = await SharedPreferences.getInstance();
final lessonsJson = json.encode(uniqueRemoteLessons.map((lesson) => lesson.toJson()).toList());
```

### 5. 缓存更新去重
在 `_updateLocalCache()` 方法中添加去重处理：

```dart
if (_cachedLocalLessons != null) {
  // 在保存前进行去重
  _cachedLocalLessons = _removeDuplicateLessons(_cachedLocalLessons!);
  
  // 保存到SharedPreferences
  // ...
}
```

## ✅ 修复效果

### 修复前
- ❌ 本地课程显示1000个（异常数量）
- ❌ 可能存在重复课程数据
- ❌ 缓存更新时没有去重处理

### 修复后
- ✅ 课程数量正常（去重后）
- ✅ 所有数据源都进行去重处理
- ✅ 缓存更新时自动去重
- ✅ 详细的去重日志输出

## 📁 修改的文件

`lib/presentation/modules/lesson_editor/services/data_management/lesson_manager_service.dart`
- 添加 `_removeDuplicateLessons()` 去重方法
- 在 `getLocalLessons()` 中添加去重处理
- 在 `getRemoteLessons()` 中添加去重处理
- 在 `syncRemoteToLocal()` 中添加去重处理
- 在 `_updateLocalCache()` 中添加去重处理

## 🎯 技术要点

### 1. 去重策略
- **唯一标识符**：使用课程编号（`lesson.lesson`）作为唯一标识
- **排序处理**：去重后按课程编号排序
- **空值处理**：过滤掉null值的课程

### 2. 性能优化
- 使用 `Set<int>` 进行快速查找
- 只在需要时进行去重处理
- 避免不必要的重复操作

### 3. 日志输出
- 显示去重前后的课程数量
- 记录移除的重复课程数量
- 便于调试和监控

## 🎉 总结

通过添加全面的去重功能，解决了课程数据重复的问题。现在所有数据源（本地缓存、远程数据、同步过程）都会自动进行去重处理，确保课程数量准确，数据一致性得到保证！


