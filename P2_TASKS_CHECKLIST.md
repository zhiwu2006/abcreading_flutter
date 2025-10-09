# P2 任务清单（质量提升阶段）

## 📊 当前进度总览

### ✅ 已完成
- **P0**: 基础架构重构（安全、状态管理、日志）
- **P1**: 高优先级重构
  - ✅ P1-2: 应用通用组件（SnackBar/Dialog 迁移）
  - ✅ P1-3: 主题系统迁移（Color 迁移）
  - ❌ P1-1: 拆分 main.dart（已跳过，风险过高）

### ⏳ 待完成 - P2 任务

---

## 🎯 P2-1: 重构重复代码

**优先级**: ⭐⭐⭐  
**预计时间**: 3-4 小时  
**状态**: 待开始

### 任务目标
识别并重构项目中的重复代码，提取为可复用的组件或工具函数。

### 具体任务

#### 1.1 ListView 构建模式重复
**位置**: 多个页面中的列表构建逻辑

**重复代码示例**:
```dart
// enhanced_lesson_list_page.dart, vocabulary_list_page.dart 等
ListView.builder(
  itemCount: items.length,
  itemBuilder: (context, index) {
    return Card(
      child: ListTile(...)
    );
  },
)
```

**重构方案**:
- 创建 `lib/presentation/widgets/common/app_list_view.dart`
- 封装通用的列表构建逻辑
- 支持自定义 item builder

**预计收益**:
- 减少代码重复 ~200 行
- 统一列表样式
- 便于性能优化

---

#### 1.2 表单验证重复
**位置**: 
- `lesson_editor_page.dart`
- `lesson_detail_editor_page.dart`
- `gemini_settings_widget.dart`

**重复代码**:
```dart
// 各种表单输入验证
if (title.isEmpty) {
  ScaffoldMessenger.of(context).showSnackBar(...);
  return;
}
```

**重构方案**:
- 创建 `lib/core/utils/form_validators.dart`
- 提供通用验证函数
- 统一错误提示格式

**预计收益**:
- 减少代码重复 ~100 行
- 统一验证逻辑
- 便于测试

---

#### 1.3 数据加载模式重复
**位置**: 
- `enhanced_lesson_list_page.dart`
- `vocabulary_list_page.dart`
- `auto_refresh_lesson_list_page.dart`

**重复代码**:
```dart
// 加载数据的模式
bool _isLoading = false;
Future<void> _loadData() async {
  setState(() => _isLoading = true);
  try {
    // ... 加载数据
  } finally {
    setState(() => _isLoading = false);
  }
}
```

**重构方案**:
- 创建 `LoadingStateMixin` 或 `DataLoaderWidget`
- 封装加载状态管理
- 统一错误处理

**预计收益**:
- 减少代码重复 ~150 行
- 统一加载体验
- 减少 bug

---

## 🧪 P2-2: 添加单元测试

**优先级**: ⭐⭐  
**预计时间**: 4-6 小时  
**状态**: 待开始

### 任务目标
为核心业务逻辑添加单元测试，提高代码质量和可靠性。

### 具体任务

#### 2.1 测试基础设施搭建
- [ ] 创建 `test/` 目录结构
- [ ] 配置 `flutter_test` 依赖
- [ ] 创建测试辅助工具（mock 数据等）

#### 2.2 核心工具类测试
**测试目标**:
- `AppLogger` - 日志工具
- `FormValidators` - 表单验证（P2-1 产出）
- `SupabaseService` - 数据库服务

**测试类型**:
- 单元测试（Unit Tests）
- 集成测试（Widget Tests）

**预计测试数量**: ~30 个测试用例

---

#### 2.3 Provider 测试
**测试目标**:
- `AppProvider` - 应用状态管理

**测试内容**:
- 状态变更逻辑
- 数据持久化
- 错误处理

**预计测试数量**: ~20 个测试用例

---

#### 2.4 Widget 测试
**测试目标** (选择性):
- `AppSnackBar`
- `AppDialog`
- `AppLoading`

**测试内容**:
- UI 渲染
- 用户交互
- 样式一致性

**预计测试数量**: ~15 个测试用例

---

## ⚡ P2-3: 优化列表性能

**优先级**: ⭐⭐⭐  
**预计时间**: 2-3 小时  
**状态**: 部分完成（已优化部分 ListView）

### 任务目标
深化列表性能优化，确保所有列表滚动流畅。

### 具体任务

#### 3.1 已完成的优化 ✅
- ✅ `lesson_content_widget.dart` - ListView 性能优化
- ✅ `lesson_editor_page.dart` - ListView 性能优化
- ✅ `word_test_page.dart` - ListView 性能优化
- ✅ `search_results_page.dart` - ListView 性能优化
- ✅ `auto_refresh_lesson_list_page.dart` - ListView 性能优化
- ✅ `enhanced_lesson_list_page.dart` - ListView 性能优化
- ✅ `cloze_test_page.dart` - ListView 性能优化

