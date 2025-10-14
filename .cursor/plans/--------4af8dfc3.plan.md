<!-- 4af8dfc3-ae23-44d9-9120-f0a186494c3d cee15f4d-a7ca-40f7-ab1a-a3de85091543 -->
# 单词记忆系统设计方案

## 一、系统架构概述

创建独立的单词记忆模块 `lib/presentation/modules/word_memory/`，与现有测试系统解耦但可共享数据。

### 核心特性

- **混合记忆算法**：结合艾宾浩斯遗忘曲线 + SuperMemo SM2 算法
- **Gemini AI 深度集成**：记忆技巧生成、个性化路径、智能测试、遗忘预测
- **独立模块设计**：完整的记忆卡系统，与现有功能互补

---

## 二、数据模型设计

### 1. 单词记忆卡模型 (`lib/models/word_memory_card.dart`)

```dart
class WordMemoryCard {
  final String id;                          // 唯一标识
  final String word;                        // 单词
  final String meaning;                     // 释义
  final String? pronunciation;              // 发音
  final String? exampleSentence;           // 例句
  final int lessonNumber;                  // 来源课程
  final String? lessonTitle;               // 课程标题
  
  // 记忆状态
  final MemoryStatus status;               // 新词/学习中/已掌握/已遗忘
  final int reviewCount;                   // 复习次数
  final int correctStreak;                 // 连续答对次数
  final double easinessFactor;             // SM2难度因子 (1.3-2.5)
  final int intervalDays;                  // 当前复习间隔(天)
  
  // 时间戳
  final DateTime createdAt;                // 创建时间
  final DateTime? lastReviewedAt;          // 最后复习时间
  final DateTime nextReviewAt;             // 下次复习时间
  
  // AI 生成内容
  final String? memoryTechnique;           // AI记忆技巧
  final String? rootAnalysis;              // 词根词缀分析
  final List<String>? relatedWords;        // 关联词汇
  final String? mnemonicStory;             // 联想记忆故事
  
  // 统计数据
  final int totalAttempts;                 // 总测试次数
  final int correctAttempts;               // 正确次数
  final double masteryScore;               // 掌握度分数 (0-100)
}

enum MemoryStatus {
  new_word,      // 新词
  learning,      // 学习中
  reviewing,     // 复习中
  mastered,      // 已掌握
  forgotten,     // 已遗忘
}
```

### 2. 复习计划模型 (`lib/models/review_schedule.dart`)

```dart
class ReviewSchedule {
  final String id;
  final DateTime date;                     // 复习日期
  final List<String> cardIds;              // 待复习卡片ID列表
  final int totalCards;                    // 总卡片数
  final int completedCards;                // 已完成数
  final ReviewPriority priority;           // 优先级
  final bool isCompleted;                  // 是否完成
}

enum ReviewPriority {
  urgent,        // 紧急（已过期）
  high,          // 高（今天）
  medium,        // 中（明天）
  low,           // 低（未来几天）
}
```

### 3. 学习会话模型 (`lib/models/study_session.dart`)

```dart
class StudySession {
  final String id;
  final DateTime startTime;
  final DateTime? endTime;
  final int cardsStudied;                  // 学习卡片数
  final int correctAnswers;                // 正确数
  final int wrongAnswers;                  // 错误数
  final Duration totalDuration;            // 学习时长
  final SessionType type;                  // 会话类型
  final Map<String, dynamic>? aiInsights; // AI学习洞察
}

enum SessionType {
  new_words,      // 学习新词
  review,         // 复习
  quick_test,     // 快速测试
  ai_recommended, // AI推荐
}
```

---

## 三、核心服务层设计

### 1. 记忆算法服务 (`lib/services/memory/memory_algorithm_service.dart`)

**职责**：实现混合记忆算法

**核心方法**：

- `calculateNextReview()` - 计算下次复习时间
- `updateCardAfterReview()` - 根据答题结果更新卡片状态
- `getEbbinghausInterval()` - 艾宾浩斯间隔 (1, 2, 4, 7, 15, 30天)
- `getSM2Interval()` - SM2算法间隔（动态调整）
- `predictForgettingCurve()` - 预测遗忘曲线

**算法逻辑**：

```
初始阶段 (前5次复习): 使用艾宾浩斯固定间隔
成熟阶段 (5次后): 切换到SM2动态算法
难度调整: 连续答对提升难度系数，答错重置间隔
```

### 2. 记忆卡片服务 (`lib/services/memory/memory_card_service.dart`)

**职责**：卡片增删改查、状态管理、数据持久化

**核心方法**：

