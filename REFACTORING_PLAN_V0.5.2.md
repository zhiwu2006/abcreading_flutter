# 项目重构计划 - v0.5.2

## 📋 版本信息
- **当前版本**: v0.5.1
- **目标版本**: v0.5.2
- **重构开始日期**: 2025年10月9日
- **预计完成时间**: 2周

---

## 🎯 重构目标

基于 `CODE_REVIEW_REPORT.md` 的审查结果，本次重构旨在：

1. ✅ 解决安全隐患（API 密钥硬编码）
2. ✅ 优化项目架构（拆分超大文件）
3. ✅ 统一状态管理方案
4. ✅ 提升代码质量和可维护性
5. ✅ 改善性能表现
6. ✅ 完善测试覆盖

---

## 🔥 第一阶段：紧急修复 (P0) - 1-2天

### 1. 移除硬编码的 API 密钥 ⚠️ 最高优先级

**问题**:
- `lib/core/constants/app_constants.dart` 包含 Supabase 凭证
- 存在严重安全风险

**任务清单**:
- [ ] 安装 `flutter_dotenv` 依赖
- [ ] 创建 `.env.example` 模板文件
- [ ] 创建 `.env` 文件（本地使用，不提交）
- [ ] 更新 `.gitignore` 添加 `.env`
- [ ] 修改 `app_constants.dart` 使用环境变量
- [ ] 更新 `main.dart` 加载 dotenv
- [ ] 更新 `DEVELOPMENT_SETUP.md` 说明配置步骤
- [ ] 测试环境变量加载

**代码示例**:
```dart
// pubspec.yaml
dependencies:
  flutter_dotenv: ^5.1.0

// .env.example
SUPABASE_URL=your_supabase_url_here
SUPABASE_ANON_KEY=your_anon_key_here

// lib/core/constants/app_constants.dart
import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConstants {
  static String get supabaseUrl => dotenv.env['SUPABASE_URL'] ?? '';
  static String get supabaseAnonKey => dotenv.env['SUPABASE_ANON_KEY'] ?? '';
  // ...
}

// lib/main.dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");
  // ...
}
```

---

### 2. 统一状态管理方案

**问题**:
- `AppProvider` 和 `LessonProvider` 等多个 Provider 并存
- 部分代码引用不存在的 Provider

**任务清单**:
- [ ] 分析当前使用的 Provider
- [ ] 决定统一方案（细粒度 Provider 或 AppProvider 委托模式）
- [ ] 更新 `lib/presentation/widgets/lesson_list_widget.dart`
- [ ] 确保所有 Provider 在 main.dart 中正确注册
- [ ] 移除未使用的 Provider 引用
- [ ] 测试状态同步

**推荐方案**: 使用细粒度 Provider
```dart
// lib/main.dart
return MultiProvider(
  providers: [
    ChangeNotifierProvider(
      create: (_) => LessonProvider(
        lessonRepository: LessonRepositoryImpl(),
      ),
    ),
    ChangeNotifierProvider(
      create: (_) => ProgressProvider(
        progressRepository: ProgressRepositoryImpl(),
      ),
    ),
    ChangeNotifierProvider(
      create: (_) => PreferencesProvider(
        preferencesRepository: PreferencesRepositoryImpl(),
      ),
    ),
  ],
  child: MaterialApp(...),
);
```

---

### 3. 清理调试代码

**问题**:
- 684 个 print 语句遍布代码
- 影响生产性能和日志质量

**任务清单**:
- [ ] 安装 `logger` 依赖
- [ ] 创建 `lib/core/utils/app_logger.dart`
- [ ] 批量替换 `print()` 为 `logger` 调用
- [ ] 配置不同环境的日志级别
- [ ] 测试日志输出

