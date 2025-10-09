# main.dart 重构指南

## 📋 当前状态

**文件**: `lib/main.dart`  
**行数**: 3,724 行  
**类数量**: 8 个  
**状态**: 🔴 超大文件，需要拆分

---

## 🎯 重构目标

将 main.dart 从 3,724 行减少到 **< 100 行**，仅保留应用入口和基本配置。

---

## 📁 文件结构规划

### 目标结构

```
lib/
├── main.dart (< 100行 - 仅应用入口)
├── core/
│   ├── app.dart (EnglishLearningApp)
│   └── providers/
│       └── app_providers.dart (Provider 配置)
├── models/
│   └── reading_preferences.dart (ReadingPreferences) ✅ 已创建
└── presentation/
    ├── pages/
    │   └── home/
    │       ├── home_page.dart (HomePage)
    │       └── widgets/
    │           ├── home_app_bar.dart
    │           ├── home_drawer.dart
    │           └── lesson_selector.dart
    └── widgets/
        ├── reading_settings_widget.dart (ReadingSettings)
        └── lesson_content_widget.dart (LessonContent) - 已存在
```

---

## 🔄 重构步骤

### ⚠️ 重要提示

由于 main.dart 文件过大，建议采用**渐进式重构**，避免一次性大规模修改导致的风险。

### 方案 A: 手动重构（推荐 - 最安全）

#### 步骤 1: 提取 ReadingPreferences ✅ 已完成

**已创建**: `lib/models/reading_preferences.dart`

**TODO**: 更新 main.dart
```dart
// 在 main.dart 顶部添加导入
import 'models/reading_preferences.dart';

// 删除 ReadingPreferences 类定义（第 102-140 行）
```

---

#### 步骤 2: 提取 EnglishLearningApp

**创建文件**: `lib/core/app.dart`

```dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../presentation/pages/home/home_page.dart';

class EnglishLearningApp extends StatelessWidget {
  const EnglishLearningApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppProvider()),
      ],
      child: MaterialApp(
        title: '英语阅读理解学习平台',
        theme: ThemeData(
          primarySwatch: Colors.blue,
          fontFamily: 'TimesNewRoman',
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF3B82F6),
            brightness: Brightness.light,
          ),
        ),
        home: const HomePage(),
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}
```

**更新 main.dart**:
```dart
import 'core/app.dart';

// 删除 EnglishLearningApp 类定义（第 71-95 行）
```

---

#### 步骤 3: 提取 ReadingSettings

**创建文件**: `lib/presentation/widgets/reading_settings_widget.dart`

从 main.dart 复制 ReadingSettings 类（约第 1343-1673 行）

**更新 main.dart**:
```dart
import 'presentation/widgets/reading_settings_widget.dart';

// 删除 ReadingSettings 类定义
```

---

#### 步骤 4: 拆分 HomePage（最复杂）

HomePage 包含大量代码，需要分步提取：

##### 4.1 提取 Drawer

**创建文件**: `lib/presentation/pages/home/widgets/home_drawer.dart`

复制 `_buildDrawer()` 方法及相关方法，封装为独立 Widget。

##### 4.2 提取 AppBar

**创建文件**: `lib/presentation/pages/home/widgets/home_app_bar.dart`

提取 AppBar 的构建逻辑。

##### 4.3 提取 LessonSelector

**创建文件**: `lib/presentation/pages/home/widgets/lesson_selector.dart`

复制 `_buildLessonSelector()` 方法。

##### 4.4 重构 HomePage

**创建文件**: `lib/presentation/pages/home/home_page.dart`

简化后的 HomePage，引用上述提取的组件。

---

### 方案 B: 自动化脚本（风险较高）

创建脚本自动拆分文件，但由于代码复杂度高，不推荐。

---

### 方案 C: 新建并行结构（保守）

1. 创建新的文件结构
2. 逐步迁移功能
3. 测试通过后删除旧代码

