# 日志迁移指南

## 📋 概述

本文档说明如何将项目中的 `print()` 语句迁移到统一的日志框架 `AppLogger`。

---

## 🎯 迁移目标

- 将 684 个 print 语句替换为结构化日志
- 提高日志的可读性和可维护性
- 在生产环境自动禁用调试日志
- 添加日志分类和级别

---

## 📚 AppLogger 使用指南

### 基本用法

```dart
import 'package:flutter_english_learning/core/utils/app_logger.dart';

// 调试信息（仅开发环境）
AppLogger.d('开始加载课程列表');

// 普通信息
AppLogger.i('成功加载 ${lessons.length} 个课程');

// 警告
AppLogger.w('Supabase配置无效，将使用本地存储模式');

// 错误
AppLogger.e('加载课程失败', error, stackTrace);
```

### 专用日志方法

```dart
// 网络请求
AppLogger.network('请求课程数据', url: apiUrl, statusCode: 200);

// 数据库操作
AppLogger.db('插入课程数据: ${lesson.title}');

// 同步操作
AppLogger.sync('开始同步课程到 Supabase');

// 性能监控
AppLogger.perf('课程列表加载', Duration(milliseconds: 150));

// UI 操作
AppLogger.ui('切换到第 ${index} 课');

// 临时开发调试
AppLogger.dev('临时测试数据: $testData');
```

---

## 🔄 迁移规则

### 1. 调试信息 → AppLogger.d()

**替换前:**
```dart
print('📚 开始加载课程列表...');
print('✅ 成功加载 ${lessons.length} 个课程');
```

**替换后:**
```dart
AppLogger.d('开始加载课程列表');
AppLogger.d('成功加载 ${lessons.length} 个课程');
```

### 2. 重要业务信息 → AppLogger.i()

**替换前:**
```dart
print('🚀 自动同步服务已启动');
print('✅ Supabase初始化并连接成功');
```

**替换后:**
```dart
AppLogger.i('自动同步服务已启动');
AppLogger.i('Supabase初始化并连接成功');
```

### 3. 警告信息 → AppLogger.w()

**替换前:**
```dart
print('⚠️ Supabase配置无效，将使用本地存储模式');
print('⚠️ Supabase初始化成功但连接测试失败');
```

**替换后:**
```dart
AppLogger.w('Supabase配置无效，将使用本地存储模式');
AppLogger.w('Supabase初始化成功但连接测试失败');
```

### 4. 错误信息 → AppLogger.e()

**替换前:**
```dart
print('❌ Supabase初始化失败: $e');
print('❌ 加载课程失败: $error');
```

**替换后:**
```dart
AppLogger.e('Supabase初始化失败', e);
AppLogger.e('加载课程失败', error, stackTrace);
```

### 5. 注释掉的 print → 直接删除

**替换前:**
```dart
//print('🔄 正在初始化Supabase...');
//print('URL: $url');
```

**替换后:**
```dart
// 直接删除注释掉的 print
```

---

## 🔍 批量替换步骤

### 方法一：使用 IDE 查找替换（推荐）

1. **打开查找替换** (Cmd/Ctrl + Shift + R)

2. **启用正则表达式模式**

3. **按模式替换**:

#### 替换调试信息
```regex
查找: print\('📚 (.+?)'\);
替换: AppLogger.d('$1');

查找: print\('✅ (.+?)'\);
替换: AppLogger.d('$1');

查找: print\('🔄 (.+?)'\);  
替换: AppLogger.sync('$1');
```

#### 替换错误信息
```regex
查找: print\('❌ (.+?): \$e'\);
替换: AppLogger.e('$1', e);

查找: print\('❌ (.+?): \$error'\);
替换: AppLogger.e('$1', error);
```

#### 替换警告信息
```regex
查找: print\('⚠️ (.+?)'\);
替换: AppLogger.w('$1');
```

#### 删除注释的 print
```regex
查找: //print\('.*?'\);
替换: (留空)
```

### 方法二：使用脚本批量替换

创建 `tools/migrate_logging.sh`:

