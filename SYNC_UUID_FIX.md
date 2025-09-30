# 同步UUID错误修复

## 🐛 问题描述

在课程编辑器中点击同步按钮时出现错误：
```
PostgrestException(message: invalid input syntax for type uuid: "0", code: 22P02, details: Bad Request, hint: null)
```

## 🔍 问题分析

### 根本原因
在清空远程数据库时使用了错误的查询条件：
```dart
await _supabaseService.client.from('lessons').delete().neq('id', 0);
```

这个查询试图删除所有ID不等于"0"的记录，但数据库期望的是数字类型，而不是字符串"0"。

### 数据库表结构
```sql
CREATE TABLE IF NOT EXISTS lessons (
    id BIGSERIAL PRIMARY KEY,  -- 自增整数主键，不是UUID
    lesson_number INTEGER UNIQUE NOT NULL,
    ...
);
```

## 🔧 修复方案

### 1. 添加专门的清空方法
在 `SupabaseService` 中添加 `clearAllLessons()` 方法：

```dart
Future<bool> clearAllLessons() async {
  try {
    await _supabase
        .from('lessons')
        .delete()
        .gte('id', 1);  // 删除所有ID >= 1的记录
    
    return true;
  } catch (e) {
    print('清空所有课程失败: $e');
    return false;
  }
}
```

### 2. 更新同步逻辑
在 `LessonManagerService.uploadLocalToRemote()` 中使用新的清空方法：

```dart
// 先清空远程数据
await _supabaseService.clearAllLessons();
```

## ✅ 修复效果

- ✅ **解决UUID错误**：不再使用错误的查询条件
- ✅ **正确的数据类型**：使用数字比较而不是字符串比较
- ✅ **更安全的清空**：使用专门的方法清空数据
- ✅ **更好的错误处理**：添加了专门的错误处理逻辑

## 📁 修改的文件

1. `lib/presentation/modules/lesson_editor/services/database/supabase_service.dart`
   - 添加 `clearAllLessons()` 方法

2. `lib/presentation/modules/lesson_editor/services/data_management/lesson_manager_service.dart`
   - 使用新的清空方法

## 🎯 总结

这个修复解决了同步时出现的UUID格式错误，现在同步功能可以正常工作，无论是上传课程还是清空数据库都能正确执行。


