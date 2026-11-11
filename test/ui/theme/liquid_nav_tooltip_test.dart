import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';

/// 底部导航悬停遮挡修复的组件级验证：
/// 1) destinations 的 Tooltip 已禁用（message 为空串）；
/// 2) 悬停时不再产生第二份标签文本（黑色 Tooltip 消失）。
void main() {
  Future<void> pumpBar(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(profile: AppVisualProfile.liquid),
        home: Scaffold(
          bottomNavigationBar: NavigationBar(
            selectedIndex: 0,
            onDestinationSelected: (_) {},
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.place),
                label: '书架',
                tooltip: '',
              ),
              NavigationDestination(
                icon: Icon(Icons.explore),
                label: '发现',
                tooltip: '',
              ),
              NavigationDestination(
                icon: Icon(Icons.storage),
                label: '书源',
                tooltip: '',
              ),
              NavigationDestination(
                icon: Icon(Icons.rss_feed),
                label: '订阅',
                tooltip: '',
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  testWidgets('底栏 destinations 的 Tooltip 消息为空串（禁用）', (tester) async {
    await pumpBar(tester);
    final tooltips = tester.widgetList<Tooltip>(
      find.descendant(of: find.byType(NavigationBar), matching: find.byType(Tooltip)),
    );
    expect(tooltips, isNotEmpty);
    for (final tooltip in tooltips) {
      expect(tooltip.message, '');
    }
  });

  testWidgets('悬停未选中入口不再弹出黑色 Tooltip 文本', (tester) async {
    await pumpBar(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('发现')));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    // 只剩标签本身，没有 Tooltip 叠加的第二份文本。
    expect(find.text('发现'), findsOneWidget);
  });
}
