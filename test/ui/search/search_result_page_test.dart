import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/search/search_result_page.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';

void main() {
  testWidgets('shows a clear empty state after a completed search', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SearchResultPage(results: [], hasMore: false)),
      ),
    );

    expect(find.text('未找到匹配书籍'), findsOneWidget);
    expect(find.byIcon(Icons.search_off), findsOneWidget);
  });

  testWidgets('shows the search error without returning to discovery', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SearchResultPage(
            results: [],
            hasMore: false,
            errorMessage: '搜索失败: 网络连接超时',
          ),
        ),
      ),
    );

    expect(find.text('搜索失败'), findsOneWidget);
    expect(find.text('搜索失败: 网络连接超时'), findsOneWidget);
  });

  testWidgets('uses Chinese tooltip for the back-to-search button', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SearchResultPage(
            results: const [],
            hasMore: false,
            onBack: () {},
          ),
        ),
      ),
    );

    expect(find.byTooltip('返回搜索'), findsOneWidget);
    expect(find.byTooltip('Back to search'), findsNothing);
  });

  testWidgets('Moon bright scene backs empty results locally', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(profile: AppVisualProfile.moonHiddenSea),
        home: MoonSceneScope(
          needsTextBacking: true,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Colors.white),
              Scaffold(body: SearchResultPage(results: [], hasMore: false)),
            ],
          ),
        ),
      ),
    );

    expect(find.text('未找到匹配书籍'), findsOneWidget);
    final panel = tester.widget<MoonGlassPanel>(find.byType(MoonGlassPanel));
    expect(
      panel.fill,
      const MoonThemeTokens(dark: false, lightScene: true).textScrim,
    );
    expect(tester.takeException(), isNull);
  });
}
