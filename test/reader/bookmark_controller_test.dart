import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/bookmark.dart';
import 'package:legado_windows/ui/reader/bookmark_controller.dart';

/// ⑦-8 抽出 BookmarkController 时钉住的行为。
/// 现状测试：锁住抽取前 read_page.dart 里的表现。
void main() {
  Bookmark mark({
    int id = 1,
    String chapterName = '第一章',
    int pageIndex = 0,
    String? pagePos,
  }) {
    return Bookmark(
      id: id,
      bookUrl: 'book-1',
      chapterName: chapterName,
      pageIndex: pageIndex,
      pagePos: pagePos,
    );
  }

  ReaderPagePosition pos({
    String chapterName = '第一章',
    int pageIndex = 0,
    int? start,
    int? next,
  }) {
    return ReaderPagePosition(
      chapterName: chapterName,
      pageIndex: pageIndex,
      pageStartOffset: start,
      nextPageStartOffset: next,
    );
  }

  group('pagePos 解析', () {
    test('offset: 前缀解析成字符偏移', () {
      expect(BookmarkController.offsetOf(mark(pagePos: 'offset:1234')), 1234);
      expect(BookmarkController.percentageOf(mark(pagePos: 'offset:1234')), isNull);
    });

    test('裸数字解析成百分比（老书签）', () {
      expect(BookmarkController.percentageOf(mark(pagePos: '0.25')), 0.25);
      expect(BookmarkController.offsetOf(mark(pagePos: '0.25')), isNull);
    });

    test('两个解析器互斥：任何 pagePos 至多得到一种落点', () {
      // requestJump 依赖这条性质，才敢两个都直接赋值、不判优先级。
      for (final p in [null, '', 'offset:1234', 'offset:', 'offset:abc',
                       '0', '0.25', '1', 'abc', '1e3']) {
        final b = mark(pagePos: p);
        final offset = BookmarkController.offsetOf(b);
        final pct = BookmarkController.percentageOf(b);
        expect(offset == null || pct == null, isTrue,
            reason: 'pagePos=$p 同时解析出 offset=$offset 和 pct=$pct');
      }
    });

    test('空值与脏数据都退化成 null', () {
      for (final p in [null, '', 'offset:', 'offset:abc', 'abc']) {
        final b = mark(pagePos: p);
        expect(BookmarkController.offsetOf(b), isNull, reason: 'offset $p');
        if (p != null && p.isNotEmpty && !p.startsWith('offset:')) {
          expect(BookmarkController.percentageOf(b), isNull, reason: 'pct $p');
        }
      }
    });
  });

  group('matches', () {
    test('章节名不同直接不匹配', () {
      final b = mark(chapterName: '第二章', pagePos: 'offset:10');
      expect(BookmarkController.matches(b, pos(start: 0, next: 100)), isFalse);
    });

    test('有 offset 且知道页边界时按区间判断', () {
      final b = mark(pagePos: 'offset:150');
      expect(
        BookmarkController.matches(b, pos(start: 100, next: 200)),
        isTrue,
      );
      expect(
        BookmarkController.matches(b, pos(start: 200, next: 300)),
        isFalse,
      );
    });

    test('区间是左闭右开', () {
      final b = mark(pagePos: 'offset:100');
      expect(BookmarkController.matches(b, pos(start: 100, next: 200)), isTrue);
      final edge = mark(pagePos: 'offset:200');
      expect(
        BookmarkController.matches(edge, pos(start: 100, next: 200)),
        isFalse,
      );
    });

    test('末页没有下一页边界时上界视为无穷远', () {
      final b = mark(pagePos: 'offset:999999');
      expect(BookmarkController.matches(b, pos(start: 100)), isTrue);
    });

    test('没有 offset 的老书签退回比页码', () {
      final b = mark(pageIndex: 3);
      expect(BookmarkController.matches(b, pos(pageIndex: 3)), isTrue);
      expect(BookmarkController.matches(b, pos(pageIndex: 4)), isFalse);
    });

    test('页边界未知（分页还没出来）时也退回比页码', () {
      final b = mark(pageIndex: 3, pagePos: 'offset:150');
      expect(BookmarkController.matches(b, pos(pageIndex: 3)), isTrue);
      expect(BookmarkController.matches(b, pos(pageIndex: 4)), isFalse);
    });
  });

  group('当前页书签状态', () {
    test('初始为空、未加载', () {
      final ctl = BookmarkController();
      expect(ctl.bookmarks, isEmpty);
      expect(ctl.isCurrentPageBookmarked, isFalse);
      expect(ctl.hasLoaded, isFalse);
    });

    test('markLoaded 只是标记，不动列表', () {
      final ctl = BookmarkController();
      ctl.markLoaded();
      expect(ctl.hasLoaded, isTrue);
      expect(ctl.bookmarks, isEmpty);
    });

    test('refreshCurrentPageState 按当前位置重算', () {
      final ctl = BookmarkController();
      ctl.replaceAll([mark(pagePos: 'offset:150')]);

      ctl.refreshCurrentPageState(pos(start: 100, next: 200));
      expect(ctl.isCurrentPageBookmarked, isTrue);

      ctl.refreshCurrentPageState(pos(start: 200, next: 300));
      expect(ctl.isCurrentPageBookmarked, isFalse);
    });

    test('位置为 null（无有效章节）时一律视为无书签', () {
      final ctl = BookmarkController();
      ctl.replaceAll([mark(pageIndex: 0)]);
      ctl.refreshCurrentPageState(pos());
      expect(ctl.isCurrentPageBookmarked, isTrue);

      ctl.refreshCurrentPageState(null);
      expect(ctl.isCurrentPageBookmarked, isFalse);
    });

    test('replaceAll 默认不动图标状态，传参才改', () {
      final ctl = BookmarkController();
      ctl.replaceAll([mark(pageIndex: 0)]);
      ctl.refreshCurrentPageState(pos());
      expect(ctl.isCurrentPageBookmarked, isTrue);

      // 删了别的书签，当前页状态不该被顺手清掉
      ctl.replaceAll([mark(id: 2, pageIndex: 0)]);
      expect(ctl.isCurrentPageBookmarked, isTrue);

      ctl.replaceAll(const [], currentPageBookmarked: false);
      expect(ctl.isCurrentPageBookmarked, isFalse);
    });

    test('bookmarkOnCurrentPage 返回落在本页的那一条', () {
      final ctl = BookmarkController();
      final target = mark(id: 7, pagePos: 'offset:150');
      ctl.replaceAll([mark(id: 6, pagePos: 'offset:50'), target]);

      final found = ctl.bookmarkOnCurrentPage(pos(start: 100, next: 200));
      expect(found?.id, target.id);
      expect(ctl.bookmarkOnCurrentPage(pos(start: 300, next: 400)), isNull);
    });
  });

  group('跳转落点', () {
    test('没有待跳转时返回 null', () {
      final ctl = BookmarkController();
      expect(ctl.hasPendingJump, isFalse);
      expect(ctl.takeJumpTarget(0), isNull);
    });

    test('有 offset 的书签交还 offset，不给百分比', () {
      final ctl = BookmarkController();
      ctl.requestJump(chapterIndex: 2, bookmark: mark(pagePos: 'offset:800'));
      expect(ctl.hasPendingJump, isTrue);

      final target = ctl.takeJumpTarget(2);
      expect(target?.offset, 800);
      expect(target?.percentage, isNull);
    });

    test('老书签交还百分比', () {
      final ctl = BookmarkController();
      ctl.requestJump(chapterIndex: 2, bookmark: mark(pagePos: '0.5'));

      final target = ctl.takeJumpTarget(2);
      expect(target?.offset, isNull);
      expect(target?.percentage, 0.5);
    });

    test('取过一次就清掉，不会跳第二次', () {
      final ctl = BookmarkController();
      ctl.requestJump(chapterIndex: 2, bookmark: mark(pagePos: 'offset:800'));

      expect(ctl.takeJumpTarget(2)?.offset, 800);
      expect(ctl.hasPendingJump, isFalse);
      expect(ctl.takeJumpTarget(2), isNull);
    });

    test('章节对不上：返回 null 但同样清掉 pending', () {
      final ctl = BookmarkController();
      ctl.requestJump(chapterIndex: 2, bookmark: mark(pagePos: 'offset:800'));

      // 加载完成的是第 5 章，不是待跳转的第 2 章
      expect(ctl.takeJumpTarget(5), isNull);
      // pending 已清 —— 抽取前那三个字段就是在分支末尾无条件清的
      expect(ctl.hasPendingJump, isFalse);
    });

    test('书签没有位置信息：返回 null 但也清掉 pending', () {
      final ctl = BookmarkController();
      ctl.requestJump(chapterIndex: 2, bookmark: mark(pagePos: null));
      expect(ctl.hasPendingJump, isTrue);

      expect(ctl.takeJumpTarget(2), isNull);
      expect(ctl.hasPendingJump, isFalse);
    });

    test('重复 requestJump 用最后一次的落点', () {
      final ctl = BookmarkController();
      ctl.requestJump(chapterIndex: 1, bookmark: mark(pagePos: 'offset:100'));
      ctl.requestJump(chapterIndex: 3, bookmark: mark(pagePos: 'offset:900'));

      expect(ctl.takeJumpTarget(3)?.offset, 900);
      expect(ctl.hasPendingJump, isFalse);
    });
  });
}