- `createCard()` - 创建记忆卡片
- `updateCardStatus()` - 更新卡片状态
- `getCardsByStatus()` - 按状态获取卡片
- `getDueCards()` - 获取到期待复习卡片
- `getTodayReviewCards()` - 获取今日复习任务
- `importFromLesson()` - 从课程导入单词
- `exportCards()` - 导出卡片数据

**数据存储**：SharedPreferences + 可选Supabase同步

### 3. AI记忆助手服务 (`lib/services/memory/ai_memory_assistant.dart`)

**职责**：调用Gemini生成记忆辅助内容

**核心方法**：

- `generateMemoryTechnique()` - 生成记忆技巧
        - 输入：单词、释义
        - 输出：联想记忆、词根分析、记忆口诀

- `generateMnemonicStory()` - 生成趣味记忆故事
        - 创造性短故事帮助记忆

- `analyzeLearningPattern()` - 分析学习模式
        - 识别薄弱环节
        - 给出改进建议

- `createPersonalizedPlan()` - 生成个性化复习计划
        - 基于历史数据
        - 考虑遗忘曲线
        - 优化复习顺序

- `predictMasteryTime()` - 预测掌握时间
        - 根据当前进度
        - 预估达到掌握所需时间

### 4. 复习调度服务 (`lib/services/memory/review_scheduler_service.dart`)

**职责**：管理复习计划、任务调度

**核心方法**：

- `generateWeeklySchedule()` - 生成周复习计划
- `getOverdueCards()` - 获取逾期卡片
- `getTodayTasks()` - 获取今日任务
- `markTaskCompleted()` - 标记任务完成
- `adjustScheduleWithAI()` - AI调整计划

---

## 四、UI界面设计

### 1. 主入口 - 首页导航按钮

**位置**：`home_page.dart` AppBar actions

```dart
IconButton(
  icon: Icon(Icons.psychology),  // 或 Icons.lightbulb
  onPressed: () => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => WordMemoryHomePage()),
  ),
  tooltip: '单词记忆系统',
)
```

### 2. 记忆系统首页 (`word_memory_home_page.dart`)

**布局**：

```
┌─────────────────────────────────┐
│  📚 单词记忆系统                  │
│  今日任务: 15词待复习 | 5词新学   │
├─────────────────────────────────┤
│  📊 学习概览                     │
│  - 总词汇: 120                   │
│  - 已掌握: 45                    │
│  - 学习中: 60                    │
│  - 待复习: 15                    │
│  [查看详细统计]                  │
├─────────────────────────────────┤
│  🎯 今日任务                     │
│  [开始今日复习] (15词)           │
│  [学习新词] (推荐10词)           │
├─────────────────────────────────┤
│  🤖 AI 推荐                      │
│  "根据您的学习曲线，建议重点      │
│   复习这些词..."                 │
│  [查看AI学习报告]                │
├─────────────────────────────────┤
│  📋 快捷功能                     │
│  [浏览所有卡片]                  │
│  [导入课程单词]                  │
│  [复习计划日历]                  │
│  [记忆技巧库]                    │
└─────────────────────────────────┘
```

### 3. 记忆卡片学习页 (`memory_card_study_page.dart`)

**翻卡交互**：

```
正面: 显示单词
背面: 显示释义 + AI记忆技巧
```

**操作按钮**：

- 😕 不认识 (重置间隔)
- 🤔 想起来了 (保持间隔)
- 😊 很熟悉 (延长间隔)
- ⭐ 完全掌握 (标记为已掌握)

**AI辅助**：

- 💡 查看记忆技巧
- 📖 查看例句
- 🔗 查看关联词

### 4. 复习日历页 (`review_calendar_page.dart`)

**功能**：

- 日历视图显示每日复习任务
- 热力图展示学习强度
- 点击日期查看详细任务

### 5. 统计分析页 (`memory_statistics_page.dart`)

**数据展示**：

- 学习曲线图（掌握度随时间变化）
- 词汇分布饼图（状态分布）
- 复习效率趋势
- AI生成的学习报告

### 6. 记忆技巧库页 (`memory_techniques_page.dart`)

**内容**：

- 展示所有AI生成的记忆技巧
- 按单词搜索
- 收藏常用技巧

---

## 五、关键功能流程

### 流程1: 学习新词

```
1. 用户进入"学习新词"
2. 从课程导入或AI推荐词汇
3. 展示记忆卡片（正反面翻转）
4. 调用Gemini生成记忆技巧
5. 用户自评掌握度
6. 更新卡片状态，设置首次复习时间
```

### 流程2: 复习单词

```
1. 系统计算到期卡片
2. 按优先级排序（逾期 > 今日 > 即将到期）
3. 展示卡片测试（选择/拼写/听音）
4. 根据结果调用记忆算法
5. 更新SM2参数和下次复习时间
6. 记录到学习会话
```