**代码示例**:
```dart
// pubspec.yaml
dependencies:
  logger: ^2.0.0

// lib/core/utils/app_logger.dart
import 'package:logger/logger.dart';
import 'package:flutter/foundation.dart';

class AppLogger {
  static final Logger _logger = Logger(
    printer: PrettyPrinter(
      methodCount: 2,
      errorMethodCount: 8,
      lineLength: 120,
      colors: true,
      printEmojis: true,
      printTime: true,
    ),
    level: kDebugMode ? Level.debug : Level.warning,
  );

  static void d(String message, [dynamic error, StackTrace? stackTrace]) {
    _logger.d(message, error: error, stackTrace: stackTrace);
  }

  static void i(String message, [dynamic error, StackTrace? stackTrace]) {
    _logger.i(message, error: error, stackTrace: stackTrace);
  }

  static void w(String message, [dynamic error, StackTrace? stackTrace]) {
    _logger.w(message, error: error, stackTrace: stackTrace);
  }

  static void e(String message, [dynamic error, StackTrace? stackTrace]) {
    _logger.e(message, error: error, stackTrace: stackTrace);
  }
}

// 使用
// 替换: print('📚 开始加载课程列表...');
// 为:    AppLogger.d('开始加载课程列表');
```

---

## 🔥 第二阶段：架构重构 (P1) - 3-5天

### 4. 拆分 main.dart (3758行 → 多个小文件)

**重构步骤**:

#### 4.1 提取模型类
- [ ] 创建 `lib/models/reading_preferences.dart`
- [ ] 移动 `ReadingPreferences` 类
- [ ] 更新所有引用

#### 4.2 提取应用根组件
- [ ] 创建 `lib/core/app.dart`
- [ ] 移动 `EnglishLearningApp` 类
- [ ] 创建 `lib/core/providers/app_providers.dart` 管理 Provider 列表

#### 4.3 拆分 HomePage
- [ ] 创建 `lib/presentation/pages/home/home_page.dart`
- [ ] 创建 `lib/presentation/pages/home/widgets/home_app_bar.dart`
- [ ] 创建 `lib/presentation/pages/home/widgets/home_drawer.dart`
- [ ] 创建 `lib/presentation/pages/home/widgets/home_body.dart`
- [ ] 创建 `lib/presentation/pages/home/widgets/lesson_selector.dart`

#### 4.4 提取设置相关组件
- [ ] 创建 `lib/presentation/pages/home/widgets/drawer_sections/`
  - [ ] `progress_info_section.dart`
  - [ ] `lesson_list_section.dart`
  - [ ] `lesson_source_section.dart`
  - [ ] `supabase_section.dart`
  - [ ] `gemini_section.dart`

#### 4.5 简化 main.dart
- [ ] 保留 `main()` 函数和服务初始化
- [ ] 移除所有类定义
- [ ] 目标：减少到 100 行以内

**目标结构**:
```
lib/
├── main.dart (< 100行)
├── core/
│   ├── app.dart
│   └── providers/
│       └── app_providers.dart
├── models/
│   └── reading_preferences.dart
└── presentation/
    └── pages/
        └── home/
            ├── home_page.dart
            └── widgets/
                ├── home_app_bar.dart
                ├── home_drawer.dart
                ├── home_body.dart
                ├── lesson_selector.dart
                └── drawer_sections/
                    ├── progress_info_section.dart
                    ├── lesson_list_section.dart
                    └── ...
```

---

### 5. 重构 StatefulWidget → Provider + StatelessWidget

**目标**: 减少不必要的 StatefulWidget 使用

**重点文件**:
- [ ] `lib/presentation/widgets/lesson_content_widget.dart`
- [ ] `lib/presentation/pages/enhanced_lesson_list_page.dart`
- [ ] `lib/presentation/pages/word_test_page.dart`

**重构原则**:
1. UI 状态 → 使用 Provider
2. 仅动画、焦点等本地 UI 状态保留 StatefulWidget
3. 业务逻辑全部移至 Provider

---

### 6. 创建统一主题系统

**任务清单**:
- [ ] 创建 `lib/core/theme/app_colors.dart`
- [ ] 创建 `lib/core/theme/app_text_styles.dart`
- [ ] 创建 `lib/core/theme/app_dimens.dart`
- [ ] 创建 `lib/core/theme/app_theme.dart`
- [ ] 替换所有硬编码颜色为主题颜色
- [ ] 替换所有硬编码尺寸为常量

