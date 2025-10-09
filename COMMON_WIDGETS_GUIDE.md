# 通用组件使用指南

## 📅 创建日期
2025年10月9日

---

## 🎯 目标

创建通用 UI 组件，消除项目中的重复代码，提高开发效率和代码一致性。

---

## 📦 组件列表

### 1. AppSnackBar - 消息提示组件

**文件**: `lib/presentation/widgets/common/app_snackbar.dart`

**功能**: 统一的 SnackBar 样式，替换 65+ 处重复代码

#### 方法

| 方法 | 用途 | 颜色 |
|------|------|------|
| `showSuccess()` | 成功消息 | 绿色 |
| `showError()` | 错误消息 | 红色 |
| `showWarning()` | 警告消息 | 橙色 |
| `showInfo()` | 信息消息 | 蓝色 |
| `show()` | 自定义消息 | 自定义 |

#### 使用示例

```dart
import 'package:flutter_english_learning/presentation/widgets/common/common_widgets.dart';

// ❌ 旧方式 - 重复代码
ScaffoldMessenger.of(context).showSnackBar(
  SnackBar(
    content: Text('保存成功'),
    backgroundColor: Colors.green,
    duration: Duration(seconds: 3),
  ),
);

// ✅ 新方式 - 简洁优雅
AppSnackBar.showSuccess(context, '保存成功');

// 其他示例
AppSnackBar.showError(context, '网络错误');
AppSnackBar.showWarning(context, '请先选择课程');
AppSnackBar.showInfo(context, '正在同步...');
```

---

### 2. AppDialog - 对话框组件

**文件**: `lib/presentation/widgets/common/app_dialog.dart`

**功能**: 统一的对话框样式，替换 19+ 处重复代码

#### 方法

| 方法 | 用途 | 返回值 |
|------|------|--------|
| `showConfirm()` | 确认对话框 | `Future<bool?>` |
| `showInfo()` | 信息对话框 | `Future<void>` |
| `showError()` | 错误对话框 | `Future<void>` |
| `showSuccess()` | 成功对话框 | `Future<void>` |
| `showLoading()` | 加载对话框 | `void` |
| `showInput()` | 输入对话框 | `Future<String?>` |
| `showSelection()` | 选择列表对话框 | `Future<T?>` |
| `dismiss()` | 关闭对话框 | `void` |

#### 使用示例

```dart
import 'package:flutter_english_learning/presentation/widgets/common/common_widgets.dart';

// ❌ 旧方式 - 重复代码
showDialog(
  context: context,
  builder: (context) => AlertDialog(
    title: Text('确认删除'),
    content: Text('确定要删除这个课程吗？'),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: Text('取消'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, true),
        child: Text('确定'),
      ),
    ],
  ),
);

// ✅ 新方式 - 简洁优雅
final confirmed = await AppDialog.showConfirm(
  context,
  title: '确认删除',
  message: '确定要删除这个课程吗？',
  isDangerous: true,
);

if (confirmed == true) {
  // 执行删除操作
}

// 其他示例

// 显示信息
await AppDialog.showInfo(
  context,
  title: '提示',
  message: '请先完成设置',
);

// 显示错误
await AppDialog.showError(
  context,
  title: '操作失败',
  message: '网络连接超时',
);

// 显示成功
await AppDialog.showSuccess(
  context,
  title: '保存成功',
  message: '课程已保存到云端',
);

// 显示加载
AppDialog.showLoading(context, message: '正在上传...');
// ... 执行异步操作
AppDialog.dismiss(context);

// 输入对话框
final text = await AppDialog.showInput(
  context,
  title: '输入课程名称',
  hint: '请输入名称',
  initialValue: '新课程',
);

// 选择列表对话框
final selected = await AppDialog.showSelection<String>(
  context,
  title: '选择难度',
  items: ['简单', '中等', '困难'],
  itemBuilder: (item) => item,
  selectedItem: currentDifficulty,
);
```

---

### 3. AppLoading - 加载组件