**优点**: 最安全，可随时回滚  
**缺点**: 时间较长

---

## ⚠️ 注意事项

### 1. 依赖关系

提取类时注意导入依赖：
- `TTSService`
- `SyncProgressService`
- `LessonManagerService`
- `SupabaseService`
- `EnhancedDictionaryService`
- 等等

### 2. 状态管理

HomePage 使用大量本地状态，提取时需要考虑：
- 是否迁移到 Provider
- 组件间如何通信
- 状态提升或下沉

### 3. 回调函数

许多方法作为回调传递，提取时需要保持：
- 回调签名一致
- 上下文正确传递

---

## 🧪 测试策略

每完成一个步骤：

1. **编译检查**
   ```bash
   flutter analyze
   ```

2. **运行应用**
   ```bash
   flutter run
   ```

3. **功能测试**
   - 应用启动
   - 页面导航
   - 功能操作

4. **提交代码**
   ```bash
   git add .
   git commit -m "refactor: 提取 XXX 类"
   ```

---

## 📊 进度追踪

- [x] 创建 `models/reading_preferences.dart`
- [ ] 更新 main.dart 导入 ReadingPreferences
- [ ] 创建 `core/app.dart`
- [ ] 提取 EnglishLearningApp
- [ ] 提取 ReadingSettings
- [ ] 拆分 HomePage
  - [ ] 提取 HomeDrawer
  - [ ] 提取 HomeAppBar
  - [ ] 提取 LessonSelector
  - [ ] 重构 HomePage 主体
- [ ] 清理 main.dart
- [ ] 验证所有功能

---

## 🚨 风险警告

main.dart 文件过大（3,724 行），包含：
- 8 个类定义
- 大量业务逻辑
- 复杂的状态管理
- 多个 Widget 嵌套

**一次性大规模重构风险**:
- 可能引入难以调试的错误
- 破坏现有功能
- 难以回滚

**建议**:
1. 采用方案 A（手动渐进式重构）
2. 每次只提取一个类
3. 立即测试和提交
4. 发现问题及时回滚

---

## 💡 最佳实践

### 提取类的步骤

1. **复制代码** - 复制要提取的类到新文件
2. **添加导入** - 补充所需的 import 语句
3. **修复依赖** - 解决编译错误
4. **测试功能** - 确保工作正常
5. **更新原文件** - 删除旧代码，添加 import
6. **再次测试** - 验证没有破坏功能
7. **提交代码** - git commit

### 常见问题

**Q: 提取后找不到类？**  
A: 检查 import 语句路径是否正确

**Q: 编译错误太多？**  
A: 可能漏了某些依赖，检查原类使用的所有导入

**Q: 运行时错误？**  
A: 检查 Provider 是否正确注册，状态是否正确传递

---

## 🔗 相关文档

- [CODE_REVIEW_REPORT.md](CODE_REVIEW_REPORT.md) - 代码审查报告
- [REFACTORING_PLAN_V0.5.2.md](REFACTORING_PLAN_V0.5.2.md) - 总体重构计划
- [Flutter 官方架构指南](https://docs.flutter.dev/development/data-and-backend/state-mgmt)

---

## 📝 下一步

### 当前建议

鉴于 main.dart 的复杂度，建议：

**选项 1**: 暂停 main.dart 拆分，先完成其他 P1 任务
- P1-2: 重构 StatefulWidget
- P1-3: 创建统一主题系统

这两个任务相对独立，风险较低，完成后可能会让 main.dart 拆分更容易。

**选项 2**: 继续 main.dart 拆分
- 采用手动渐进式方法
- 一次只提取一个类
- 频繁测试和提交

**选项 3**: 仅做最小重构
- 只提取最简单的类（ReadingPreferences, EnglishLearningApp）
- main.dart 保持基本结构
- 主要改进在其他方面

---

**创建时间**: 2025年10月9日  
**最后更新**: 2025年10月9日

