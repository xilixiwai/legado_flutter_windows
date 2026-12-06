import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/model/book_reading_progress.dart';
import 'package:legado_windows/ui/bookshelf/moon_book_card.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:legado_windows/utils/source_type_utils.dart';

void main() {
  Future<void> mount(
    WidgetTester tester,
    Book book, {
    int? effectiveChapterIndex,
    bool dark = false,
    double textScale = 1,
    VoidCallback? onTap,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildMoonTheme(dark ? Brightness.dark : Brightness.light),
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
            child: Center(
              child: SizedBox(
                width: 160,
                height: 240,
                child: MoonBookCard(
                  book: book,
                  effectiveChapterIndex: effectiveChapterIndex,
                  cover: const ColoredBox(color: Color(0xFF456789)),
                  selected: false,
                  selectionMode: false,
                  online: book.origin != 'local',
                  manga: SourceTypeUtils.hasBookType(
                    book,
                    SourceTypeUtils.bookTypeImage,
                  ),
                  onTap: onTap ?? () {},
                  onLongPress: () {},
                  onSecondaryTap: () {},
                  onSelect: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  const book = Book(
    bookUrl: 'test:book',
    origin: 'local',
    name: '进度书籍',
    author: '作者',
  );

  testWidgets('unreliable totals hide both the bar and percentage', (
    tester,
  ) async {
    for (final total in [0, -1]) {
      await mount(
        tester,
        book.copyWith(totalChapterNum: total, durChapterIndex: 10),
      );
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.textContaining('%'), findsNothing);
      expect(find.text('进度书籍'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('positive progress below one percent displays <1%', (
    tester,
  ) async {
    await mount(
      tester,
      book.copyWith(totalChapterNum: 3000, durChapterIndex: 1),
    );
    expect(find.text('<1%'), findsOneWidget);
    expect(find.text('0%'), findsNothing);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      closeTo(1 / 3000, 0.0000001),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('near-finished and stale positions cap the bar and text at 99%', (
    tester,
  ) async {
    for (final index in [995, 999, 1000, 9999]) {
      await mount(
        tester,
        book.copyWith(totalChapterNum: 1000, durChapterIndex: index),
      );
      expect(find.text('99%'), findsOneWidget);
      expect(find.text('100%'), findsNothing);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        0.99,
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'a directory with volumes uses the effective position without changing the book',
    (tester) async {
      final chapterProgress = ChapterProgress.fromEntries(const [
        (index: 0, isVolume: true),
        (index: 1, isVolume: false),
        (index: 2, isVolume: true),
        (index: 3, isVolume: false),
        (index: 4, isVolume: false),
      ]);
      final positioned = book.copyWith(
        totalChapterNum: chapterProgress.total,
        durChapterIndex: 3,
      );
      await mount(
        tester,
        positioned,
        effectiveChapterIndex: chapterProgress.effectiveIndexFor(
          positioned.durChapterIndex,
        ),
      );
      expect(find.text('33%'), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        closeTo(1 / 3, 0.000001),
      );
      expect(
        tester
            .widget<MoonBookCard>(find.byType(MoonBookCard))
            .book
            .durChapterIndex,
        3,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final media in [
    (
      name: '本地小说',
      origin: 'local',
      type: SourceTypeUtils.bookTypeText,
      url: 'local:novel',
    ),
    (
      name: '在线小说',
      origin: 'online',
      type: SourceTypeUtils.bookTypeText,
      url: 'https://example.test/book',
    ),
    (
      name: '漫画',
      origin: 'online',
      type: SourceTypeUtils.bookTypeImage,
      url: 'https://example.test/comic',
    ),
    (
      name: '音频',
      origin: 'online',
      type: SourceTypeUtils.bookTypeAudio,
      url: 'https://example.test/audio',
    ),
    (
      name: '视频',
      origin: 'online',
      type: SourceTypeUtils.bookTypeText,
      url: 'https://example.test/video/series',
    ),
  ]) {
    testWidgets('${media.name} uses catalog progress without body caches', (
      tester,
    ) async {
      var taps = 0;
      await mount(
        tester,
        Book(
          bookUrl: media.url,
          name: media.name,
          origin: media.origin,
          type: media.type,
          totalChapterNum: 20,
          durChapterIndex: 4,
        ),
        onTap: () => taps++,
        dark: true,
        textScale: 1.25,
      );
      expect(find.text('20%'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(MoonBookCard));
      expect(taps, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