**文件**: `lib/presentation/widgets/common/app_loading.dart`

**功能**: 统一的加载指示器样式

#### 方法

| 方法 | 用途 | 场景 |
|------|------|------|
| `fullScreen()` | 全屏加载 | 页面级加载 |
| `card()` | 卡片加载 | 局部区域加载 |
| `inline()` | 内联加载 | 文本旁边的小型加载 |
| `button()` | 按钮加载 | 按钮内部的加载状态 |

#### 组件

| 组件 | 用途 |
|------|------|
| `AppLoadingWrapper` | 加载状态包装器 |
| `AppEmptyState` | 空状态显示 |
| `AppErrorState` | 错误状态显示 |

#### 使用示例

```dart
import 'package:flutter_english_learning/presentation/widgets/common/common_widgets.dart';

// ❌ 旧方式 - 重复代码
if (_isLoading) {
  return Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        CircularProgressIndicator(),
        SizedBox(height: 16),
        Text('加载中...'),
      ],
    ),
  );
}

// ✅ 新方式 - 简洁优雅
if (_isLoading) {
  return AppLoading.fullScreen(message: '加载中...');
}

// 其他示例

// 卡片加载
AppLoading.card(message: '加载课程...', height: 300)

// 内联加载
AppLoading.inline(message: '同步中')

// 按钮加载
ElevatedButton(
  onPressed: _isLoading ? null : _handleSave,
  child: _isLoading 
    ? AppLoading.button(message: '保存中...')
    : Text('保存'),
)

// 使用包装器
AppLoadingWrapper(
  isLoading: _isLoading,
  loadingMessage: '正在加载课程...',
  child: LessonListWidget(),
)

// 空状态
AppEmptyState(
  message: '暂无课程',
  icon: Icons.school,
  onRetry: _loadLessons,
  retryText: '重新加载',
)

// 错误状态
AppErrorState(
  message: '加载失败：网络错误',
  onRetry: _retry,
)
```

---

## 🎨 主题集成

所有组件都集成了统一主题系统：

✅ 使用 `AppColors` 中的颜色常量  
✅ 使用 `AppTextStyles` 中的文本样式  
✅ 遵循 Material Design 3 规范  
✅ 支持深色主题（未来）  

---

## 📊 重构收益

### 代码减少

| 类型 | 旧代码行数 | 新代码行数 | 减少 |
|------|-----------|-----------|------|
| SnackBar | 5-7 行 | 1 行 | 80% |
| Dialog | 10-20 行 | 2-5 行 | 70% |
| Loading | 8-12 行 | 1 行 | 90% |

### 统计

- **SnackBar 使用**: 65 处 → 可减少约 **300 行代码**
- **Dialog 使用**: 19 处 → 可减少约 **200 行代码**
- **Loading 使用**: 估计 30+ 处 → 可减少约 **200 行代码**

**总计**: 预计减少 **700+ 行重复代码**

---

## 🔄 迁移指南

### 步骤 1: 导入组件

```dart
import 'package:flutter_english_learning/presentation/widgets/common/common_widgets.dart';
```

### 步骤 2: 查找并替换

#### SnackBar 迁移

查找:
```regex
ScaffoldMessenger\.of\(context\)\.showSnackBar
```

替换为相应的 `AppSnackBar` 方法。

#### Dialog 迁移

查找:
```regex
showDialog\(
```

检查是否可用 `AppDialog` 替换。

### 步骤 3: 测试

每次迁移后测试功能是否正常。

---

## 🎯 优先迁移文件

### P1 - 高频文件（建议优先）

1. `lib/main.dart` - 11 处 SnackBar, 9 处 Dialog
2. `lib/presentation/modules/lesson_editor/lesson_editor_page.dart` - 26 处 SnackBar
3. `lib/presentation/pages/lesson_source_page.dart` - 7 处 SnackBar
4. `lib/presentation/pages/vocabulary_list_page.dart` - 5 处 SnackBar

### P2 - 其他文件