**文件结构**:
```dart
// lib/core/theme/app_colors.dart
class AppColors {
  static const Color primary = Color(0xFF3B82F6);
  static const Color primaryLight = Color(0xFF60A5FA);
  static const Color primaryDark = Color(0xFF1D4ED8);
  
  static const Color background = Color(0xFFF8FAFC);
  static const Color surface = Colors.white;
  static const Color error = Color(0xFFEF4444);
  
  // 辅助方法
  static Color withOpacity(Color color, double opacity) {
    return color.withOpacity(opacity);
  }
}

// lib/core/theme/app_dimens.dart
class AppDimens {
  static const double paddingSmall = 8.0;
  static const double paddingMedium = 16.0;
  static const double paddingLarge = 24.0;
  
  static const double borderRadiusSmall = 8.0;
  static const double borderRadiusMedium = 12.0;
  static const double borderRadiusLarge = 16.0;
  
  static const double iconSizeSmall = 16.0;
  static const double iconSizeMedium = 24.0;
  static const double iconSizeLarge = 32.0;
}
```

---

## 📌 第三阶段：质量提升 (P2) - 1-2周

### 7. 重构重复代码

**任务清单**:
- [ ] 创建 `lib/presentation/widgets/common/settings_section.dart`
- [ ] 重构所有 `_buildXXXSection()` 方法
- [ ] 创建 `lib/presentation/widgets/common/loading_indicator.dart`
- [ ] 创建 `lib/presentation/widgets/common/error_widget.dart`
- [ ] 创建 `lib/presentation/widgets/common/empty_state_widget.dart`

---

### 8. 添加单元测试

**测试覆盖目标**: 70%+

**任务清单**:
- [ ] 安装测试依赖 (`mockito`, `mocktail`)
- [ ] 创建 `test/providers/` 目录
- [ ] 测试 `LessonProvider`
- [ ] 测试 `ProgressProvider`
- [ ] 测试 `PreferencesProvider`
- [ ] 创建 `test/repositories/` 目录
- [ ] 测试所有 Repository 实现
- [ ] 创建 `test/usecases/` 目录
- [ ] 测试核心 UseCase
- [ ] Widget 测试（主要页面）
- [ ] 集成测试（关键流程）

**测试模板**:
```dart
// test/providers/lesson_provider_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';

void main() {
  group('LessonProvider', () {
    late LessonProvider lessonProvider;
    late MockLessonRepository mockRepository;

    setUp(() {
      mockRepository = MockLessonRepository();
      lessonProvider = LessonProvider(
        lessonRepository: mockRepository,
      );
    });

    tearDown(() {
      lessonProvider.dispose();
    });

    test('初始状态应该为空', () {
      expect(lessonProvider.lessons, isEmpty);
      expect(lessonProvider.isLoading, isFalse);
    });

    test('加载课程成功', () async {
      final mockLessons = [
        LessonEntity(lesson: 1, title: 'Test'),
      ];
      when(mockRepository.getLessons())
          .thenAnswer((_) async => mockLessons);

      await lessonProvider.loadLessons();

      expect(lessonProvider.lessons, mockLessons);
      expect(lessonProvider.isLoading, isFalse);
    });

    test('加载课程失败应设置错误', () async {
      when(mockRepository.getLessons())
          .thenThrow(Exception('Network error'));

      await lessonProvider.loadLessons();

      expect(lessonProvider.hasError, isTrue);
      expect(lessonProvider.error, contains('加载课程失败'));
    });
  });
}
```

---

### 9. 优化列表性能

**任务清单**:
- [ ] 为所有 `ListView.builder` 添加 `cacheExtent`
- [ ] 为固定高度列表添加 `itemExtent` 或 `prototypeItem`
- [ ] 优化复杂列表项的 build 方法
- [ ] 使用 `const` 构造函数
- [ ] 添加 `RepaintBoundary` 隔离重绘