### 流程3: AI个性化推荐

```
1. 收集用户学习数据
2. 调用Gemini分析：
   - 学习模式识别
   - 薄弱项检测
   - 遗忘风险预测
3. 生成个性化建议：
   - 推荐复习词汇
   - 调整学习节奏
   - 提供记忆策略
4. 展示AI报告
```

---

## 六、技术实现要点

### 1. Gemini Prompt设计

**记忆技巧生成**：

```
你是一位经验丰富的英语记忆专家。请为单词"{word}"(释义:{meaning})设计记忆方法：

1. 词根词缀分析（如有）
2. 联想记忆法（谐音、形近等）
3. 趣味记忆口诀
4. 相关词汇推荐（3-5个）

要求简洁、实用、易记。以JSON格式返回：
{
  "rootAnalysis": "...",
  "association": "...",
  "mnemonic": "...",
  "relatedWords": [...]
}
```

**学习模式分析**：

```
分析用户学习数据：
- 总词汇数：{total}
- 掌握率：{mastery_rate}%
- 平均复习间隔：{avg_interval}天
- 最近错误词汇：{recent_errors}

请给出：
1. 学习模式评价
2. 薄弱环节诊断
3. 改进建议（3条）
4. 下周学习计划
```

### 2. 数据同步策略

- **本地优先**：所有操作先写入SharedPreferences
- **后台同步**：可选Supabase云同步
- **冲突解决**：以最新更新时间为准

### 3. 性能优化

- 记忆卡片列表使用虚拟滚动
- AI请求结果缓存（相同单词24小时内复用）
- 批量生成记忆技巧（一次请求多个单词）

---

## 七、文件结构

```
lib/
├── models/
│   ├── word_memory_card.dart          # 记忆卡片模型
│   ├── review_schedule.dart           # 复习计划模型
│   └── study_session.dart             # 学习会话模型
│
├── services/
│   └── memory/
│       ├── memory_algorithm_service.dart    # 记忆算法
│       ├── memory_card_service.dart         # 卡片管理
│       ├── ai_memory_assistant.dart         # AI助手
│       └── review_scheduler_service.dart    # 复习调度
│
└── presentation/
    └── modules/
        └── word_memory/
            ├── word_memory_home_page.dart          # 主页
            ├── memory_card_study_page.dart         # 学习页
            ├── review_calendar_page.dart           # 日历页
            ├── memory_statistics_page.dart         # 统计页
            ├── memory_techniques_page.dart         # 技巧库
            └── widgets/
                ├── memory_card_widget.dart         # 卡片组件
                ├── review_button_group.dart        # 复习按钮
                ├── learning_progress_chart.dart    # 进度图表
                └── ai_insight_card.dart            # AI洞察卡片
```

---

## 八、与现有系统的整合

### 数据复用

- **错题本**：错误单词自动加入记忆卡片
- **单词测试**：测试结果更新记忆卡片状态
- **课程词汇**：一键导入为记忆卡片

### 导航整合

- 首页 → 记忆系统（新增按钮）
- 测试页 → 记忆卡片（推荐复习）
- 错题本 → 记忆系统（加强复习）

---

## 九、实施优先级

### P0 - 核心功能（第1-2周）

1. 数据模型定义
2. 记忆算法实现
3. 卡片服务基础功能
4. 主页 + 学习页UI

### P1 - AI集成（第3周）

1. AI记忆助手服务
2. 记忆技巧生成
3. 个性化推荐

### P2 - 高级功能（第4周）

1. 复习日历
2. 统计分析
3. 数据导入导出
4. Supabase同步

---

## 十、成功指标

- ✅ 用户可创建和管理记忆卡片
- ✅ 自动计算复习时间（混合算法）
- ✅ AI生成记忆技巧（响应<5秒）
- ✅ 每日复习提醒和任务清单
- ✅ 学习数据可视化分析
- ✅ 与现有测试系统互联互通

### To-dos

- [ ] 设计并实现核心数据模型（WordMemoryCard, ReviewSchedule, StudySession）
- [ ] 实现混合记忆算法服务（艾宾浩斯 + SM2）
- [ ] 开发记忆卡片管理服务（CRUD、状态管理、持久化）
- [ ] 实现AI记忆助手服务（记忆技巧生成、学习分析、个性化推荐）
- [ ] 开发复习调度服务（计划生成、任务管理）
- [ ] 设计并实现UI界面（主页、学习页、统计页、日历页）
- [ ] 在首页添加导航按钮进入单词记忆系统
- [ ] 与现有系统整合（错题本、单词测试、课程词汇）
- [ ] 实现数据同步功能（本地存储 + 可选云同步）
- [ ] 测试与优化（性能优化、AI缓存、用户体验改进）