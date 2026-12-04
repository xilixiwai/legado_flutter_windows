import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/source/book_source_edit_page.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('月隐山海编辑页不重复绘制主导航并保留五个标签和校验', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(profile: AppVisualProfile.moonHiddenSea),
        home: const BookSourceEditPage(),
      ),
    );

    expect(find.text('Legado Windows 阅读器'), findsNothing);
    expect(find.text('书架'), findsNothing);
    expect(find.text('发现'), findsNothing);
    expect(find.text('统计'), findsNothing);
    expect(find.text('主菜单'), findsNothing);
    expect(find.text('添加书源'), findsOneWidget);
    expect(find.text('基本信息'), findsOneWidget);
    expect(find.byTooltip('返回'), findsOneWidget);
    expect(find.text('保存'), findsOneWidget);
    expect(find.byType(Tab), findsNWidgets(5));
    expect(find.text('书源URL *', findRichText: true), findsOneWidget);

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('请输入书源URL'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('book-source-edit-tab-1')));
    await tester.pumpAndSettle();
    expect(find.text('搜索URL'), findsOneWidget);

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('其他主题继续使用原编辑页结构', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(profile: AppVisualProfile.quietLibrary),
        home: const BookSourceEditPage(),
      ),
    );

    expect(find.byType(AppBar), findsOneWidget);
    expect(find.text('添加书源'), findsOneWidget);
    expect(find.byType(Tab), findsNWidgets(5));
  });

  testWidgets('窄窗和150%文字缩放下标签可滚动', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(640, 800);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(profile: AppVisualProfile.moonHiddenSea),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: const BookSourceEditPage(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final diagnosticTab = find.byKey(const ValueKey('book-source-edit-tab-4'));
    await tester.ensureVisible(diagnosticTab);
    await tester.tap(diagnosticTab);
    await tester.pumpAndSettle();
    expect(find.text('规则配置状态'), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
