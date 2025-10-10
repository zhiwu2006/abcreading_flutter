# 🤖 Gemini 内容导出功能规划

**功能**: 将学习内容导出为 Markdown 文件，供 Gemini AI 阅读和分析  
**优先级**: ⭐⭐⭐⭐⭐ (P0 - 基础功能)  
**工作量**: 2-3 天  

---

## 🎯 功能目标

### 核心价值
让 Gemini AI 能够深入理解用户的学习内容和进度，从而提供：
1. 更精准的课程推荐
2. 更个性化的学习计划
3. 更有针对性的练习题
4. 更深入的内容分析

### 使用场景

#### 场景 1: 学习内容分析
```
用户完成 Lesson 5 后
→ 导出 Lesson 5 内容为 MD
→ 发送给 Gemini
→ Gemini 分析: "这一课重点是现在完成时，建议下一步学习..."
```

#### 场景 2: 个性化练习生成
```
用户学习进度: Lesson 1-10
→ 导出所有已学词汇为 MD
→ 发送给 Gemini
→ Gemini 基于这些词汇生成练习题
```

#### 场景 3: 学习报告生成
```
用户本周学习数据
→ 导出学习记录为 MD
→ 发送给 Gemini
→ Gemini 生成详细学习报告
```

---

## 📋 功能设计

### 1. 导出内容类型

#### 1.1 课程内容导出
```markdown
# Lesson 5: Present Perfect Tense

## 课程信息
- 标题: Present Perfect Tense
- 难度: Intermediate
- 类型: Grammar
- 词汇数: 25
- 句子数: 15
- 问题数: 10

## 课程正文
[课程内容全文...]

## 重点词汇
1. **accomplish** /əˈkʌmplɪʃ/
   - 词性: verb
   - 释义: to succeed in doing or completing something
   - 例句: She has accomplished a lot in her career.

2. **achieve** /əˈtʃiːv/
   ...

## 重点句子
1. I have been to Paris three times.
   - 类型: Present Perfect
   - 重点: 经历的表达
   
## 练习题
1. [Multiple Choice] Which sentence uses present perfect correctly?
   A) I have saw him yesterday.
   B) I have seen him yesterday.
   C) I saw him yesterday.
   D) I have been seeing him yesterday.
   
   Answer: C
```

#### 1.2 用户学习进度导出
```markdown
# 学习进度报告

## 基本信息
- 用户ID: user_123
- 学习开始: 2025-01-01
- 当前进度: Lesson 15/50
- 总学习时长: 25 小时

## 课程完成情况
- ✅ Lesson 1-14 (已完成)
- 🔄 Lesson 15 (进行中)
- ⏳ Lesson 16-50 (未开始)

## 掌握情况
### 词汇掌握
- 总词汇: 350 个
- 已掌握: 280 个 (80%)
- 待复习: 70 个 (20%)

### 测试成绩
- Lesson 1-5: 平均 85 分
- Lesson 6-10: 平均 78 分
- Lesson 11-14: 平均 82 分

### 错题统计
- 时态错误: 23 次
- 介词搭配: 15 次
- 词汇理解: 12 次
```

#### 1.3 词汇表导出
```markdown
# 已学词汇表

## 统计信息
- 总词汇: 350 个
- 已掌握: 280 个
- 待复习: 70 个
- 难词: 45 个

## A
1. **accomplish** /əˈkʌmplɪʃ/ (verb)
   - 释义: 完成、实现
   - 来源: Lesson 5
   - 掌握度: ✅ 已掌握
   - 最后复习: 2025-01-08

2. **achieve** /əˈtʃiːv/ (verb)
   - 释义: 达到、获得
   - 来源: Lesson 3
   - 掌握度: ⚠️ 需复习
   - 最后复习: 2024-12-25

## B
...
```

#### 1.4 错题本导出
```markdown
# 错题本

## 统计
- 总错题: 50 道
- 语法错误: 23 道 (46%)
- 词汇错误: 12 道 (24%)
- 理解错误: 15 道 (30%)

## 语法错误 (23 道)

### 时态错误 (15 道)

#### 错题 1
**题目**: I _____ to Paris three times.
- A) go
- B) went
- C) have been
- D) had been

**我的答案**: B (错误)
**正确答案**: C
**知识点**: 现在完成时 - 经历表达
**错误原因**: 混淆了过去时和现在完成时
**首次错误**: 2025-01-05
**重复错误**: 2 次

#### 错题 2
...

## 词汇错误 (12 道)
...
```

