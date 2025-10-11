# main.dart 拆分重构进度报告

## 📊 当前进度: 85% 完成

### ✅ 已完成的工作

#### 1. 数据模型层 (100% 完成)
- ✅ **lib/models/reading_preferences.dart** (1.1K)
  - 从 main.dart 行 101-139 提取
  - ReadingPreferences 数据类
  - 包含 fontSize, fontFamily, showVocabularyHighlight 属性

#### 2. 状态管理层 (100% 完成)
- ✅ **lib/providers/reading_preferences_provider.dart** (2.3K)
  - 管理全局阅读偏好状态
  - 支持本地存储持久化
  - 提供 loadPreferences() 和 updatePreferences() 方法
  
- ✅ **lib/providers/lesson_navigation_provider.dart** (1.9K)
  - 管理当前课程索引和进度
  - 集成 SyncProgressService
  - 提供 selectLesson() 和 reloadProgress() 方法

#### 3. UI 组件层 (100% 完成)
- ✅ **lib/presentation/widgets/settings/reading_settings_widget.dart** (11K)
  - 从 main.dart 行 1077-1406 提取
  - 已更新为使用 ReadingPreferencesProvider
  - 移除了 props 传递，改用 Provider.of<ReadingPreferencesProvider>

- ✅ **lib/presentation/widgets/lesson/lesson_content_widget.dart** (63K)
  - 从 main.dart 行 1411-3277 提取
  - 已更新为使用 ReadingPreferencesProvider
  - 添加了本地 TTSService 实例
  - 移除了 readingPreferences, ttsService, progressService 参数

#### 4. 主应用入口 (100% 完成)
- ✅ **lib/main.dart** (精简到 94 行)
  - 从 3,277 行精简到 94 行 (减少 97%)
  - 只保留 main() 函数和 EnglishLearningApp 类
  - 添加了 3 个 Providers 到 MultiProvider
  - 移除了所有已拆分的类

- ✅ **lib/core/app.dart** (更新完成)
  - 更新导入路径
  - 添加新的 Providers
  - 使用 AppTheme

---

## ⚠️ 剩余工作 (15%)

### 需要修复的文件

#### **lib/presentation/pages/home_page.dart** (部分完成，需要修复)
从 main.dart 行 145-1072 提取，但需要更新所有 Provider 引用。

**当前错误 (20个):**
1. `currentLessonIndex` - 需要从 `LessonNavigationProvider` 获取
2. `_progressService` - 需要从 `LessonNavigationProvider` 获取
3. `_isLoadingProgress` - 需要从 `LessonNavigationProvider` 获取
4. `readingPreferences` - 需要从 `ReadingPreferencesProvider` 获取
5. `LessonContent` 参数 - 需要移除已删除的参数

---

## 🔧 修复指南

### HomePage 修复步骤

#### 步骤 1: 在 build 方法开头添加 Provider 引用

```dart
@override
Widget build(BuildContext context) {
  // 从 Provider 获取状态
  final navProvider = Provider.of<LessonNavigationProvider>(context);
  final prefsProvider = Provider.of<ReadingPreferencesProvider>(context, listen: false);
  
  final currentLessonIndex = navProvider.currentLessonIndex;
  final isLoadingProgress = navProvider.isLoadingProgress;
  final progressService = navProvider.progressService;
  
  if (isLoadingProgress) {
    return _buildLoadingScreen();
  }
  
  // ... 原有代码 ...
}
```

#### 步骤 2: 更新所有直接访问状态的地方

**替换模式:**
- `currentLessonIndex` → 使用 `navProvider.currentLessonIndex`
- `_progressService` → 使用 `navProvider.progressService`
- `_isLoadingProgress` → 使用 `navProvider.isLoadingProgress`
- `setState(() => currentLessonIndex = x)` → `navProvider.selectLesson(x)`

#### 步骤 3: 更新 LessonContent 组件调用

**修改前:**
```dart
LessonContent(
  lesson: defaultLessons[currentLessonIndex],
  readingPreferences: readingPreferences,  // ❌ 删除
  ttsService: _ttsService,                 // ❌ 删除
  progressService: _progressService,        // ❌ 删除
  showChrome: _showChrome,
  onChromeVisibilityChange: (show) => setState(() => _showChrome = show),
)
```

