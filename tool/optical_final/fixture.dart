// Real production widgets with in-memory data; no user data or network.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:legado_windows/data/database/app_database.dart'
    hide Book, BookSource;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/data/entities/search_book.dart';
import 'package:legado_windows/providers/book_detail_provider.dart';
import 'package:legado_windows/providers/chapter_provider.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/book_source_provider.dart';
import 'package:legado_windows/providers/search_provider.dart';
import 'package:legado_windows/providers/subscription_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import '../optical_business/fixture.dart';

const finalBook = Book(
  bookUrl: 'https://fixture.invalid/final/book',
  tocUrl: 'https://fixture.invalid/final/toc',
  origin: 'https://fixture.invalid/source/0',
  originName: '山海书库',
  name: '山海之间：沿着水岸寻找群山的回声',
  author: '一位名字很长的作者 · 山海行旅记录者',
  kind: '文学 / 自然 / 旅行',
  intro: '从平静的水面出发，沿着山间的小径走向远方。这是一段关于自然、人文与日常阅读的旅程。清晨的微光映在水岸，远山在薄雾中渐渐清晰。',
  wordCount: '125万字',
  latestChapterTitle: '第二百四十章 山海与水岸之间的漫长旅程',
  durChapterTitle: '第三章 水岸微光',
  durChapterIndex: 3,
  totalChapterNum: 240,
);
final finalChapters = List.generate(
  240,
  (i) => BookChapter(
    url: 'https://fixture.invalid/chapter/$i',
    baseUrl: 'https://fixture.invalid',
    bookUrl: finalBook.bookUrl,
    index: i,
    isVolume: i % 30 == 0,
    title: i % 30 == 0 ? '卷 · 山海与远方' : '第$i章 水岸微光与群山之间的漫长旅程',
    isVip: i == 4,
    isPay: i == 5,
    wordCount: '3200',
  ),
);

class DetailFixture extends BookDetailProvider {
  DetailFixture(super.db);
  String mode = 'normal';
  Book displayedBook = finalBook;
  void presentBook(Book value) {
    displayedBook = value;
    notifyListeners();
  }

  @override
  Book? get book => mode == 'normal' ? displayedBook : null;
  @override
  Future<void> loadBookInfo({
    required SearchBook searchBook,
    BookSource? source,
  }) async {
    notifyListeners();
  }

  @override
  bool get isLoading => mode == 'loading';
  @override
  String? get errorMessage => mode == 'error' ? '加载失败：隔离网络不可用' : null;
  @override
  BookSource? get source =>
      BookSource(bookSourceUrl: finalBook.origin, bookSourceName: '山海书库');
}

class ChaptersFixture extends ChapterProvider {
  ChaptersFixture(super.db);
  String mode = 'normal';
  @override
  List<BookChapter> get rawChapters => mode == 'normal' ? finalChapters : [];
  @override
  List<BookChapter> get chapters =>
      isAscending ? rawChapters : rawChapters.reversed.toList();
  @override
  bool get isLoading => mode == 'loading';
  @override
  String? get errorMessage => mode == 'error' ? '章节加载失败：隔离网络不可用' : null;
  @override
  ChapterStateModel getState(String bookUrl) => mode == 'normal'
      ? ChapterStateModel.success(finalChapters)
      : ChapterStateModel.idle();
  @override
  Future<void> checkCacheStatus() async {}
  @override
  bool isChapterCached(String url) => !url.endsWith('/4');
}

class FinalFixture extends BusinessFixture {
  late DetailFixture detail;
  late ChaptersFixture chapters;
  @override
  Future<void> initialize(AppVisualProfile profile, bool dark) async {
    await super.initialize(profile, dark);
    detail = DetailFixture(db);
    chapters = ChaptersFixture(db);
  }

  Widget page(Widget home) => MultiProvider(
    providers: [
      Provider<AppDatabase>.value(value: db),
      ChangeNotifierProvider<PrivacyModeProvider>.value(value: privacy),
      ChangeNotifierProvider<ReadConfigProvider>.value(value: config),
      ChangeNotifierProvider<BookSourceProvider>.value(value: sources),
      ChangeNotifierProvider<BookshelfProvider>.value(value: shelf),
      ChangeNotifierProvider<SearchProvider>.value(value: search),
      ChangeNotifierProvider<SubscriptionProvider>.value(value: subscriptions),
      ChangeNotifierProvider<BookDetailProvider>.value(value: detail),
      ChangeNotifierProvider<ChapterProvider>.value(value: chapters),
    ],
    child: Consumer<ReadConfigProvider>(
      builder: (_, c, child) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(profile: c.appVisualProfile),
        darkTheme: AppTheme.dark(profile: c.appVisualProfile),
        themeMode: c.isAppDarkMode ? ThemeMode.dark : ThemeMode.light,
        themeAnimationDuration: Duration.zero,
        home: home,
      ),
    ),
  );
  @override
  Future<void> dispose() async {
    detail.dispose();
    chapters.dispose();
    await super.dispose();
  }
}