```bash
#!/bin/bash

# 查找所有包含 print 的 Dart 文件
FILES=$(find lib -name "*.dart" -type f)

for file in $FILES; do
  echo "处理文件: $file"
  
  # 替换调试信息
  sed -i '' 's/print(\x27📚 \(.*\)\x27);/AppLogger.d(\x27\1\x27);/g' "$file"
  sed -i '' 's/print(\x27✅ \(.*\)\x27);/AppLogger.d(\x27\1\x27);/g' "$file"
  
  # 替换错误信息
  sed -i '' 's/print(\x27❌ \(.*\): \$e\x27);/AppLogger.e(\x27\1\x27, e);/g' "$file"
  
  # 删除注释的 print
  sed -i '' '/\/\/print(/d' "$file"
done

echo "✅ 迁移完成！"
```

---

## 📊 迁移优先级

### 高优先级（立即迁移）

1. **核心服务文件**
   - `lib/services/` 下的所有文件
   - `lib/data/repositories/` 下的所有文件
   - `lib/domain/usecases/` 下的所有文件

2. **数据管理**
   - `lib/presentation/modules/lesson_editor/services/` 下的文件
   - Supabase 相关文件

3. **main.dart**
   - 应用初始化相关的 print

### 中优先级（逐步迁移）

4. **Provider 文件**
   - `lib/providers/app_provider.dart`

5. **页面组件**
   - `lib/presentation/pages/` 下的文件

### 低优先级（可选）

6. **工具类**
   - `lib/utils/` 下的文件

7. **临时调试代码**
   - 可以保留或使用 `AppLogger.dev()`

---

## ✅ 验证清单

迁移完成后，检查以下事项：

- [ ] 所有生产代码中的 print 已替换
- [ ] 添加了 AppLogger 导入语句
- [ ] 错误日志包含了 error 和 stackTrace 参数
- [ ] 删除了注释掉的 print 语句
- [ ] 应用在开发模式下日志正常输出
- [ ] 应用在 Release 模式下调试日志不输出
- [ ] 无编译错误和警告

---

## 🧪 测试

### 开发模式测试

```bash
# 运行应用，观察日志输出
flutter run

# 应该看到彩色、带时间戳、带表情的日志输出
```

### Release 模式测试

```bash
# 构建 Release 版本
flutter build apk --release

# 确认调试日志不会输出到生产环境
```

---

## 📝 示例文件迁移

### 示例 1: lib/providers/app_provider.dart

**迁移前:**
```dart
print('加载课程失败，使用默认数据: $e');
print('加载偏好设置失败: $e');
print('保存进度到Supabase失败: $e');
```

**迁移后:**
```dart
import '../../core/utils/app_logger.dart';

// ...
AppLogger.w('加载课程失败，使用默认数据', e);
AppLogger.e('加载偏好设置失败', e);
AppLogger.e('保存进度到Supabase失败', e);
```

### 示例 2: lib/main.dart

**迁移前:**
```dart
//print('🔄 正在初始化Supabase...');
//print('✅ Supabase初始化并连接成功');
//print('⚠️ Supabase配置无效，将使用本地存储模式');
//print('❌ Supabase初始化失败: $e');
```

**迁移后:**
```dart
import 'core/utils/app_logger.dart';

// 删除注释的 print，添加实际的日志
AppLogger.sync('正在初始化Supabase');
AppLogger.i('Supabase初始化并连接成功');
AppLogger.w('Supabase配置无效，将使用本地存储模式');
AppLogger.e('Supabase初始化失败', e);
```

---

## 🎨 日志输出示例

迁移后的日志输出会更加清晰：

```
┌──────────────────────────────────────────────────────────────────────────────────────────────────────────
│ 🐛 [2025-10-09 15:30:45.123] DEBUG
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
│ 开始加载课程列表
├┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
│ #0   LessonProvider.loadLessons (package:flutter_english_learning/providers/lesson_provider.dart:74)
│ #1   LessonProvider._loadInitialData (package:flutter_english_learning/providers/lesson_provider.dart:63)
└──────────────────────────────────────────────────────────────────────────────────────────────────────────
```

---

## 🚀 快速开始

```bash
# 1. 已安装 logger 依赖 ✅
# 2. 已创建 AppLogger 工具类 ✅
# 3. 开始迁移

# 在 VS Code 中：
# - Cmd/Ctrl + Shift + F 打开全局搜索
# - 搜索: print\(
# - 按文件逐个替换

# 或使用脚本批量替换（谨慎使用）
# chmod +x tools/migrate_logging.sh
# ./tools/migrate_logging.sh
```

---

**创建时间**: 2025年10月9日  
**版本**: v0.5.2