**优化示例**:
```dart
ListView.builder(
  itemCount: items.length,
  cacheExtent: 100, // 缓存额外的像素
  itemExtent: 72, // 固定高度
  // 或使用 prototypeItem
  prototypeItem: const VocabularyCard(
    vocab: Vocabulary(word: '', meaning: ''),
  ),
  itemBuilder: (context, index) {
    return RepaintBoundary(
      child: VocabularyCard(vocab: items[index]),
    );
  },
)
```

---

## 📌 第四阶段：持续优化 (P3) - 持续进行

### 10. 完善文档注释

**任务清单**:
- [ ] 为所有公共类添加 dartdoc 注释
- [ ] 为所有公共方法添加注释
- [ ] 添加使用示例
- [ ] 参数说明
- [ ] 返回值说明

---

### 11. 实现国际化

**任务清单**:
- [ ] 添加 `flutter_localizations` 依赖
- [ ] 创建 `lib/l10n/` 目录
- [ ] 创建 `app_en.arb` (英文)
- [ ] 创建 `app_zh.arb` (中文)
- [ ] 配置 `MaterialApp` 的 `localizationsDelegates`
- [ ] 替换所有硬编码字符串

---

### 12. 性能监控

**任务清单**:
- [ ] 创建 `lib/core/utils/performance_monitor.dart`
- [ ] 添加关键页面的性能监控
- [ ] 添加网络请求耗时统计
- [ ] 使用 Flutter DevTools 分析

---

## 📊 进度追踪

### 完成情况

- [ ] 第一阶段：紧急修复 (0/3)
- [ ] 第二阶段：架构重构 (0/3)
- [ ] 第三阶段：质量提升 (0/3)
- [ ] 第四阶段：持续优化 (0/3)

### 总体进度: 0% (0/12 完成)

---

## 🎯 成功标准

重构完成后应达到：

1. ✅ 无安全隐患（API 密钥通过环境变量管理）
2. ✅ main.dart < 100 行
3. ✅ StatefulWidget / StatelessWidget 比例 < 1:2
4. ✅ 无 print 语句（使用统一日志框架）
5. ✅ 无硬编码颜色（使用主题系统）
6. ✅ 测试覆盖率 > 70%
7. ✅ 代码重复率 < 5%
8. ✅ 所有公共 API 有文档注释
9. ✅ 列表滚动流畅 (60fps)
10. ✅ 应用启动时间 < 2s

---

## 📝 注意事项

### 重构原则

1. **小步快跑**: 每次重构一个小功能，立即测试
2. **保持功能**: 重构不改变功能，只改善结构
3. **及时提交**: 每完成一个任务就提交
4. **充分测试**: 重构后必须通过所有测试
5. **文档同步**: 更新相关文档

### Git 工作流

```bash
# 创建功能分支
git checkout -b refactor/remove-hardcoded-secrets

# 完成任务后提交
git add .
git commit -m "refactor: 移除硬编码的 API 密钥"

# 推送并创建 PR
git push origin refactor/remove-hardcoded-secrets

# 合并到 v0.5.2
git checkout v0.5.2
git merge refactor/remove-hardcoded-secrets
git push origin v0.5.2
```

### 测试检查清单

每次重构后必须检查：
- [ ] 应用能正常启动
- [ ] 课程列表能正常加载
- [ ] Gemini 词典功能正常
- [ ] Supabase 同步正常
- [ ] 所有测试通过
- [ ] 无编译警告

---

## 🔄 回滚计划

如果重构出现问题：

```bash
# 回滚到上一个稳定版本
git checkout v0.5.1

# 或创建修复分支
git checkout -b hotfix/issue-description
```

---

## 📅 里程碑

| 日期 | 里程碑 | 状态 |
|------|--------|------|
| 2025-10-09 | 创建 v0.5.2 分支 | ✅ 完成 |
| 2025-10-10 | 完成第一阶段（P0） | ⏳ 进行中 |
| 2025-10-13 | 完成第二阶段（P1） | 📅 计划中 |
| 2025-10-20 | 完成第三阶段（P2） | 📅 计划中 |
| 2025-10-30 | 发布 v0.5.2 | 📅 计划中 |

---

**创建时间**: 2025年10月9日  
**最后更新**: 2025年10月9日  
**负责人**: 开发团队