#### 3.2 待优化的列表 ⏳

##### main.dart 中的列表
**位置**: 
- 课程选择器（~200 项）
- 词汇列表（动态数量）
- 句子列表（动态数量）

**优化策略**:
```dart
ListView.builder(
  itemCount: items.length,
  itemExtent: 60, // ✅ 已添加
  cacheExtent: 500, // ✅ 已添加
  addAutomaticKeepAlives: false, // ⚡ 新增
  addRepaintBoundaries: true, // ⚡ 新增
  physics: const BouncingScrollPhysics(), // ✅ 已添加
  itemBuilder: (context, index) {
    return RepaintBoundary( // ⚡ 新增
      child: _buildItem(items[index]),
    );
  },
)
```

---

##### vocabulary_list_page.dart
**问题**: 词汇列表可能有大量数据

**优化方案**:
- 添加 `itemExtent`
- 使用 `AutomaticKeepAlive` 优化
- 考虑分页加载（如果数据量 > 500）

---

##### 全局搜索结果
**位置**: `global_search_dialog.dart`

**优化方案**:
- 添加搜索结果限制（最多显示 100 条）
- 使用防抖（debounce）优化搜索输入
- 添加加载指示器

---

#### 3.3 性能监控与验证

**工具**:
- Flutter DevTools - Performance 面板
- `Timeline` API 记录性能数据

**验证标准**:
- ✅ 60 FPS 流畅滚动
- ✅ 无掉帧（janky frames）
- ✅ 内存使用稳定

---

## 📝 P2-4: 文档完善（可选）

**优先级**: ⭐  
**预计时间**: 2-3 小时  
**状态**: 待开始

### 任务清单

#### 4.1 API 文档
- [ ] 为公共 API 添加文档注释
- [ ] 使用 `dartdoc` 生成 API 文档

#### 4.2 架构文档
- [ ] 更新 `README.md`
- [ ] 创建架构图
- [ ] 创建数据流图

#### 4.3 开发文档
- [ ] 新功能开发指南
- [ ] 贡献者指南
- [ ] 常见问题（FAQ）

---

## 📊 总体时间规划

| 任务 | 优先级 | 预计时间 | 依赖 |
|------|--------|----------|------|
| **P2-1: 重构重复代码** | ⭐⭐⭐ | 3-4 小时 | 无 |
| **P2-2: 添加单元测试** | ⭐⭐ | 4-6 小时 | P2-1 完成后更佳 |
| **P2-3: 优化列表性能** | ⭐⭐⭐ | 2-3 小时 | 无 |
| **P2-4: 文档完善** | ⭐ | 2-3 小时 | 最后执行 |

**总预计时间**: 11-16 小时

---

## 🎯 完成标准

### P2-1 完成标准
- ✅ 重复代码减少 > 400 行
- ✅ 提取 3+ 个可复用组件
- ✅ 通过代码审查

### P2-2 完成标准
- ✅ 测试覆盖率 > 60%
- ✅ 核心业务逻辑 100% 覆盖
- ✅ 所有测试通过

### P2-3 完成标准
- ✅ 所有列表 60 FPS 流畅滚动
- ✅ 无性能警告
- ✅ 内存使用优化

### P2-4 完成标准
- ✅ README 更新完整
- ✅ API 文档生成
- ✅ 架构文档清晰

---

## 🚀 建议执行顺序

### 方案 A: 高价值优先（推荐）
1. **P2-3: 列表性能优化** (2-3h) - 立即可见的用户体验提升
2. **P2-1: 重构重复代码** (3-4h) - 提高代码质量
3. **P2-2: 添加单元测试** (4-6h) - 长期质量保障
4. **P2-4: 文档完善** (可选)

**总时间**: 9-13 小时

### 方案 B: 稳健发展
1. **P2-1: 重构重复代码** (3-4h) - 先优化代码结构
2. **P2-2: 添加单元测试** (4-6h) - 保证质量
3. **P2-3: 列表性能优化** (2-3h) - 性能优化
4. **P2-4: 文档完善** (可选)

**总时间**: 9-13 小时

---

## 💡 额外建议任务（P3 - 低优先级）

### P3-1: 代码规范统一
- 统一命名规范
- 统一文件组织
- 统一导入顺序

### P3-2: 国际化支持
- 提取硬编码文本
- 支持多语言
- 创建翻译文件

### P3-3: 深色模式
- 完善深色主题
- 支持主题切换
- 自动跟随系统

---

**创建时间**: 2025-10-09  
**最后更新**: 2025-10-09  
**预计完成**: 2025-10-10 ~ 2025-10-11


