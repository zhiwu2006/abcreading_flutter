# 测试策略与实施指南

## 📅 创建日期
2025年10月9日

---

## 🎯 目标

建立全面的测试体系，确保代码质量和功能稳定性。

**目标覆盖率**: 70%+

---

## 📊 当前状况

### 现有测试

| 测试文件 | 测试数量 | 状态 | 覆盖范围 |
|---------|---------|------|----------|
| widget_test.dart | 1 | ✅ 通过 | 基本冒烟测试 |
| dictionary_test.dart | 3 | ✅ 通过 | 字典服务 |
| simple_dictionary_test.dart | 1 | ✅ 通过 | 简单字典 |

**总计**: 5 个测试全部通过

### 测试覆盖率（估算）

- **models/**: ~30%
- **services/**: ~15%  
- **providers/**: ~0%
- **presentation/**: ~5%
- **utils/**: ~0%

**总体覆盖率**: ~10%

**差距**: 需要增加 60% 覆盖率

---

## 🧪 测试分类

### 1. 单元测试（Unit Tests）

测试单个函数、类或方法的独立功能。

**优先级**: 🔥🔥🔥 最高

**覆盖目标**: Models, Services, Utils

### 2. Widget 测试（Widget Tests）

测试 Widget 的行为和交互。

**优先级**: 🔥🔥 高

**覆盖目标**: 通用组件, 独立页面组件

### 3. 集成测试（Integration Tests）

测试多个组件协同工作。

**优先级**: 🔥 中

**覆盖目标**: 关键业务流程

---

## 📋 测试优先级规划

### P0 - 核心业务逻辑（必测）

#### 1. Models 测试

##### Lesson Model
**文件**: `test/models/lesson_test.dart`

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_english_learning/models/lesson.dart';

void main() {
  group('Lesson Model Tests', () {
    test('should create lesson from JSON', () {
      final json = {
        'lesson': 1,
        'title': 'Test Lesson',
        'content': 'Sample content',
        'vocabulary': [],
        'sentences': [],
        'questions': [],
      };
      
      final lesson = Lesson.fromJson(json);
      
      expect(lesson.lesson, 1);
      expect(lesson.title, 'Test Lesson');
      expect(lesson.content, 'Sample content');
    });
    
    test('should convert lesson to JSON', () {
      final lesson = Lesson(
        lesson: 1,
        title: 'Test',
        content: 'Content',
        vocabulary: [],
        sentences: [],
        questions: [],
      );
      
      final json = lesson.toJson();
      
      expect(json['lesson'], 1);
      expect(json['title'], 'Test');
    });
    
    test('should validate lesson data', () {
      expect(() => Lesson(
        lesson: -1, // 无效课程编号
        title: '',  // 空标题
        content: '',
        vocabulary: [],
        sentences: [],
        questions: [],
      ), throwsAssertionError);
    });
  });
}
```

**覆盖率目标**: 80%+

##### Vocabulary Model
**文件**: `test/models/vocabulary_test.dart`

```dart
void main() {
  group('Vocabulary Model Tests', () {
    test('should create vocabulary from JSON', () { ... });
    test('should validate word format', () { ... });
    test('should handle empty meaning', () { ... });
  });
}
```

##### Question Model
**文件**: `test/models/question_test.dart`

```dart
void main() {
  group('Question Model Tests', () {
    test('should create question from JSON', () { ... });
    test('should validate answer is one of options', () { ... });
    test('should check correct answer', () { ... });
  });
}
```

---

#### 2. Services 测试

##### LessonManagerService
**文件**: `test/services/lesson_manager_test.dart`

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_english_learning/services/lesson_manager.dart';
import 'package:mockito/mockito.dart';

void main() {
  group('LessonManagerService Tests', () {
    late LessonManagerService lessonManager;
    
    setUp(() {
      lessonManager = LessonManagerService.instance;
    });
    
    test('should load lessons from default data', () async {
      final lessons = await lessonManager.getAllLessons();
      expect(lessons, isNotEmpty);
    });
    
    test('should get lesson by number', () async {
      final lesson = await lessonManager.getLessonByNumber(1);
      expect(lesson, isNotNull);
      expect(lesson?.lesson, 1);
    });
    
    test('should return null for non-existent lesson', () async {
      final lesson = await lessonManager.getLessonByNumber(9999);
      expect(lesson, isNull);
    });
    
    test('should cache lessons correctly', () async {
      await lessonManager.getAllLessons();
      final cachedLessons = await lessonManager.getAllLessons();
      expect(cachedLessons, isNotEmpty);
    });
  });
}
```

##### TTSService
**文件**: `test/services/tts_service_test.dart`

```dart
void main() {
  group('TTSService Tests', () {
    test('should initialize TTS', () async { ... });
    test('should speak text', () async { ... });
    test('should stop speaking', () async { ... });
    test('should adjust speech rate', () async { ... });
  });
}
```

##### SyncProgressService
**文件**: `test/services/sync_progress_service_test.dart`

```dart
void main() {
  group('SyncProgressService Tests', () {
    test('should save progress', () async { ... });
    test('should load progress', () async { ... });
    test('should calculate progress percentage', () async { ... });
    test('should sync to cloud', () async { ... });
  });
}
```

---

#### 3. Providers 测试

##### AppProvider
**文件**: `test/providers/app_provider_test.dart`

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_english_learning/providers/app_provider.dart';

void main() {
  group('AppProvider Tests', () {
    late AppProvider provider;
    
    setUp(() {
      provider = AppProvider();
    });
    
    test('should have initial state', () {
      expect(provider.isLoading, false);
      expect(provider.errorMessage, isNull);
    });
    
    test('should notify listeners on state change', () {
      var notified = false;
      provider.addListener(() {
        notified = true;
      });
      
      provider.setLoading(true);
      
      expect(notified, true);
      expect(provider.isLoading, true);
    });
    
    test('should set error message', () {
      provider.setError('Test error');
      expect(provider.errorMessage, 'Test error');
    });
  });
}
```

---

### P1 - 工具类（重要）

#### Utils 测试

##### Cache Utils
**文件**: `test/utils/cache_utils_test.dart`

```dart
void main() {
  group('Cache Utils Tests', () {
    test('should save and load cache', () async { ... });
    test('should clear cache', () async { ... });
    test('should expire old cache', () async { ... });
  });
}
```

---

### P2 - 通用组件（建议）

#### Common Widgets 测试

##### AppSnackBar
**文件**: `test/presentation/widgets/common/app_snackbar_test.dart`

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_english_learning/presentation/widgets/common/app_snackbar.dart';

void main() {
  group('AppSnackBar Tests', () {
    testWidgets('should show success snackbar', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  AppSnackBar.showSuccess(context, 'Success message');
                },
                child: const Text('Show'),
              ),
            ),
          ),
        ),
      );
      
      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();
      
      expect(find.text('Success message'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
    });
    
    testWidgets('should show error snackbar', (tester) async { ... });
  });
}
```

##### AppDialog
**文件**: `test/presentation/widgets/common/app_dialog_test.dart`

```dart
void main() {
  group('AppDialog Tests', () {
    testWidgets('should show confirm dialog', (tester) async { ... });
    testWidgets('should return true on confirm', (tester) async { ... });
    testWidgets('should return false on cancel', (tester) async { ... });
  });
}
```

---

## 🛠️ 测试工具和依赖

### pubspec.yaml

```yaml
dev_dependencies:
  flutter_test:
    sdk: flutter
  mockito: ^5.4.0        # Mock 框架
  build_runner: ^2.4.0   # 代码生成
  test: ^1.24.0          # Dart 测试框架
  integration_test:
    sdk: flutter         # 集成测试
  flutter_lints: ^2.0.0  # Lint 规则
```

### 安装

```bash
flutter pub add dev:mockito
flutter pub add dev:build_runner
```

---

## 📝 测试模板

### 基础单元测试模板

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_english_learning/path/to/your/file.dart';

void main() {
  group('YourClass Tests', () {
    // 可选：测试前设置
    setUp(() {
      // 初始化代码
    });
    
    // 可选：测试后清理
    tearDown(() {
      // 清理代码
    });
    
    test('should do something specific', () {
      // Arrange（准备）
      final instance = YourClass();
      
      // Act（执行）
      final result = instance.method();
      
      // Assert（断言）
      expect(result, expectedValue);
    });
    
    test('should handle edge case', () {
      // ...
    });
  });
}
```

### Widget 测试模板

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_english_learning/presentation/widgets/your_widget.dart';

void main() {
  group('YourWidget Tests', () {
    testWidgets('should display correctly', (tester) async {
      // Arrange
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: YourWidget(),
          ),
        ),
      );
      
      // Act
      await tester.pump();
      
      // Assert
      expect(find.byType(YourWidget), findsOneWidget);
      expect(find.text('Expected Text'), findsOneWidget);
    });
    
    testWidgets('should respond to user interaction', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: YourWidget(),
        ),
      );
      
      // 模拟点击
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();
      
      // 验证结果
      expect(find.text('Clicked'), findsOneWidget);
    });
  });
}
```

### Mock 服务测试模板

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:flutter_english_learning/services/your_service.dart';

// 生成 Mock 类
@GenerateMocks([YourService])
import 'your_test.mocks.dart';

void main() {
  group('YourClass with Mock Tests', () {
    late MockYourService mockService;
    late YourClass classUnderTest;
    
    setUp(() {
      mockService = MockYourService();
      classUnderTest = YourClass(service: mockService);
    });
    
    test('should call service method', () async {
      // Arrange
      when(mockService.getData())
          .thenAnswer((_) async => 'test data');
      
      // Act
      final result = await classUnderTest.fetchData();
      
      // Assert
      expect(result, 'test data');
      verify(mockService.getData()).called(1);
    });
  });
}
```

---

## 🚀 实施步骤

### 第 1 阶段: 核心测试（1-2天）

1. ✅ **Models 测试** - 3-4小时
   - Lesson, Vocabulary, Question, Sentence models
   
2. ✅ **关键 Services 测试** - 4-5小时
   - LessonManagerService
   - SyncProgressService
   - EnhancedDictionaryService

**预期覆盖率**: 40-50%

### 第 2 阶段: 扩展测试（2-3天）

3. ✅ **Providers 测试** - 2-3小时
   - AppProvider
   
4. ✅ **Utils 测试** - 2-3小时
   - Cache utils, logger, etc.

5. ✅ **通用组件测试** - 3-4小时
   - AppSnackBar, AppDialog, AppLoading

**预期覆盖率**: 60-70%

### 第 3 阶段: 完善测试（可选）

6. ⚠️ **页面组件测试** - 4-5小时
   - 主要页面的 Widget 测试
   
7. ⚠️ **集成测试** - 3-4小时
   - 关键业务流程

**预期覆盖率**: 70-80%

---

## 📊 运行测试

### 运行所有测试

```bash
flutter test
```

### 运行特定测试文件

```bash
flutter test test/models/lesson_test.dart
```

### 运行覆盖率报告

```bash
flutter test --coverage
genhtml coverage/lcov.info -o coverage/html
open coverage/html/index.html
```

### 持续集成（CI）

```yaml
# .github/workflows/test.yml
name: Tests

on: [push, pull_request]

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v2
      - uses: subosito/flutter-action@v2
      - run: flutter pub get
      - run: flutter test --coverage
      - run: flutter analyze
```

---

## 💡 测试最佳实践

### ✅ 推荐做法

1. **AAA 模式** - Arrange, Act, Assert
2. **一个测试一个断言** - 保持测试简单
3. **测试名称清晰** - 说明测试内容
4. **使用 setUp/tearDown** - 避免重复代码
5. **测试边界情况** - null, empty, 极值
6. **Mock 外部依赖** - 隔离测试

### ❌ 避免做法

1. **测试实现细节** - 测试行为而非实现
2. **测试太复杂** - 单个测试过长
3. **依赖测试顺序** - 每个测试独立
4. **忽略异步测试** - 使用 async/await
5. **硬编码数据** - 使用测试数据工厂

---

## 📈 测试覆盖率目标

| 模块 | 当前 | 目标 | 优先级 |
|------|------|------|--------|
| models/ | 30% | 80% | 🔥🔥🔥 |
| services/ | 15% | 70% | 🔥🔥🔥 |
| providers/ | 0% | 70% | 🔥🔥 |
| utils/ | 0% | 60% | 🔥🔥 |
| presentation/widgets/common/ | 0% | 70% | 🔥 |
| presentation/pages/ | 5% | 40% | 🔥 |

**总体目标**: 70%+

---

## 🎯 总结

### 当前状态

✅ 5 个基础测试全部通过  
⚠️ 覆盖率约 10%  
❌ 距离目标 70% 还有很大差距  

### 推荐方案

**方案 A**: 立即实施（推荐）
- 按阶段执行测试编写
- 预计 4-7 天完成
- 达到 70% 覆盖率

**方案 B**: 渐进式实施
- 每次添加新功能时同步编写测试
- 逐步提升覆盖率
- 较长时间达标

**方案 C**: 仅核心测试
- 只测试最关键的业务逻辑
- 快速达到 40-50% 覆盖率
- 风险: 未达标

### 建议

由于测试覆盖率 70% 是一个较高的要求，且需要大量时间投入，建议：

1. **优先完成 P0 测试**（Models + 关键 Services）
2. **创建测试基础设施**（Mock, CI/CD）
3. **逐步增加测试**（随新功能开发）
4. **定期审查覆盖率**（每周/每月）

---

## 🔗 相关资源

- [Flutter Testing Documentation](https://docs.flutter.dev/testing)
- [Mockito Package](https://pub.dev/packages/mockito)
- [Test Package](https://pub.dev/packages/test)
- [REFACTORING_PLAN_V0.5.2.md](REFACTORING_PLAN_V0.5.2.md)

---

**创建时间**: 2025年10月9日  
**最后更新**: 2025年10月9日  
**状态**: ✅ P2-2 策略文档完成（待实际编写测试）

