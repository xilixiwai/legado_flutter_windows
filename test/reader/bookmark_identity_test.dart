import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/bookmark.dart';
import 'package:legado_windows/ui/reader/bookmark_controller.dart';

void main() {
  const bookUrl = 'local://identity.txt';
  Bookmark mark(String url, {String name = '重复章', String book = bookUrl}) =>
      Bookmark(
        bookUrl: book,
        chapterUrl: url,
        chapterName: name,
        pagePos: 'offset:40',
      );
  BookmarkChapterIdentity chapter(
    String url,
    String raw, {
    String? display,
    bool volume = false,
  }) => BookmarkChapterIdentity(
    url: url,
    rawName: raw,
    displayName: display ?? raw,
    isVolume: volume,
  );

  final lookup = BookmarkChapterLookup(bookUrl, [
    chapter('$bookUrl#chapter=0', '序章', display: '显示序章'),
    chapter('$bookUrl#chapter=1', '重复章'),
    chapter('$bookUrl#chapter=2', '重复章'),
    chapter('$bookUrl#chapter=3', '原名', display: '替换名'),
    chapter('$bookUrl#chapter=4', '卷标题', volume: true),
  ]);

  test('同名章节按完整身份定位，显示名改变不影响', () {
    expect(lookup.resolve(mark('$bookUrl#chapter=2')), 2);
    expect(lookup.resolve(mark('$bookUrl#chapter=3', name: '过期显示名')), 3);
    expect(lookup.resolve(mark('$bookUrl#chapter=2', book: 'another')), isNull);
  });

  test('旧空地址/标题地址只在原始名和显示名并集唯一时回退', () {
    expect(lookup.resolve(mark('', name: '序章')), 0);
    expect(lookup.resolve(mark('显示序章', name: '显示序章')), 0);
    expect(lookup.resolve(mark('原名', name: '原名')), 3);
    expect(lookup.resolve(mark('', name: '替换名')), 3);
    expect(lookup.resolve(mark('重复章')), isNull);
    expect(lookup.resolve(mark('重复章', name: '重复章')), isNull);
  });

  test('显式失效地址即使有同名章也不回退，不读取其它书地址后缀', () {
    expect(lookup.resolve(mark('$bookUrl#chapter=99', name: '序章')), isNull);
    expect(
      lookup.resolve(mark('local://other.txt#chapter=0', name: '序章')),
      isNull,
    );
  });

  test('卷地址和卷标题不把原offset套到子章', () {
    expect(lookup.resolve(mark('$bookUrl#chapter=4', name: '卷标题')), isNull);
    expect(lookup.resolve(mark('', name: '卷标题')), isNull);
  });

  test('原始名与另一章显示名交叉碰撞也拒绝猜章', () {
    final crossed = BookmarkChapterLookup(bookUrl, [
      chapter('a', '交叉名', display: '甲'),
      chapter('b', '乙', display: '交叉名'),
    ]);
    expect(crossed.resolve(mark('', name: '交叉名')), isNull);
    expect(crossed.resolve(mark('b', name: '交叉名')), 1);
    expect(crossed.resolve(mark('', name: '甲')), 0);
  });

  test('重复URL不当成唯一身份，卷与正文共享URL也不误跳', () {
    final duplicate = BookmarkChapterLookup(bookUrl, [
      chapter('same', '甲', volume: true),
      chapter('same', '乙'),
    ]);
    expect(duplicate.resolve(mark('same', name: '乙')), isNull);
  });

  test('当前页状态按身份隔离，并保持UTF16左闭右开区间', () {
    final b = mark('$bookUrl#chapter=2');
    ReaderPagePosition pos(int i, {int start = 0}) => ReaderPagePosition(
      chapterName: '重复章',
      chapters: lookup,
      chapterIndex: i,
      pageIndex: 0,
      pageStartOffset: start,
      nextPageStartOffset: 80,
    );
    expect(BookmarkController.matches(b, pos(1)), isFalse);
    expect(BookmarkController.matches(b, pos(2)), isTrue);
    expect(BookmarkController.matches(b, pos(2, start: 41)), isFalse);
    expect(BookmarkController.matches(mark(''), pos(1)), isFalse);
    expect(BookmarkController.matches(mark('重复章'), pos(2)), isFalse);
    expect(
      BookmarkController.matches(
        mark('$bookUrl#chapter=1', book: 'other'),
        pos(1),
      ),
      isFalse,
    );
  });

  test('URL精确优先在跳转与页状态一致，标题碰巧为另一章URL不误取消', () {
    final crossed = BookmarkChapterLookup(bookUrl, [
      chapter('https://x/a', '甲'),
      chapter('https://x/b', 'https://x/a'),
    ]);
    final b = mark('https://x/a', name: 'https://x/a');
    expect(crossed.resolve(b), 0);
    expect(
      BookmarkController.matches(
        b,
        ReaderPagePosition(
          chapterName: 'https://x/a',
          chapters: crossed,
          chapterIndex: 1,
          pageIndex: 0,
        ),
      ),
      isFalse,
    );
    final duplicate = BookmarkChapterLookup(bookUrl, [
      chapter('a', '甲'),
      chapter('a', '乙'),
    ]);
    expect(
      BookmarkController.matches(
        mark('a'),
        ReaderPagePosition(
          chapterName: '甲',
          chapters: duplicate,
          chapterIndex: 0,
          pageIndex: 0,
        ),
      ),
      isFalse,
    );
  });

  test('唯一旧标题仍能匹配页码或裸百分比记录，不重写原记录', () {
    final old = mark('原名', name: '原名').copyWith(pagePos: '0.5', pageIndex: 3);
    final pos = ReaderPagePosition(
      chapterName: '替换名',
      chapters: lookup,
      chapterIndex: 3,
      pageIndex: 3,
    );
    expect(BookmarkController.matches(old, pos), isTrue);
    expect(BookmarkController.percentageOf(old), 0.5);
    expect(old.chapterUrl, '原名');
  });
}
