# AI 多课程分析功能实现

## 📋 概述

对 AI 分析助手界面进行了全面改造，支持多课程联合分析功能，优化了用户体验和内容提交流程。

**改进时间**: 2025-10-11  
**改进版本**: v0.5.5

---

## 🎯 改进目标

1. ✅ 明确界面作为"提交给 LLM 进行分析"的内容选择器
2. ✅ 移除练习题选项（不作为 AI 分析内容）
3. ✅ 支持多课程选择，可同时分析多个课程
4. ✅ 优化 UI 展示和交互体验

---

## 🔧 核心改动

### 1. **AIExportDialog 重构**

#### 参数变更
```dart
// 之前：只接受单个课程
AIExportDialog({
  required Lesson lesson,
})

// 现在：支持多课程选择
AIExportDialog({
  required List<Lesson> allLessons,  // 所有可用课程
  required Lesson currentLesson,     // 当前课程（默认选中）
})
```

#### 新增状态管理
```dart
// 课程选择相关
late Set<int> _selectedLessonNumbers;  // 选中的课程编号集合
bool _showAllLessons = false;          // 是否展开课程列表

// 内容选择（移除了练习题选项）
bool _includeVocabulary = true;
bool _includeSentences = true;
```

### 2. **全新的 UI 设计**

#### 界面结构
```
┌─────────────────────────────────┐
│ 🧠 AI 课程分析助手              │
├─────────────────────────────────┤
│ ℹ️ 选择要提交给 AI 分析的课程内容 │
│                                  │
│ 📚 选择课程 (已选 2 课)  [展开▼]│
│ ┌─────────────────────────────┐ │
│ │ Lesson 1   Lesson 3 [×]     │ │ (摘要视图)
│ └─────────────────────────────┘ │
│                                  │
│ 📝 选择内容                      │
│ ☑ 课程正文 (必选)               │
│ ☑ 重点词汇                      │
│ ☑ 重点句子                      │
│                                  │
│ 📊 提交内容统计                  │
│ 2课 | 1200字 | 45词汇 | 20句子  │
├─────────────────────────────────┤
│  [取消] [仅导出] [AI 分析]      │
└─────────────────────────────────┘
```

#### 课程选择器功能

**摘要视图**（默认）：
- 显示已选课程的 Chip 标签
- 可单击 × 删除选中的课程
- 点击"展开"按钮切换到详细列表

**详细列表视图**：
- 显示所有可用课程的 CheckboxListTile
- 标注当前课程（蓝色高亮 + "当前"标签）
- 支持单选/多选操作
- 提供快速操作按钮：
  - **全选**: 选中所有课程
  - **清空**: 清空所有选择
  - **重置**: 恢复为只选中当前课程

### 3. **多课程导出逻辑**

#### 新增方法 `_exportMultipleLessons()`
```dart
Future<String> _exportMultipleLessons() async {
  final buffer = StringBuffer();
  
  // 多课程时添加总标题和统计信息
  if (_selectedLessonNumbers.length > 1) {
    buffer.writeln('# 📚 多课程联合内容');
    buffer.writeln('## 📋 总体信息');
    // 显示课程数量、范围、总词汇数、总句子数
  }
  
  // 逐个导出每个课程，用分隔线隔开
  for (var lesson in _selectedLessons) {
    final lessonContent = await _exporter.exportLesson(
      lesson: lesson,
      includeVocabulary: _includeVocabulary,
      includeSentences: _includeSentences,
      includeQuestions: false,  // 🔥 不包含练习题
    );
    buffer.write(lessonContent);
  }
  
  return buffer.toString();
}
```

#### 文件命名优化
```dart
// 单课程: lesson-01-xxx.md
// 多课程: lessons-01-05-xxx.md
final identifier = _selectedLessonNumbers.length == 1
    ? _selectedLessons.first.lesson.toString()
    : '${_selectedLessons.first.lesson}-${_selectedLessons.last.lesson}';
```

### 4. **统计信息展示**

实时显示提交内容的统计数据：
- **课程数**: 选中的课程数量
- **正文字数**: 所有课程正文字符总数
- **词汇数**: 所有课程词汇总数（如果选中）
- **句子数**: 所有课程句子总数（如果选中）

### 5. **调用处更新**

#### LessonContent 组件
```dart
// 新增参数
class LessonContent extends StatefulWidget {
  final Lesson lesson;
  final List<Lesson> allLessons;  // 传入所有课程
}

// 调用 AI 分析时
AIExportDialog(
  allLessons: widget.allLessons,
  currentLesson: widget.lesson,
)
```

#### HomePage
```dart
LessonContent(
  lesson: defaultLessons[currentLessonIndex],
  allLessons: defaultLessons,  // 传入所有课程列表
)
```

---

## 📝 关键改进点

### ✅ 用户体验优化

1. **清晰的界面说明**: 顶部明确说明"选择要提交给 AI 分析的课程内容"
2. **智能默认选择**: 默认选中当前课程，用户可快速开始分析
3. **灵活的课程选择**: 
   - 支持单课程或多课程分析
   - 可展开/收起课程列表节省空间
   - 当前课程有明显标识
4. **实时统计反馈**: 动态显示将要提交的内容量
5. **快速操作**: 全选/清空/重置按钮提高操作效率

### ✅ 功能增强

