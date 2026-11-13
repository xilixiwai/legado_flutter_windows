import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/utils/path_utils.dart';

import 'epub_html_link_compatibility_test.dart' show makeEpub;

class _ObservedFile implements File {
  final File file;
  final Future<String> Function(File) read;
  _ObservedFile(this.file, this.read);
  @override
  String get path => file.path;
  @override
  File get absolute => file.absolute;
  @override
  Future<bool> exists() => file.exists();
  @override
  Future<FileStat> stat() => file.stat();
  @override
  Future<String> readAsString({Encoding encoding = utf8}) => read(file);
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError(invocation.memberName.toString());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late AppDatabase db;
  late LocalBookReaderService reader;
  late File file, cache;
  late Book book;
  const all = ChapterInfo(title: 'all', startByte: 0, endByte: 100000);
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('epub-session-');
    PathUtils.init(projectRoot: dir.path);
    PathUtils.usePrivateStorage(false);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    reader = LocalBookReaderService(db);
    file = await makeEpub(dir);
    book = (await EpubParser().parse(file)).book;
    cache = File(PathUtils.getEpubCachePath(book.bookUrl));
  });
  tearDown(() async {
    reader.releaseEpubSession();
    await db.close();
    PathUtils.usePrivateStorage(false);
    PathUtils.init();
    await dir.delete(recursive: true);
  });

  Future<T> observe<T>(
    Future<T> Function() body,
    Future<String> Function(File) read,
  ) {
    final parentZone = Zone.current;
    return IOOverrides.runZoned(
      body,
      createFile: (path) {
        final original = parentZone.run(() => File(path));
        return path == cache.path ? _ObservedFile(original, read) : original;
      },
    );
  }

  test('并发与连续读章只读一次全文，释放后重新读取', () async {
    var reads = 0;
    await observe(
      () async {
        final values = await Future.wait(
          List.generate(
            20,
            (_) => reader.readChapterContent(book, all, silent: true),
          ),
        );
        expect(values.every((v) => v == values.first), isTrue);
        expect(values.first, contains('合成正文'));
        await reader.readChapterContent(book, all);
        expect(reads, 1);
        reader.releaseEpubSession();
        await reader.readChapterContent(book, all);
        expect(reads, 2);
      },
      (f) {
        reads++;
        return f.readAsString();
      },
    );
  });

  test('释放不被正在读取的旧任务重新填充', () async {
    final started = Completer<void>();
    final hold = Completer<String>();
    var reads = 0;
    final original = await cache.readAsString();
    await observe(
      () async {
        final first = reader.readChapterContent(book, all);
        await started.future;
        reader.releaseEpubSession();
        hold.complete(original);
        expect(await first, original);
        expect(await reader.readChapterContent(book, all), original);
        expect(reads, 2);
      },
      (f) {
        reads++;
        if (reads == 1) {
          started.complete();
          return hold.future;
        }
        return f.readAsString();
      },
    );
  });

  test('超预算全文仍可读但不在会话中保留', () async {
    final large = 'x' * (48 * 1024 * 1024 + 1);
    var reads = 0;
    await observe(
      () async {
        expect(await reader.readChapterContent(book, all), 'x' * 100000);
        expect(await reader.readChapterContent(book, all), 'x' * 100000);
        expect(reads, 2);
      },
      (_) async {
        reads++;
        return large;
      },
    );
  });

  test('缓存修改、删除和源书更新仍失效并受控重建', () async {
    final before = await reader.readChapterContent(book, all);
    await cache.writeAsString(before.replaceAll('合成正文', '改变正文'));
    await cache.setLastModified(DateTime(2030));
    expect(await reader.readChapterContent(book, all), contains('改变正文'));
    await cache.delete();
    expect(await reader.readChapterContent(book, all), before);
    await makeEpub(
      dir,
      extraDocuments: {
        'Text/part0023.xhtml': '<body><p>源文件变更后重新解析的新内容。</p></body>',
      },
    );
    expect(await reader.readChapterContent(book, all), contains('新内容'));
    await file.delete();
    expect(
      await reader.readChapterContent(book, all),
      startsWith('file not found'),
    );
  });

  test('公共私密切换及不同书籍不会交叉复用', () async {
    final public = await reader.readChapterContent(book, all);
    PathUtils.usePrivateStorage(true);
    await EpubParser().parse(file);
    final private = File(PathUtils.getEpubCachePath(book.bookUrl));
    await private.writeAsString(public.replaceAll('合成正文', '私密正文'));
    expect(await reader.readChapterContent(book, all), contains('私密正文'));
    PathUtils.usePrivateStorage(false);
    expect(await reader.readChapterContent(book, all), public);
    final otherDir = await Directory('${dir.path}/other').create();
    final otherFile = await makeEpub(
      otherDir,
      extraDocuments: {'Text/part0023.xhtml': '<body><p>其他书籍正文。</p></body>'},
    );
    final other = await EpubParser().parse(otherFile);
    expect(await reader.readChapterContent(other.book, all), contains('其他书籍'));
    expect(await reader.readChapterContent(book, all), public);
  });

  test('坐标截断、越界、代理对和搜索快照保持原语义', () async {
    await cache.writeAsString('甲𠮷😀乙');
    expect(
      await reader.readChapterContent(
        book,
        const ChapterInfo(title: '', startByte: 1, endByte: 5),
      ),
      '𠮷😀',
    );
    expect(
      await reader.readChapterContent(
        book,
        const ChapterInfo(title: '', startByte: 6, endByte: 99),
      ),
      '',
    );
    expect(
      await reader.readChapterContent(
        book,
        const ChapterInfo(title: '', startByte: -1, endByte: 5),
      ),
      startsWith('读取失败:'),
    );
    expect(
      (await reader.createEpubSearchSnapshot(book))!.readChapter(all),
      await reader.readChapterContent(book, all),
    );
  });
}