逐步迁移其他使用 SnackBar 和 Dialog 的文件。

---

## 💡 最佳实践

### 何时使用 SnackBar

✅ **使用场景**:
- 操作成功/失败提示
- 临时信息通知
- 不需要用户响应的消息

❌ **不使用场景**:
- 需要用户确认的操作
- 重要错误信息
- 长文本消息

### 何时使用 Dialog

✅ **使用场景**:
- 需要用户确认的操作
- 重要提示信息
- 输入或选择操作
- 阻断式提示

❌ **不使用场景**:
- 简单的成功提示
- 不重要的通知

### 何时使用 Loading

✅ **使用场景**:
- 数据加载中
- 异步操作进行中
- 需要等待的场景

❌ **不使用场景**:
- 瞬间完成的操作
- 不影响 UI 的后台任务

---

## 🔗 相关文档

- [THEME_SYSTEM_SUMMARY.md](THEME_SYSTEM_SUMMARY.md) - 主题系统总结
- [REFACTORING_PLAN_V0.5.2.md](REFACTORING_PLAN_V0.5.2.md) - 重构计划
- [Material Design 3](https://m3.material.io/)

---

## 📝 示例：完整迁移对比

### 旧代码（重复代码模式）

```dart
// 显示成功消息
ScaffoldMessenger.of(context).showSnackBar(
  SnackBar(
    content: Row(
      children: [
        Icon(Icons.check_circle, color: Colors.white),
        SizedBox(width: 8),
        Text('保存成功'),
      ],
    ),
    backgroundColor: Colors.green,
    duration: Duration(seconds: 3),
  ),
);

// 显示确认对话框
showDialog(
  context: context,
  builder: (context) => AlertDialog(
    title: Text('确认删除'),
    content: Text('确定要删除这个课程吗？此操作不可恢复。'),
    actions: [
      TextButton(
        child: Text('取消'),
        onPressed: () => Navigator.of(context).pop(false),
      ),
      TextButton(
        child: Text('确定'),
        style: TextButton.styleFrom(foregroundColor: Colors.red),
        onPressed: () => Navigator.of(context).pop(true),
      ),
    ],
  ),
).then((confirmed) {
  if (confirmed == true) {
    _deleteLesson();
  }
});

// 显示加载
setState(() => _isLoading = true);
// ... async operation
setState(() => _isLoading = false);

Widget build(BuildContext context) {
  if (_isLoading) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('加载中...'),
        ],
      ),
    );
  }
  return YourContent();
}
```

### 新代码（使用通用组件）

```dart
import 'package:flutter_english_learning/presentation/widgets/common/common_widgets.dart';

// 显示成功消息
AppSnackBar.showSuccess(context, '保存成功');

// 显示确认对话框
final confirmed = await AppDialog.showConfirm(
  context,
  title: '确认删除',
  message: '确定要删除这个课程吗？此操作不可恢复。',
  isDangerous: true,
);

if (confirmed == true) {
  _deleteLesson();
}

// 显示加载
Widget build(BuildContext context) {
  return AppLoadingWrapper(
    isLoading: _isLoading,
    loadingMessage: '加载中...',
    child: YourContent(),
  );
}
```

**代码量**: 40 行 → 15 行（减少 **62.5%**）

---

## ✅ 总结

创建了 3 个核心通用组件文件：

1. ✅ `app_snackbar.dart` - 消息提示
2. ✅ `app_dialog.dart` - 对话框
3. ✅ `app_loading.dart` - 加载指示器
4. ✅ `common_widgets.dart` - 统一导出

**收益**:
- 🎯 统一 UI 风格
- 📉 减少重复代码 700+ 行
- ⚡ 提高开发效率
- 🔧 易于维护和修改
- 🎨 完美集成主题系统

**下一步**: 逐步迁移现有代码使用这些组件

---

**创建时间**: 2025年10月9日  
**最后更新**: 2025年10月9日  
**状态**: ✅ P2-1 任务完成（组件创建完成，待迁移应用）