1. **移除练习题**: 练习题不作为 AI 分析内容，专注于课程学习材料
2. **多课程联合分析**: 可以一次性分析多个相关课程，发现课程间的联系
3. **智能内容组织**: 多课程导出时自动添加总体信息和分隔符

### ✅ 代码质量

1. **无 Linter 错误**: 所有代码符合 Flutter 最佳实践
2. **清晰的方法分离**: 
   - `_buildLessonSelection()`: 课程选择 UI
   - `_buildContentSelection()`: 内容选择 UI
   - `_buildStatistics()`: 统计信息 UI
   - `_exportMultipleLessons()`: 多课程导出逻辑
3. **完善的注释**: 所有关键方法都有中文注释说明

---

## 🎨 UI 设计亮点

### 配色方案
- **信息提示**: 蓝色系（`Colors.blue[50]`, `AppColors.info`）
- **课程选择**: 蓝色系 Chips，清晰易识别
- **统计信息**: 绿色系（`Colors.green[50]`），表示就绪状态
- **当前课程标签**: 主题色高亮 + 白色"当前"标签

### 图标使用
- 📚 选择课程
- 📝 选择内容
- 📊 提交内容统计
- 🧠 AI 分析助手

### 交互反馈
- CheckboxListTile 的 `controlAffinity: ListTileControlAffinity.leading` 使选择框在左侧，符合常规习惯
- Chip 可删除，提供直观的移除操作
- 按钮禁用状态（未选课程时）

---

## 📊 使用场景

### 场景 1: 单课程深度分析
1. 打开 AI 分析助手
2. 默认选中当前课程
3. 选择需要的内容（词汇、句子）
4. 点击"AI 分析"

### 场景 2: 多课程对比分析
1. 打开 AI 分析助手
2. 点击"展开"查看所有课程
3. 勾选多个相关课程（如 Lesson 1-3）
4. 选择需要的内容
5. 查看统计信息确认
6. 点击"AI 分析"
7. AI 可以分析多个课程的共同主题、词汇关联等

### 场景 3: 批量内容导出
1. 打开 AI 分析助手
2. 点击"全选"选择所有课程
3. 选择需要导出的内容
4. 点击"仅导出"保存为 Markdown 文件

---

## 🔍 技术细节

### 课程选择状态管理
```dart
// 使用 Set 存储选中的课程编号，保证唯一性
Set<int> _selectedLessonNumbers = {currentLesson.lesson};

// 根据编号获取课程对象列表
List<Lesson> get _selectedLessons {
  return widget.allLessons
      .where((lesson) => _selectedLessonNumbers.contains(lesson.lesson))
      .toList()
    ..sort((a, b) => a.lesson.compareTo(b.lesson));
}
```

### 动态统计计算
```dart
int get _totalWords {
  return _selectedLessons.fold(0, (sum, lesson) => sum + lesson.content.length);
}

int get _totalVocabulary {
  return _selectedLessons.fold(0, (sum, lesson) => sum + lesson.vocabulary.length);
}
```

### 多课程内容组织
```dart
// Markdown 格式输出
# 📚 多课程联合内容

## 📋 总体信息
| 属性 | 值 |
|------|------|
| 课程数量 | 3 课 |
| 课程范围 | Lesson 1 - 3 |

---

# Lesson 1 - xxx
[课程1内容]

---

# Lesson 2 - xxx
[课程2内容]

---

# Lesson 3 - xxx
[课程3内容]
```

---

## ✅ 测试要点

1. **单课程选择**: 默认选中当前课程，功能正常
2. **多课程选择**: 可选择多个课程，统计信息准确
3. **全选/清空/重置**: 快速操作按钮功能正常
4. **展开/收起**: 课程列表可展开收起
5. **内容选择**: 词汇、句子可选，正文必选
6. **导出功能**: 单课程和多课程导出格式正确
7. **AI 分析**: 多课程分析提示词包含所有课程信息
8. **空选择保护**: 未选择课程时按钮禁用

---

## 📦 涉及文件

### 修改的文件
1. `lib/presentation/widgets/ai/ai_export_dialog.dart`
   - 重构类参数和状态管理
   - 新增多课程 UI 组件
   - 实现多课程导出逻辑

2. `lib/presentation/widgets/lesson/lesson_content_widget.dart`
   - 新增 `allLessons` 参数
   - 更新 `_showAIAnalysis()` 调用

3. `lib/presentation/pages/home_page.dart`
   - 传入 `defaultLessons` 到 `LessonContent`

### 新增的文档
- `AI_EXPORT_MULTI_LESSON_FEATURE.md` (本文档)

---

## 🚀 后续优化建议

1. **课程分组**: 可以添加课程分组功能（如按难度、主题）
2. **收藏夹**: 用户可以保存常用的课程组合
3. **预设分析模板**: 提供不同的分析角度（语法、词汇、主题等）
4. **导出格式**: 支持更多格式（PDF、HTML等）
5. **分析历史**: 保存历史分析记录，方便查看

---

## 📖 相关文档

- [AI 全文分析流程详解](./GEMINI_FULL_TEXT_ANALYSIS_GUIDE.md)
- [Gemini 集成指南](./GEMINI_INTEGRATION_GUIDE.md)
- [代码审查报告](./CODE_REVIEW_REPORT.md)

---

**✨ 本次改进显著提升了 AI 分析功能的灵活性和用户体验，使用户能够更高效地利用 AI 进行课程学习和内容分析。**

