import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_english_learning/core/mixins/loading_state_mixin.dart';

// 测试用的简单 Widget
class TestWidget extends StatefulWidget {
  const TestWidget({super.key});

  @override
  State<TestWidget> createState() => TestWidgetState();
}

class TestWidgetState extends State<TestWidget> with LoadingStateMixin {
  String? testData;

  Future<void> loadData() async {
    await executeWithLoading(() async {
      await Future.delayed(const Duration(milliseconds: 100));
      testData = 'Test Data';
    });
  }

  Future<void> loadDataWithError() async {
    await executeWithLoading(
      () async {
        await Future.delayed(const Duration(milliseconds: 100));
        throw Exception('Test Error');
      },
      errorPrefix: 'Loading failed',
    );
  }

  @override
  Widget build(BuildContext context) {
    return buildContentWrapper(
      content: Text('Content: $testData'),
      hasData: testData != null,
      loadingMessage: 'Loading...',
      emptyMessage: 'No data',
      errorTitle: 'Error',
      onRetry: loadData,
    );
  }
}

void main() {
  group('LoadingStateMixin - 状态管理', () {
    testWidgets('初始状态应该是非加载状态', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TestWidget())),
      );

      final state = tester.state<TestWidgetState>(find.byType(TestWidget));
      expect(state.isLoading, false);
      expect(state.errorMessage, isEmpty);
    });

    testWidgets('setLoading 应该更新加载状态', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TestWidget())),
      );

      final state = tester.state<TestWidgetState>(find.byType(TestWidget));
      
      state.setLoading(true);
      await tester.pump();
      expect(state.isLoading, true);
      
      state.setLoading(false);
      await tester.pump();
      expect(state.isLoading, false);
    });

    testWidgets('setError 应该设置错误信息并停止加载', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TestWidget())),
      );

      final state = tester.state<TestWidgetState>(find.byType(TestWidget));
      
      state.setLoading(true);
      await tester.pump();
      expect(state.isLoading, true);
      
      state.setError('Test error');
      await tester.pump();
      expect(state.isLoading, false);
      expect(state.errorMessage, 'Test error');
    });

    testWidgets('clearError 应该清空错误信息', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TestWidget())),
      );

      final state = tester.state<TestWidgetState>(find.byType(TestWidget));
      
      state.setError('Test error');
      await tester.pump();
      expect(state.errorMessage, 'Test error');
      
      state.clearError();
      await tester.pump();
      expect(state.errorMessage, isEmpty);
    });

    testWidgets('setLoading(true) 应该清空错误信息', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TestWidget())),
      );

      final state = tester.state<TestWidgetState>(find.byType(TestWidget));
      
      state.setError('Test error');
      await tester.pump();
      expect(state.errorMessage, 'Test error');
      
      state.setLoading(true);
      await tester.pump();
      expect(state.errorMessage, isEmpty);
    });
  });

  group('LoadingStateMixin - executeWithLoading', () {
    testWidgets('成功执行应该正确管理加载状态', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TestWidget())),
      );

      final state = tester.state<TestWidgetState>(find.byType(TestWidget));
      
      expect(state.isLoading, false);
      
      final future = state.loadData();
      await tester.pump();
      expect(state.isLoading, true);
      
      await future;
      await tester.pump();
      expect(state.isLoading, false);
      expect(state.errorMessage, isEmpty);
      expect(state.testData, 'Test Data');
    });

    testWidgets('失败执行应该设置错误信息', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TestWidget())),
      );

      final state = tester.state<TestWidgetState>(find.byType(TestWidget));
      
      await state.loadDataWithError();
      await tester.pump();
      
      expect(state.isLoading, false);
      expect(state.errorMessage, contains('Loading failed'));
      expect(state.errorMessage, contains('Test Error'));
    });

    testWidgets('失败执行应该调用 onError 回调', (tester) async {
      String? errorMsg;
      
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TestWidget())),
      );

      final state = tester.state<TestWidgetState>(find.byType(TestWidget));
      
      await state.executeWithLoading(
        () async => throw Exception('Test'),
        onError: (error) => errorMsg = error,
      );
      
      expect(errorMsg, isNotNull);
      expect(errorMsg, contains('Test'));
    });
  });

  group('LoadingStateMixin - UI 组件', () {
    testWidgets('buildLoadingIndicator 应该显示加载指示器', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TestWidgetState().buildLoadingIndicator(
                message: 'Test Loading',
              ),
            ),
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Test Loading'), findsOneWidget);
    });

    testWidgets('buildErrorIndicator 应该显示错误信息', (tester) async {
      var retryPressed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                final state = TestWidgetState();
                state.setError('Test Error Message');
                return state.buildErrorIndicator(
                  title: 'Error Title',
                  onRetry: () => retryPressed = true,
                );
              },
            ),
          ),
        ),
      );

      expect(find.text('Error Title'), findsOneWidget);
      expect(find.text('Test Error Message'), findsOneWidget);
      expect(find.text('重试'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);

      await tester.tap(find.text('重试'));
      expect(retryPressed, true);
    });

    testWidgets('buildEmptyIndicator 应该显示空数据提示', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TestWidgetState().buildEmptyIndicator(
                message: 'No Data Available',
                icon: Icons.inbox,
              ),
            ),
          ),
        ),
      );

      expect(find.text('No Data Available'), findsOneWidget);
      expect(find.byIcon(Icons.inbox), findsOneWidget);
    });

    testWidgets('buildContentWrapper 在加载时应该显示加载指示器', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TestWidget())),
      );

      final state = tester.state<TestWidgetState>(find.byType(TestWidget));
      state.setLoading(true);
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Loading...'), findsOneWidget);
    });

    testWidgets('buildContentWrapper 有错误时应该显示错误指示器', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TestWidget())),
      );

      final state = tester.state<TestWidgetState>(find.byType(TestWidget));
      state.setError('Test Error');
      await tester.pump();

      expect(find.text('Error'), findsOneWidget);
      expect(find.text('Test Error'), findsOneWidget);
      expect(find.text('重试'), findsOneWidget);
    });

    testWidgets('buildContentWrapper 无数据时应该显示空数据指示器', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TestWidget())),
      );

      await tester.pump();

      expect(find.text('No data'), findsOneWidget);
    });

    testWidgets('buildContentWrapper 有数据时应该显示内容', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TestWidget())),
      );

      final state = tester.state<TestWidgetState>(find.byType(TestWidget));
      await state.loadData();
      await tester.pumpAndSettle();

      expect(find.text('Content: Test Data'), findsOneWidget);
    });
  });

  group('LoadingStateMixin - 边缘情况', () {
    testWidgets('executeWithLoading 返回值应该正确', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TestWidget())),
      );

      final state = tester.state<TestWidgetState>(find.byType(TestWidget));
      
      final result = await state.executeWithLoading<String>(() async {
        return 'Success';
      });
      
      expect(result, 'Success');
    });

    testWidgets('executeWithLoading 失败时返回 null', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TestWidget())),
      );

      final state = tester.state<TestWidgetState>(find.byType(TestWidget));
      
      final result = await state.executeWithLoading<String>(() async {
        throw Exception('Error');
      });
      
      expect(result, isNull);
    });

    testWidgets('多次调用 setLoading 应该正确工作', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TestWidget())),
      );

      final state = tester.state<TestWidgetState>(find.byType(TestWidget));
      
      state.setLoading(true);
      await tester.pump();
      expect(state.isLoading, true);
      
      state.setLoading(true);
      await tester.pump();
      expect(state.isLoading, true);
      
      state.setLoading(false);
      await tester.pump();
      expect(state.isLoading, false);
    });
  });
}