#### 1.5 学习会话导出
```markdown
# 学习会话记录 - Lesson 15

## 会话信息
- 课程: Lesson 15
- 日期: 2025-01-09
- 时长: 45 分钟

## 查询记录

### 单词查询 (8 次)

1. **elaborate** (14:23)
   - 上下文: "The scientist provided an elaborate explanation."
   - AI 解释: [详细释义...]
   - 是否收藏: ✅

2. **implement** (14:35)
   - 上下文: "They plan to implement the new policy."
   - AI 解释: [详细释义...]
   - 是否收藏: ✅

### 句子分析 (3 次)

1. **"Despite having studied for hours, she still felt unprepared."** (14:50)
   - AI 分析: [句子结构分析...]
   - 语法点: despite + having done

### AI 对话 (2 次)

1. **场景: 询问语法** (15:10)
   - 用户: "What's the difference between 'despite' and 'in spite of'?"
   - AI: [AI回答...]
```

---

## 🏗️ 技术实现

### 核心类设计

```dart
/// lib/services/ai/ai_content_exporter.dart

class AIContentExporter {
  /// 导出单个课程内容
  Future<String> exportLesson({
    required Lesson lesson,
    bool includeVocabulary = true,
    bool includeSentences = true,
    bool includeQuestions = true,
  });
  
  /// 导出用户学习进度
  Future<String> exportLearningProgress({
    required LearningProgress progress,
    required List<TestResult> testResults,
    required List<Mistake> mistakes,
  });
  
  /// 导出词汇表
  Future<String> exportVocabulary({
    required List<Vocabulary> vocabularyList,
    String? sourceLesson,
    bool includeStatus = true,
  });
  
  /// 导出错题本
  Future<String> exportMistakes({
    required List<Mistake> mistakes,
    bool groupByType = true,
    bool includeAnalysis = true,
  });
  
  /// 导出学习会话
  Future<String> exportLearningSession({
    required LearningSession session,
    bool includeQueries = true,
    bool includeConversations = true,
  });
  
  /// 保存为文件
  Future<String> saveToFile({
    required String content,
    required String filename,
  });
  
  /// 发送给 Gemini 分析
  Future<AIAnalysis> sendToGemini({
    required String content,
    required AnalysisType type,
  });
}
```

### 数据模型

```dart
/// lib/models/ai/content_export.dart

class ExportConfig {
  final ExportType type;
  final bool includeDetails;
  final bool includeStatistics;
  final DateTimeRange? dateRange;
  
  const ExportConfig({
    required this.type,
    this.includeDetails = true,
    this.includeStatistics = true,
    this.dateRange,
  });
}

enum ExportType {
  lesson,           // 单个课程
  progress,         // 学习进度
  vocabulary,       // 词汇表
  mistakes,         // 错题本
  session,          // 学习会话
  comprehensive,    // 综合报告
}

class ContentExport {
  final String content;
  final ExportType type;
  final DateTime createdAt;
  final Map<String, dynamic> metadata;
  
  const ContentExport({
    required this.content,
    required this.type,
    required this.createdAt,
    required this.metadata,
  });
}
```

---

## 📱 UI 设计

### 1. 导出入口

#### 位置 1: 课程详情页
```
┌─────────────────────────────────────┐
│ Lesson 15: Present Perfect          │
├─────────────────────────────────────┤
│ [课程内容...]                        │
│                                      │
│ [分享] [导出为MD] [AI分析]          │
└─────────────────────────────────────┘
```

#### 位置 2: 学习报告页
```
┌─────────────────────────────────────┐
│ 📊 本周学习报告                     │
├─────────────────────────────────────┤
│ [统计数据...]                        │
│                                      │
│ [导出报告] [AI深度分析]             │
└─────────────────────────────────────┘
```

#### 位置 3: 设置页面
```
┌─────────────────────────────────────┐
│ ⚙️ AI 设置                          │
├─────────────────────────────────────┤
│ 📤 内容导出                          │
│   [导出学习进度]                     │
│   [导出词汇表]                       │
│   [导出错题本]                       │
│   [综合报告]                         │
└─────────────────────────────────────┘
```

### 2. 导出配置对话框

