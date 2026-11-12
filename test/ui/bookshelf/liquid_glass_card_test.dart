import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/bookshelf/book_card_surface.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';

Future<void> pumpCard(
  WidgetTester tester, {
  required AppVisualProfile profile,
  bool selected = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: profile == AppVisualProfile.liquid
          ? AppTheme.light(profile: AppVisualProfile.liquid)
          : AppTheme.light(),
      home: Center(
        child: SizedBox(
          width: 160,
          height: 220,
          child: BookCardSurface(
            selected: selected,
            onTap: () {},
            onLongPress: () {},
            onSecondaryTap: () {},
            child: const ColoredBox(color: Colors.red),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Material cardMaterial(WidgetTester tester) {
  return tester.widget<Material>(
    find
        .descendant(of: find.byType(BookCardSurface), matching: find.byType(Material))
        .first,
  );
}

void main() {
  testWidgets('Liquid 书卡使用半透明玻璃填充，悬停原位增强', (tester) async {
    await pumpCard(tester, profile: AppVisualProfile.liquid);
    final idle = cardMaterial(tester).color!;
    expect(idle.a, lessThan(1));
    expect(idle, Colors.white.withValues(alpha: .40));

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byType(BookCardSurface)));
    await tester.pumpAndSettle();
    final hovered = cardMaterial(tester).color!;
    expect(hovered, Colors.white.withValues(alpha: .58));
    expect(hovered.a, lessThan(1));

    // 悬停反馈不依赖不透明墨水层：InkWell overlay 为透明。
    final ink = tester.widget<InkWell>(
      find.descendant(of: find.byType(BookCardSurface), matching: find.byType(InkWell)),
    );
    expect(
      ink.overlayColor,
      isA<WidgetStatePropertyAll<Color?>>().having(
        (p) => p.value,
        'value',
        Colors.transparent,
      ),
    );
  });

  testWidgets('Liquid 书卡渲染受光膜、三向棱边与底部内影层', (tester) async {
    await pumpCard(tester, profile: AppVisualProfile.liquid);
    final tokens =
        AppTheme.light(profile: AppVisualProfile.liquid)
            .extension<AppLiquidTokens>()!;
    // 受光膜：顶 42% 渐隐（白 26% → 0），与底部内影（bottomCenter 起）区分。
    final sheen = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(BookCardSurface),
        matching: find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).gradient is LinearGradient &&
              ((w.decoration as BoxDecoration).gradient! as LinearGradient)
                      .begin ==
                  Alignment.topCenter,
        ),
      ),
    );
    final sheenGradient =
        (sheen.decoration as BoxDecoration).gradient! as LinearGradient;
    expect(sheenGradient.stops, [0, .42]);
    expect(sheenGradient.colors.first, Colors.white.withValues(alpha: .26));
    // 底部内影：白 7% 压在内容之下（红盒之下不可见，但层存在）。
    expect(tokens.cardBottomInnerShadow, Colors.black.withValues(alpha: .07));
    // 棱边层：顶棱/左棱/右棱三个 1px 容器（本版本 Container 会把
    // height/width 并入 constraints，故仅按 color 匹配）。
    final edges = tester.widgetList<Container>(
      find.descendant(
        of: find.byType(BookCardSurface),
        matching: find.byWidgetPredicate(
          (w) => w is Container && w.color != null,
        ),
      ),
    );
    final edgeColors = edges.map((c) => c.color).toSet();
    expect(edgeColors, containsAll(<Color?>[
      tokens.cardTopEdgeLine,
      tokens.cardLeftEdge,
      tokens.cardRightEdge,
    ]));
  });

  testWidgets('Liquid 选中书卡使用主题色 tint', (tester) async {
    await pumpCard(tester, profile: AppVisualProfile.liquid, selected: true);
    expect(
      cardMaterial(tester).color,
      const Color(0xFF0B6E8F).withValues(alpha: .17),
    );
  });

  testWidgets('静水书房 B 书卡保持原不透明平面', (tester) async {
    await pumpCard(tester, profile: AppVisualProfile.quietLibrary);
    final material = cardMaterial(tester);
    expect(material.color!.a, 1.0);
    expect(material.color, AppTheme.light().colorScheme.surface);

    // 悬停仍为原不透明填充（ThemeData.hoverColor 改半透明后由显式常量承担）。
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byType(BookCardSurface)));
    await tester.pumpAndSettle();
    expect(cardMaterial(tester).color, AppTheme.flatCardHoverLight);
    expect(cardMaterial(tester).color!.a, 1.0);
  });
}
