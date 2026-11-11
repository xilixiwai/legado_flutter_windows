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
    expect(idle, Colors.white.withValues(alpha: .56));

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byType(BookCardSurface)));
    await tester.pumpAndSettle();
    final hovered = cardMaterial(tester).color!;
    expect(hovered, Colors.white.withValues(alpha: .68));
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

  testWidgets('Liquid 选中书卡使用主题色 tint', (tester) async {
    await pumpCard(tester, profile: AppVisualProfile.liquid, selected: true);
    expect(
      cardMaterial(tester).color,
      const Color(0xFF0B6E8F).withValues(alpha: .14),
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