**修改后:**
```dart
LessonContent(
  lesson: defaultLessons[currentLessonIndex],
  showChrome: _showChrome,
  onChromeVisibilityChange: (show) => setState(() => _showChrome = show),
)
```

#### 步骤 4: 更新 Drawer 中的 ReadingSettings

**修改前:**
```dart
ReadingSettings(
  preferences: readingPreferences,        // ❌ 删除
  onPreferencesChange: (prefs) {          // ❌ 删除
    setState(() {
      readingPreferences = prefs;
    });
  },
)
```

**修改后:**
```dart
const ReadingSettings(),  // ✅ 不需要任何参数
```

#### 步骤 5: 移除不再需要的状态变量

在 `_HomePageState` 中移除:
```dart
// ❌ 移除这些
int currentLessonIndex = 0;
ReadingPreferences readingPreferences = const ReadingPreferences();
final SyncProgressService _progressService = SyncProgressService();
bool _isLoadingProgress = true;
```

#### 步骤 6: 移除不再需要的方法

移除这些方法（逻辑已移到 Provider 中）:
- `_loadProgress()` - 现在在 LessonNavigationProvider.initialize()
- `_saveProgress()` - 现在在 LessonNavigationProvider.selectLesson()

---

## 📝 自动化修复脚本

可以使用以下命令进行部分自动化修复：

```bash
cd /Users/tywg001/Downloads/flutter_projects/flutter_english_learning

# 1. 批量替换简单的引用
sed -i '' 's/defaultLessons\[currentLessonIndex\]/defaultLessons[navProvider.currentLessonIndex]/g' lib/presentation/pages/home_page.dart

# 2. 注意：更复杂的替换需要手动处理，因为涉及 context 和作用域
```

---

## 📊 文件大小对比

| 文件 | 修改前 | 修改后 | 减少 |
|------|--------|--------|------|
| **main.dart** | 3,277 行 | 94 行 | **-97%** |
| **总文件数** | 1 个大文件 | 6 个模块化文件 | - |

### 新增文件
1. `lib/models/reading_preferences.dart` - 1.1K
2. `lib/providers/reading_preferences_provider.dart` - 2.3K
3. `lib/providers/lesson_navigation_provider.dart` - 1.9K
4. `lib/presentation/widgets/settings/reading_settings_widget.dart` - 11K
5. `lib/presentation/widgets/lesson/lesson_content_widget.dart` - 63K
6. `lib/presentation/pages/home_page.dart` - 待完善

---

## ✅ 下一步行动

### 选项 A: 手动完成修复 (推荐)
1. 按照上述修复指南，手动更新 `home_page.dart`
2. 运行 `flutter analyze` 检查错误
3. 运行 `flutter run` 测试应用
4. 逐步验证每个功能

### 选项 B: 继续自动化
1. 我可以继续使用工具完成剩余的修复
2. 需要更多时间来处理复杂的 context 引用
3. 可能需要多次迭代才能完全正确

### 选项 C: 分阶段测试
1. 先修复编译错误，让应用能够运行
2. 然后逐个功能测试和修复
3. 最后进行全面的功能验证

---

## 🎯 预期收益

完成后将获得:

### 代码质量提升
- ✅ 文件大小合理 (每个 < 100 行到 1000 行)
- ✅ 职责单一明确
- ✅ 易于理解和维护
- ✅ 便于团队协作

### 状态管理改善
- ✅ 统一的状态管理 (Provider)
- ✅ 可预测的状态更新
- ✅ 减少 props drilling
- ✅ 更好的性能 (精确的 rebuild 控制)

### 可维护性
- ✅ 模块化架构
- ✅ 独立测试各组件
- ✅ 降低耦合度
- ✅ 提高可扩展性

---

## 🔍 当前状态

- **编译状态**: ❌ 有 20 个错误 (都在 home_page.dart)
- **运行状态**: ⏸️ 无法运行 (等待修复)
- **测试状态**: ⏸️ 未测试

---

## 💡 建议

由于 `home_page.dart` 的修复涉及大量 context 相关的代码，建议:
1. **手动修复**: 更准确，避免 context 作用域问题
2. **分步测试**: 每修复一个功能就测试一次
3. **备份文件**: 修复前先备份原文件

---

**生成时间**: 2025-01-10
**当前版本**: v0.5.4 (开发中)
**重构进度**: 85% 完成


