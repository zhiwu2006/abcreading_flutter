# 首页抽屉菜单同步功能更新

## 🎯 功能描述

更新首页左边设置菜单的课程显示、编辑和同步选项，使其与课程编辑器使用相同的逻辑，确保数据库更新后能同步更新所有数据。

## ✨ 新增功能

### 1. 课程管理入口
- **课程编辑器**：直接跳转到课程编辑器页面
- **课程列表**：跳转到增强版课程列表页面

### 2. 数据库同步功能
- **同步到数据库**：将本地课程数据上传到数据库
- **从数据库同步**：从数据库下载最新课程数据
- **刷新数据**：强制刷新本地缓存和Provider数据

### 3. 统一同步逻辑
- 使用与课程编辑器相同的 `LessonManagerService`
- 统一的错误处理和用户反馈
- 一致的同步状态显示

## 🔧 技术实现

### 新增菜单项
```dart
// 课程编辑器
ListTile(
  leading: const Icon(Icons.edit, color: Colors.blue),
  title: const Text('课程编辑器'),
  subtitle: const Text('编辑、管理和同步课程数据'),
  onTap: () => _navigateToLessonEditor(context),
),

// 课程列表
ListTile(
  leading: const Icon(Icons.list, color: Colors.green),
  title: const Text('课程列表'),
  subtitle: const Text('查看和管理所有课程'),
  onTap: () => _navigateToLessonList(context),
),

// 同步到数据库
ListTile(
  leading: const Icon(Icons.cloud_upload, color: Colors.orange),
  title: const Text('同步到数据库'),
  subtitle: const Text('将本地课程数据上传到数据库'),
  onTap: () => _syncToDatabase(context),
),

// 从数据库同步
ListTile(
  leading: const Icon(Icons.cloud_download, color: Colors.purple),
  title: const Text('从数据库同步'),
  subtitle: const Text('从数据库下载最新课程数据'),
  onTap: () => _syncFromDatabase(context),
),
```

### 同步逻辑实现
```dart
/// 同步到数据库
Future<void> _syncToDatabase(BuildContext context) async {
  // 使用课程编辑器的同步逻辑
  final success = await LessonManagerService.instance.uploadLocalToRemote();
  
  if (success) {
    final localLessons = await LessonManagerService.instance.getLocalLessons();
    final message = localLessons.isEmpty 
      ? '✅ 已清空数据库（本地无课程数据）'
      : '✅ 成功同步 ${localLessons.length} 个课程到数据库';
    
    // 显示成功消息
  } else {
    throw Exception('同步失败，请检查网络连接和数据库配置');
  }
}

/// 从数据库同步
Future<void> _syncFromDatabase(BuildContext context) async {
  // 使用课程编辑器的同步逻辑
  final success = await LessonManagerService.instance.syncRemoteToLocal();
  
  if (success) {
    final localLessons = await LessonManagerService.instance.getLocalLessons();
    // 显示成功消息
  } else {
    throw Exception('同步失败，请检查网络连接和数据库配置');
  }
}
```

### 数据刷新逻辑
```dart
/// 刷新数据
Future<void> _refreshData(BuildContext context, LessonProvider lessonProvider) async {
  // 强制刷新课程管理器缓存
  await LessonManagerService.instance.forceReloadLocalCache();
  
  // 刷新Provider数据
  await lessonProvider.refresh();
  
  // 显示成功消息
}
```

## 🎮 使用方法

### 1. 课程管理
- 点击"课程编辑器"进入课程编辑页面
- 点击"课程列表"查看所有课程

### 2. 数据同步
- 点击"同步到数据库"上传本地数据
- 点击"从数据库同步"下载远程数据
- 点击"刷新数据"强制刷新缓存

### 3. 数据一致性
- 所有操作都使用相同的 `LessonManagerService`
- 数据库更新后自动同步到所有页面
- 统一的错误处理和用户反馈

## ✅ 功能优势

### 1. 统一的数据管理
- 所有页面使用相同的数据源
- 数据库更新后自动同步
- 一致的用户体验

### 2. 便捷的访问方式
- 从首页直接访问课程管理功能
- 无需记住复杂的导航路径
- 直观的图标和文字说明

### 3. 强大的同步功能
- 支持双向同步（上传/下载）
- 智能的缓存管理
- 详细的同步状态反馈

## 📁 修改的文件

`lib/presentation/widgets/settings_drawer.dart`
- 添加课程编辑器导入
- 更新数据管理菜单项
- 实现新的同步方法
- 添加导航功能

## 🎯 技术要点

### 1. 统一的服务调用
- 使用 `LessonManagerService.instance` 进行所有数据操作
- 确保数据一致性和同步

### 2. 用户反馈
- 同步开始时显示加载提示
- 同步成功后显示详细结果
- 同步失败时显示错误信息

### 3. 导航管理
- 操作前关闭抽屉菜单
- 使用 `MaterialPageRoute` 进行页面跳转
- 保持导航栈的整洁

## 🎉 总结

现在首页的抽屉菜单具备了完整的课程管理功能，与课程编辑器使用相同的逻辑，确保数据库更新后能同步更新所有数据。用户可以从首页直接进行课程编辑、查看和同步操作，大大提升了使用便利性！