```
┌─────────────────────────────────────┐
│ 📤 导出内容                          │
├─────────────────────────────────────┤
│ 选择导出内容:                        │
│ ☑️ 课程正文                          │
│ ☑️ 重点词汇                          │
│ ☑️ 重点句子                          │
│ ☑️ 练习题                            │
│                                      │
│ 导出格式:                            │
│ ● Markdown (.md)                    │
│ ○ 纯文本 (.txt)                     │
│                                      │
│ [取消] [导出] [导出并分析]          │
└─────────────────────────────────────┘
```

### 3. AI 分析按钮

```dart
// 在课程页面添加 AI 分析按钮
FloatingActionButton(
  onPressed: () async {
    // 1. 导出内容
    final content = await AIContentExporter().exportLesson(
      lesson: currentLesson,
    );
    
    // 2. 发送给 Gemini 分析
    showDialog(
      context: context,
      builder: (context) => AIAnalysisDialog(
        content: content,
        analysisType: AnalysisType.lessonReview,
      ),
    );
  },
  child: Icon(Icons.psychology),
  tooltip: 'AI 深度分析',
);
```

---

## 🔄 工作流程

### 流程 1: 课程内容分析

```
1. 用户完成课程
   ↓
2. 点击 "AI 分析"
   ↓
3. 系统导出课程内容为 MD
   ↓
4. 显示加载对话框
   ↓
5. 发送内容给 Gemini
   Prompt: "请分析这节课的重点和难点，
           并给出学习建议..."
   ↓
6. 显示 AI 分析结果
   - 重点总结
   - 难点标注
   - 学习建议
   - 推荐练习
```

### 流程 2: 个性化练习生成

```
1. 用户请求生成练习
   ↓
2. 导出已学词汇表 + 错题本
   ↓
3. 发送给 Gemini
   Prompt: "基于这些词汇和错题，
           生成 10 道针对性练习题..."
   ↓
4. Gemini 生成练习题
   ↓
5. 用户开始练习
```

### 流程 3: 学习报告生成

```
1. 每周日晚上 8 点 (自动触发)
   ↓
2. 导出本周学习数据
   - 学习时长
   - 完成课程
   - 测试成绩
   - 错题统计
   ↓
3. 发送给 Gemini
   Prompt: "请生成详细的学习报告，
           包括进步分析和建议..."
   ↓
4. 推送通知给用户
   "您的本周学习报告已生成"
   ↓
5. 用户查看报告
```

---

## 💡 Gemini Prompt 模板

### 模板 1: 课程内容分析

```markdown
# 任务: 分析课程内容

## 用户信息
- 当前等级: [Intermediate]
- 已完成课程: [Lesson 1-14]
- 学习时长: [25小时]

## 课程内容
[导出的 Markdown 内容]

## 请提供以下分析:

1. **课程重点** (3-5 点)
   - 列出本课最重要的知识点

2. **难点预警** (2-3 点)
   - 指出学生可能遇到的难点

3. **学习建议** (5 点)
   - 具体的学习方法建议

4. **相关练习**
   - 推荐 3 个练习方向

5. **下一步学习**
   - 建议下一步学什么

输出格式: JSON
```

### 模板 2: 个性化练习生成

```markdown
# 任务: 生成个性化练习题

## 用户词汇掌握情况
[导出的词汇表 MD]

## 用户错题分析
[导出的错题本 MD]

## 要求:
1. 生成 10 道练习题
2. 覆盖用户的薄弱环节
3. 难度适中 (用户当前等级)
4. 包含详细解析
5. 题型多样: 选择题、填空题、翻译题

输出格式: JSON
[
  {
    "type": "multiple_choice",
    "question": "...",
    "options": ["A", "B", "C", "D"],
    "answer": "C",
    "explanation": "..."
  },
  ...
]
```

### 模板 3: 学习报告生成

```markdown
# 任务: 生成学习报告

## 学习数据
[导出的学习进度 MD]

## 请生成包含以下内容的报告:

1. **本周学习总结** (100字)
   - 学习亮点
   - 完成情况

2. **进步分析** (3点)
   - 具体进步体现

3. **薄弱环节** (3点)
   - 需要改进的地方

4. **学习效率评估** (1-10分)
   - 评分和理由

5. **下周学习计划** (5点)
   - 具体可执行的计划

6. **鼓励和建议** (50字)
   - 正面鼓励

输出格式: JSON
```

---

## 📂 文件存储

### 存储位置

```
app_documents/
├── exports/
│   ├── lessons/
│   │   ├── lesson_5_2025_01_09.md
│   │   └── lesson_15_2025_01_10.md
│   ├── progress/
│   │   ├── weekly_2025_w02.md
│   │   └── monthly_2025_01.md
│   ├── vocabulary/
│   │   └── all_vocabulary_2025_01_10.md
│   ├── mistakes/
│   │   └── mistake_book_2025_01_10.md
│   └── sessions/
│       └── session_2025_01_10_143025.md
└── analyses/
    ├── lesson_5_analysis.json
    └── weekly_report_2025_w02.json
```

### 文件命名规则

```dart
String generateFilename({
  required ExportType type,
  String? identifier,
}) {
  final date = DateTime.now();
  final dateStr = '${date.year}_${date.month.toString().padLeft(2, '0')}_${date.day.toString().padLeft(2, '0')}';
  
  switch (type) {
    case ExportType.lesson:
      return 'lesson_${identifier}_$dateStr.md';
    case ExportType.progress:
      return 'progress_$dateStr.md';
    case ExportType.vocabulary:
      return 'vocabulary_$dateStr.md';
    case ExportType.mistakes:
      return 'mistakes_$dateStr.md';
    case ExportType.session:
      final timeStr = '${date.hour}${date.minute}${date.second}';
      return 'session_${dateStr}_$timeStr.md';
    case ExportType.comprehensive:
      return 'comprehensive_report_$dateStr.md';
  }
}
```

---

## 🎯 实施步骤

### 第一阶段: 基础导出 (2天)

**Day 1: 核心功能**
- ✅ 创建 `AIContentExporter` 类
- ✅ 实现课程内容导出
- ✅ 实现词汇表导出
- ✅ 实现文件保存功能

**Day 2: UI 集成**
- ✅ 在课程页添加导出按钮
- ✅ 创建导出配置对话框
- ✅ 添加文件预览功能
- ✅ 测试和优化

### 第二阶段: Gemini 集成 (1天)

**Day 3: AI 分析**
- ✅ 实现发送给 Gemini 功能
- ✅ 创建 Prompt 模板
- ✅ 解析 Gemini 响应
- ✅ 显示分析结果
- ✅ 完整测试

---

## 🧪 测试用例

### 测试 1: 课程导出
```dart
test('should export lesson content correctly', () async {
  final exporter = AIContentExporter();
  final lesson = testLesson;
  
  final content = await exporter.exportLesson(lesson: lesson);
  
  expect(content, contains('# Lesson'));
  expect(content, contains('## 重点词汇'));
  expect(content, contains('## 重点句子'));
});
```

### 测试 2: Gemini 分析
```dart
test('should send content to Gemini and get analysis', () async {
  final exporter = AIContentExporter();
  final content = await exporter.exportLesson(lesson: testLesson);
  
  final analysis = await exporter.sendToGemini(
    content: content,
    type: AnalysisType.lessonReview,
  );
  
  expect(analysis, isNotNull);
  expect(analysis.keyPoints, isNotEmpty);
  expect(analysis.suggestions, isNotEmpty);
});
```

---

## 📊 成功指标

### 技术指标
- ✅ 导出速度 < 1秒
- ✅ Gemini 分析响应 < 5秒
- ✅ 文件大小 < 100KB
- ✅ 错误率 < 0.1%

### 用户指标
- ✅ 导出功能使用率 > 40%
- ✅ AI 分析使用率 > 50%
- ✅ 用户满意度 > 85%

---

## 🎉 预期效果

### 对用户
1. 📊 **更精准的分析** - 基于真实学习内容
2. 🎯 **更个性化的建议** - 结合用户进度
3. 📚 **更有针对性的练习** - 基于错题和薄弱点
4. 📈 **可见的进步** - 定期学习报告

### 对产品
1. 🚀 **差异化优势** - 深度 AI 集成
2. 💰 **提升价值感知** - 智能分析值得付费
3. 📱 **增加使用粘性** - 更多互动场景
4. 🌟 **提升口碑** - 创新的学习体验

---

**创建时间**: 2025-10-09  
**优先级**: P0 (最高优先级)  
**预计完成**: 2-3 天

🚀 **准备好实现这个功能了吗？**

