import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/model/local_book/epub_open_worker.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/utils/path_utils.dart';
import 'package:path/path.dart' as p;

// Whole parse, target-first session and worker must agree before conversion.
// Every output belongs to a fresh explicit temporary project root.
class _Entry {
  final String title;
  final String href;
  final List<_Entry> children;

  const _Entry(this.title, this.href, [this.children = const []]);
}

typedef _Shape = ({String title, bool volume, int level, String? parent});

class _Checked {
  final List<EpubChapterRecord> records;
  final List<String> converted;
  final List<String> cached;

  const _Checked(this.records, this.converted, this.cached);
}

String _xml(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _html(String body) =>
    '<html xmlns="http://www.w3.org/1999/xhtml"><body>$body</body></html>';

String _visible(String text) => EpubContentMarker.stripForDisplay(text).trim();

List<_Shape> _shape(List<EpubChapterRecord> records) => [
  for (final record in records)
    (
      title: record.title,
      volume: record.isVolume,
      level: record.level,
      parent: record.parentId,
    ),
];

Archive _archive({
  required bool nav,
  required List<_Entry> entries,
  required Map<String, String> documents,
  Map<String, String> styles = const {},
  bool image = false,
}) {
  final archive = Archive()
    ..addFile(
      ArchiveFile.string('META-INF/container.xml', '''
<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
<rootfiles><rootfile full-path="OEBPS/content.opf"
 media-type="application/oebps-package+xml"/></rootfiles></container>'''),
    );
  final names = documents.keys.toList();
  archive.addFile(
    ArchiveFile.string('OEBPS/content.opf', '''
<package xmlns="http://www.idpf.org/2007/opf" version="${nav ? '3.0' : '2.0'}">
<metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
<dc:title>父目录正文回归</dc:title></metadata><manifest>
${nav ? '<item id="toc" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>' : '<item id="toc" href="toc.ncx" media-type="application/x-dtbncx+xml"/>'}
${[for (var i = 0; i < names.length; i++) '<item id="d$i" href="${_xml(names[i])}" media-type="application/xhtml+xml"/>'].join('\n')}
${[for (var i = 0; i < styles.length; i++) '<item id="s$i" href="${_xml(styles.keys.elementAt(i))}" media-type="text/css"/>'].join('\n')}
${image ? '<item id="image" href="images/dot.png" media-type="image/png"/>' : ''}
</manifest><spine${nav ? '' : ' toc="toc"'}>
${[for (var i = 0; i < names.length; i++) '<itemref idref="d$i"/>'].join('\n')}
</spine></package>'''),
  );
  if (nav) {
    String item(_Entry entry) =>
        '<li><a href="${_xml(entry.href)}">${_xml(entry.title)}</a>'
        '${entry.children.isEmpty ? '' : '<ol>${entry.children.map(item).join()}</ol>'}'
        '</li>';
    archive.addFile(
      ArchiveFile.string('OEBPS/nav.xhtml', '''
<html xmlns="http://www.w3.org/1999/xhtml"
 xmlns:epub="http://www.idpf.org/2007/ops"><body><nav epub:type="toc"><ol>
${entries.map(item).join()}
</ol></nav></body></html>'''),
    );
  } else {
    var serial = 0;
    String item(_Entry entry) {
      final id = ++serial;
      return '<navPoint id="n$id" playOrder="$id">'
          '<navLabel><text>${_xml(entry.title)}</text></navLabel>'
          '<content src="${_xml(entry.href)}"/>'
          '${entry.children.map(item).join()}</navPoint>';
    }

    archive.addFile(
      ArchiveFile.string('OEBPS/toc.ncx', '''
<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">
<navMap>${entries.map(item).join()}</navMap></ncx>'''),
    );
  }
  for (final document in documents.entries) {
    archive.addFile(
      ArchiveFile.string('OEBPS/${document.key}', document.value),
    );
  }
  for (final style in styles.entries) {
    archive.addFile(ArchiveFile.string('OEBPS/${style.key}', style.value));
  }
  if (image) {
    final bytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAIAAAABCAYAAAD0In+KAAAADUlEQVR42mNk+M/wHwAF/gL+Jb4XWQAAAABJRU5ErkJggg==',
    );
    archive.addFile(ArchiveFile('OEBPS/images/dot.png', bytes.length, bytes));
  }
  return archive;
}

Future<_Checked> _checkParseAndSession(File file, List<_Shape> expected) async {
  final bookUrl = 'local://${file.path}';
  final parsed = await EpubParser().parse(file);
  expect(
    parsed.book.totalChapterNum,
    expected.where((chapter) => !chapter.volume).length,
    reason: '书架总章数仅含可读正文，纯结构父目录不计入',
  );
  final cache = File(PathUtils.getEpubCachePath(bookUrl));
  final originalBytes = await cache.readAsBytes();
  final originalText = utf8.decode(originalBytes);
  final originalMeta =
      jsonDecode(
            await File(PathUtils.getEpubCacheMetaPath(bookUrl)).readAsString(),
          )
          as Map<String, dynamic>;
  final whole = [
    for (final chapter in parsed.chapters)
      EpubChapterRecord(
        title: chapter.title,
        startIndex: chapter.startIndex,
        endIndex: chapter.endIndex,
        isVolume: chapter.isVolume,
        level: chapter.level,
        parentId: chapter.parentId,
      ),
  ];
  final session = (await EpubParseSession.open(file, bookUrl))!;
  var finished = false;
  try {
    // Assert before convertChapter: a correct final flag alone is insufficient.
    final initial = session.plans;
    expect(_shape(initial), expected, reason: '首次 plans 的正文/结构身份');
    expect(_shape(whole), expected, reason: '整体 parse 的正文/结构身份');
    expect(
      initial.every((c) => c.startIndex == -1 && c.endIndex == -1),
      isTrue,
    );
    final converted = List<String>.filled(initial.length, '');
    // Target-first conversion must not change any chapter's classification.
    for (final i in [
      initial.length - 1,
      for (var i = 0; i < initial.length - 1; i++) i,
    ]) {
      converted[i] = await session.convertChapter(i);
    }
    expect(_shape(session.plans), _shape(initial));
    final buffer = StringBuffer();
    await session.beginStreamingCommit();
    for (var i = 0; i < initial.length; i++) {
      final offsets = EpubParser.appendChapterText(
        buffer,
        initial[i].title,
        converted[i],
      );
      expect(offsets, (whole[i].startIndex, whole[i].endIndex));
      expect(
        session.appendChapterToCache(initial[i].title, converted[i]),
        offsets,
      );
    }
    expect(buffer.toString(), originalText, reason: '正文按原顺序重组且不重叠');
    await session.finishBuild();
    finished = true;
    expect(await cache.readAsBytes(), originalBytes);
    expect(
      jsonDecode(
        await File(PathUtils.getEpubCacheMetaPath(bookUrl)).readAsString(),
      ),
      originalMeta,
      reason: '不改变缓存格式、源指纹或图片数量',
    );
    expect(await EpubParser.isCacheValid(file, bookUrl), isTrue);
    return _Checked(whole, converted, [
      for (final record in whole)
        originalText.substring(record.startIndex, record.endIndex),
    ]);
  } finally {
    if (!finished) await session.abortStreamingCommit();
    await session.close();
  }
}

void main() {
  late Directory root;
  late String previousRoot;
  late bool previousPrivate;

  setUp(() async {
    previousRoot = PathUtils.projectRoot;
    previousPrivate = PathUtils.isUsingPrivateStorage;
    root = await Directory.systemTemp.createTemp('epub-parent-238-');
    PathUtils.init(projectRoot: root.path);
    PathUtils.usePrivateStorage(false);
    // ensureDirectories has a process-wide ready flag: create these explicitly.
    await Directory(PathUtils.logDir).create(recursive: true);
    await Directory(PathUtils.cacheDir).create(recursive: true);
  });

  tearDown(() async {
    PathUtils.init(projectRoot: previousRoot);
    PathUtils.usePrivateStorage(previousPrivate);
    expect(
      p.isWithin(
        p.canonicalize(Directory.systemTemp.path),
        p.canonicalize(root.path),
      ),
      isTrue,
    );
    if (await root.exists()) await root.delete(recursive: true);
  });

  Future<File> write(Archive archive) async {
    final file = File(p.join(root.path, 'parent.epub'));
    await file.writeAsBytes(ZipEncoder().encode(archive), flush: true);
    return file;
  }

  for (final nav in [false, true]) {
    final format = nav ? 'NAV' : 'NCX';

    test('$format 独立父文档及嵌套父项正文可读，层级与 parentId 保持', () async {
      final file = await write(
        _archive(
          nav: nav,
          entries: const [
            _Entry('第一卷', 'volume.xhtml', [
              _Entry('第一部', 'part.xhtml', [_Entry('第一章', 'one.xhtml')]),
              _Entry('第二章', 'two.xhtml'),
            ]),
          ],
          documents: {
            'volume.xhtml': _html('<h1>第一卷</h1><p>父卷独立正文。</p>'),
            'part.xhtml': _html('<h1>第一部</h1><p>嵌套父项独立正文。</p>'),
            'one.xhtml': _html('<h2>第一章</h2><p>第一章独立正文。</p>'),
            'two.xhtml': _html('<h2>第二章</h2><p>第二章独立正文。</p>'),
          },
        ),
      );
      final checked = await _checkParseAndSession(file, const [
        (title: '第一卷', volume: false, level: 0, parent: null),
        (title: '第一部', volume: false, level: 1, parent: 'epub-toc-0'),
        (title: '第一章', volume: false, level: 3, parent: 'epub-toc-1'),
        (title: '第二章', volume: false, level: 2, parent: 'epub-toc-0'),
      ]);
      final bodies = ['父卷独立正文。', '嵌套父项独立正文。', '第一章独立正文。', '第二章独立正文。'];
      for (var i = 0; i < bodies.length; i++) {
        expect(_visible(checked.converted[i]), contains(bodies[i]));
        expect(bodies.where(checked.cached[i].contains), [bodies[i]]);
      }
    });

    test('$format 同一 XHTML 的父正文到首子锚点正确切片，无遗漏或重复', () async {
      final file = await write(
        _archive(
          nav: nav,
          entries: const [
            _Entry('片段卷', 'all.xhtml#volume', [
              _Entry('第一章', 'all.xhtml#one'),
              _Entry('第二章', 'all.xhtml#two'),
            ]),
          ],
          documents: {
            'all.xhtml': _html(
              '<section id="volume"><h1>片段卷</h1><p>父片段正文。</p>'
              '<h2 id="one">第一章</h2><p>首子片段正文。</p>'
              '<h2 id="two">第二章</h2><p>次子片段正文。</p></section>',
            ),
          },
        ),
      );
      final checked = await _checkParseAndSession(file, const [
        (title: '片段卷', volume: false, level: 0, parent: null),
        (title: '第一章', volume: false, level: 2, parent: 'epub-toc-0'),
        (title: '第二章', volume: false, level: 2, parent: 'epub-toc-0'),
      ]);
      final tokens = ['父片段正文。', '首子片段正文。', '次子片段正文。'];
      for (var i = 0; i < tokens.length; i++) {
        expect(_visible(checked.converted[i]), contains(tokens[i]));
        for (var j = 0; j < tokens.length; j++) {
          expect(checked.cached[i].split(tokens[j]).length - 1, i == j ? 1 : 0);
        }
      }
    });

    test('$format 纯标题、空白、锚点及无正文结构父项继续为卷', () async {
      final file = await write(
        _archive(
          nav: nav,
          entries: const [
            _Entry('标题卷', 'title.xhtml', [_Entry('标题卷子章', 'tc.xhtml')]),
            _Entry('空白卷', 'blank.xhtml', [_Entry('空白卷子章', 'bc.xhtml')]),
            _Entry('锚点卷', 'anchor.xhtml', [_Entry('锚点卷子章', 'ac.xhtml')]),
            _Entry('结构卷', 'same.xhtml#volume', [
              _Entry('结构卷子章', 'same.xhtml#child'),
            ]),
          ],
          documents: {
            'title.xhtml': _html(
              '<h1><span>标题</span>卷</h1><a id="title-end"></a>',
            ),
            'tc.xhtml': _html('<p>标题卷子章正文。</p>'),
            'blank.xhtml': _html(' \n\t&#160; '),
            'bc.xhtml': _html('<p>空白卷子章正文。</p>'),
            'anchor.xhtml': _html('<a id="a"></a><span id="b"> </span>'),
            'ac.xhtml': _html('<p>锚点卷子章正文。</p>'),
            'same.xhtml': _html(
              '<section id="volume"><a id="empty"></a> \n'
              '<h2 id="child">结构卷子章</h2><p>结构卷子章正文。</p></section>',
            ),
          },
        ),
      );
      final checked = await _checkParseAndSession(file, const [
        (title: '标题卷', volume: true, level: 0, parent: null),
        (title: '标题卷子章', volume: false, level: 2, parent: 'epub-toc-0'),
        (title: '空白卷', volume: true, level: 0, parent: null),
        (title: '空白卷子章', volume: false, level: 2, parent: 'epub-toc-2'),
        (title: '锚点卷', volume: true, level: 0, parent: null),
        (title: '锚点卷子章', volume: false, level: 2, parent: 'epub-toc-4'),
        (title: '结构卷', volume: true, level: 0, parent: null),
        (title: '结构卷子章', volume: false, level: 2, parent: 'epub-toc-6'),
      ]);
      for (final i in [0, 2, 4, 6]) {
        expect(_visible(checked.cached[i]), checked.records[i].title);
        expect(checked.cached[i], isNot(contains('子章正文')));
      }
      expect(_visible(checked.converted[0]), '标题卷');
      for (final i in [2, 4, 6]) {
        expect(_visible(checked.converted[i]), isEmpty);
      }
    });

    test('$format 父项只有标题和有效图片时仍可阅读', () async {
      final file = await write(
        _archive(
          nav: nav,
          image: true,
          entries: const [
            _Entry('插图卷', 'image.xhtml', [_Entry('插图卷子章', 'child.xhtml')]),
          ],
          documents: {
            'image.xhtml': _html('<h1>插图卷</h1><img src="images/dot.png"/>'),
            'child.xhtml': _html('<p>插图卷子章正文。</p>'),
          },
        ),
      );
      final checked = await _checkParseAndSession(file, const [
        (title: '插图卷', volume: false, level: 0, parent: null),
        (title: '插图卷子章', volume: false, level: 2, parent: 'epub-toc-0'),
      ]);
      final images = EpubImageMarker.extract(checked.cached[0]);
      expect(images, hasLength(1));
      expect((images.single.width, images.single.height), (2, 1));
      expect(await File(images.single.path).exists(), isTrue);
      expect(EpubImageMarker.extract(checked.cached[1]), isEmpty);
      expect(checked.cached[0], isNot(contains('子章正文')));
    });

    test('$format 不同或较短的实际标题不能当成父TOC的纯标题', () async {
      final file = await write(
        _archive(
          nav: nav,
          entries: const [
            _Entry('第一卷', 'short.xhtml', [_Entry('首子章', 'one.xhtml')]),
            _Entry('第二卷', 'other.xhtml', [_Entry('次子章', 'two.xhtml')]),
          ],
          documents: {
            'short.xhtml': _html('<h1>第一</h1>'),
            'one.xhtml': _html('<p>首子章正文。</p>'),
            'other.xhtml': _html('<h1>另一篇独立标题</h1>'),
            'two.xhtml': _html('<p>次子章正文。</p>'),
          },
        ),
      );
      final checked = await _checkParseAndSession(file, const [
        (title: '第一卷', volume: false, level: 0, parent: null),
        (title: '首子章', volume: false, level: 2, parent: 'epub-toc-0'),
        (title: '第二卷', volume: false, level: 0, parent: null),
        (title: '次子章', volume: false, level: 2, parent: 'epub-toc-2'),
      ]);
      expect(_visible(checked.converted[0]), '第一');
      expect(_visible(checked.converted[2]), '另一篇独立标题');
    });

    test('$format 父项也包含中间spine及首子文档锚点前的正文', () async {
      final file = await write(
        _archive(
          nav: nav,
          entries: const [
            _Entry('跨篇卷', 'parent.xhtml', [_Entry('首子章', 'child.xhtml#child')]),
          ],
          documents: {
            'parent.xhtml': _html('<h1>跨篇卷</h1>'),
            'middle.xhtml': _html('<p>中间spine独立正文。</p>'),
            'child.xhtml': _html(
              '<p>首子文档锚前正文。</p><h2 id="child">首子章</h2>'
              '<p>首子章锚后正文。</p>',
            ),
          },
        ),
      );
      final checked = await _checkParseAndSession(file, const [
        (title: '跨篇卷', volume: false, level: 0, parent: null),
        (title: '首子章', volume: false, level: 2, parent: 'epub-toc-0'),
      ]);
      for (final token in ['中间spine独立正文。', '首子文档锚前正文。']) {
        expect(checked.cached[0].split(token), hasLength(2));
        expect(checked.cached[1], isNot(contains(token)));
      }
      expect(checked.cached[0], isNot(contains('首子章锚后正文。')));
      expect(checked.cached[1].split('首子章锚后正文。'), hasLength(2));
    });

    test('$format 只有首子文档锚前有正文时父项仍可阅读', () async {
      final file = await write(
        _archive(
          nav: nav,
          entries: const [
            _Entry('锚前卷', 'parent.xhtml', [_Entry('子章', 'child.xhtml#child')]),
          ],
          documents: {
            'parent.xhtml': _html('<h1>锚前卷</h1>'),
            'child.xhtml': _html(
              '<p>仅此锚前文字属于父正文。</p><h2 id="child">子章</h2>'
              '<p>锚后文字属于子章。</p>',
            ),
          },
        ),
      );
      final checked = await _checkParseAndSession(file, const [
        (title: '锚前卷', volume: false, level: 0, parent: null),
        (title: '子章', volume: false, level: 2, parent: 'epub-toc-0'),
      ]);
      expect(checked.cached[0].split('仅此锚前文字属于父正文。'), hasLength(2));
      expect(checked.cached[0], isNot(contains('锚后文字属于子章。')));
      expect(checked.cached[1], isNot(contains('仅此锚前文字属于父正文。')));
    });

    test('$format 纯标题的编码空白、隐藏内容及缺失普通图片不算正文', () async {
      final file = await write(
        _archive(
          nav: nav,
          entries: const [
            _Entry('有 空白卷', 'parent.xhtml', [_Entry('子章', 'child.xhtml')]),
          ],
          documents: {
            'parent.xhtml': _html(
              '<style>.gone {display:none}</style>'
              '<h1>有&amp;nbsp;空白卷</h1><h2 class="gone">隐藏标题</h2>'
              '<p hidden="hidden">隐藏正文</p>'
              '<p style="display:none">隐藏段落</p>'
              '<img src="missing.png" alt="普通缺失图片不渲染替代字"/>',
            ),
            'child.xhtml': _html('<p>子章正文。</p>'),
          },
        ),
      );
      final checked = await _checkParseAndSession(file, const [
        (title: '有 空白卷', volume: true, level: 0, parent: null),
        (title: '子章', volume: false, level: 2, parent: 'epub-toc-0'),
      ]);
      expect(_visible(checked.converted[0]), '有 空白卷');
      expect(checked.cached[0], isNot(contains('隐藏')));
      expect(checked.cached[0], isNot(contains('普通缺失')));
    });

    test('$format 普通正文遵守CSS级联与祖先隐藏，父项分类和转换一致', () async {
      String styled(String body) => '''
<html xmlns="http://www.w3.org/1999/xhtml"><head>
<link rel="stylesheet" href="styles/visibility.css"/>
<style>.local-gone {display:none}</style></head><body>$body</body></html>''';
      final file = await write(
        _archive(
          nav: nav,
          entries: const [
            _Entry('隐藏正文卷', 'hidden.xhtml', [_Entry('隐藏卷子章', 'one.xhtml')]),
            _Entry('可见正文卷', 'visible.xhtml', [_Entry('可见卷子章', 'two.xhtml')]),
          ],
          documents: {
            'hidden.xhtml': styled('''
<h1>隐藏正文卷</h1><p class="gone">HIDDEN_EXTERNAL</p>
<p><span class="local-gone">HIDDEN_EMBEDDED_INLINE</span></p>
<div class="gone" id="hidden-ancestor"><p style="display:block">HIDDEN_CHILD</p>
<img src="images/dot.png"/><a href="#forbidden">HIDDEN_LINK</a></div>
<p style="display:none">HIDDEN_INLINE</p>
<p class="must-hide" style="display:block">HIDDEN_IMPORTANT</p>
<p hidden="hidden" class="shown">HIDDEN_ATTRIBUTE</p>'''),
            'one.xhtml': _html('<p>FIRST_CHILD_VISIBLE</p>'),
            'visible.xhtml': styled('''
<h1>可见正文卷</h1>
<p class="shown" style="display:none">VISIBLE_CSS_IMPORTANT</p>
<p class="gone" style="display:block!important">VISIBLE_INLINE_IMPORTANT</p>
<p style="display:none;display:block">VISIBLE_LAST_DECLARATION</p>
<div id="original-tree"><p class="gone">HIDDEN_TREE_FIRST</p>
<p>VISIBLE_TREE_SECOND</p><p>VISIBLE_TREE_THIRD</p></div>'''),
            'two.xhtml': _html('<p>SECOND_CHILD_VISIBLE</p>'),
          },
          styles: const {
            'styles/visibility.css': '''
.gone {display:none} .must-hide {display:none!important}
.shown {display:block!important}
#original-tree > p:first-child {display:none}''',
          },
          image: true,
        ),
      );
      final checked = await _checkParseAndSession(file, const [
        (title: '隐藏正文卷', volume: true, level: 0, parent: null),
        (title: '隐藏卷子章', volume: false, level: 2, parent: 'epub-toc-0'),
        (title: '可见正文卷', volume: false, level: 0, parent: null),
        (title: '可见卷子章', volume: false, level: 2, parent: 'epub-toc-2'),
      ]);
      for (final text in [...checked.converted, ...checked.cached]) {
        expect(text, isNot(contains('HIDDEN_')));
      }
      expect(_visible(checked.converted[0]), '隐藏正文卷');
      expect(EpubImageMarker.extract(checked.converted[0]), isEmpty);
      expect(
        checked.converted[0],
        isNot(
          contains(EpubLinkMarker.encodeOpen('OEBPS/hidden.xhtml#forbidden')),
        ),
      );
      expect(
        checked.converted[0],
        isNot(
          contains(
            EpubAnchorMarker.encode(
              'hidden-ancestor',
              documentPath: 'OEBPS/hidden.xhtml',
            ),
          ),
        ),
      );
      for (final token in [
        'VISIBLE_CSS_IMPORTANT',
        'VISIBLE_INLINE_IMPORTANT',
        'VISIBLE_LAST_DECLARATION',
        'VISIBLE_TREE_SECOND',
        'VISIBLE_TREE_THIRD',
      ]) {
        expect(_visible(checked.converted[2]), contains(token));
      }
    });

    test('$format 隐藏前缀不抑制列表编号或误判切片延续，原锚点范围保持', () async {
      final file = await write(
        _archive(
          nav: nav,
          entries: const [
            _Entry('前段', 'all.xhtml#hidden-start'),
            _Entry('后段', 'all.xhtml#cut'),
          ],
          documents: {
            'all.xhtml': '''
<html xmlns="http://www.w3.org/1999/xhtml"><head>
<style>.gone {display:none}</style></head><body>
<span class="gone" id="hidden-start">HIDDEN_START</span><h2>可见标题</h2>
<ol start="7"><li><span class="gone" id="hidden-number">1.</span>VISIBLE_LABEL</li>
<li><span class="gone" id="hidden-prefix">HIDDEN_PREFIX</span>
<span id="cut">VISIBLE_SPLIT</span>
<a id="visible-link" href="#target">VISIBLE_LINK</a></li></ol>
<p id="target">VISIBLE_TARGET</p></body></html>''',
          },
        ),
      );
      final checked = await _checkParseAndSession(file, const [
        (title: '前段', volume: false, level: 1, parent: null),
        (title: '后段', volume: false, level: 1, parent: null),
      ]);
      final items = [
        for (final (index, token) in [
          (0, 'VISIBLE_LABEL'),
          (1, 'VISIBLE_SPLIT'),
        ])
          EpubParagraphMarker.tryParse(
            checked.converted[index]
                .split('\n')
                .singleWhere((line) => _visible(line).contains(token)),
          )!.paragraph!.listItem!,
      ];
      expect(
        [
          for (final item in items)
            (item.manual, item.first, item.ordinal, item.label),
        ],
        [(false, true, 7, '7.'), (false, true, 8, '8.')],
      );
      for (final text in [...checked.converted, ...checked.cached]) {
        expect(text, isNot(contains('HIDDEN_')));
        for (final id in ['hidden-start', 'hidden-number', 'hidden-prefix']) {
          expect(
            text,
            isNot(
              contains(
                EpubAnchorMarker.encode(id, documentPath: 'OEBPS/all.xhtml'),
              ),
            ),
          );
        }
      }
      expect(_visible(checked.converted[0]), contains('可见标题'));
      expect(_visible(checked.converted[1]), contains('VISIBLE_SPLIT'));
      expect(_visible(checked.converted[1]), contains('VISIBLE_LINK'));
      for (final id in ['cut', 'visible-link', 'target']) {
        expect(
          checked.converted[1],
          contains(
            EpubAnchorMarker.encode(id, documentPath: 'OEBPS/all.xhtml'),
          ),
        );
      }
      expect(
        checked.converted[1],
        contains(EpubLinkMarker.encodeOpen('OEBPS/all.xhtml#target')),
      );
    });

    test('$format 脚注图片的替代字按现有可见文本算父正文', () async {
      final file = await write(
        _archive(
          nav: nav,
          entries: const [
            _Entry('注释卷', 'parent.xhtml', [_Entry('子章', 'child.xhtml')]),
          ],
          documents: {
            'parent.xhtml': _html(
              '<h1>注释卷</h1><p><sup><img src="missing.png"/></sup>'
              '<a epub:type="noteref" href="child.xhtml#note">'
              '<img src="missing2.png" alt="脚注替代字"/></a></p>',
            ),
            'child.xhtml': _html('<p id="note">子章正文。</p>'),
          },
        ),
      );
      final checked = await _checkParseAndSession(file, const [
        (title: '注释卷', volume: false, level: 0, parent: null),
        (title: '子章', volume: false, level: 2, parent: 'epub-toc-0'),
      ]);
      expect(_visible(checked.converted[0]), contains('注脚注替代字'));
      expect(EpubImageMarker.extract(checked.cached[0]), isEmpty);
    });
  }

  test('真实 worker 的 opened 与 completed 同时区分正文父项和纯结构卷', () async {
    final file = await write(
      _archive(
        nav: true,
        entries: const [
          _Entry('正文卷', 'parent.xhtml', [_Entry('正文卷子章', 'one.xhtml')]),
          _Entry('纯标题卷', 'title.xhtml', [_Entry('纯标题卷子章', 'two.xhtml')]),
        ],
        documents: {
          'parent.xhtml': _html('<h1>正文卷</h1><p>WORKER_PARENT_TEXT。</p>'),
          'one.xhtml': _html('<p>WORKER_CHILD_ONE。</p>'),
          'title.xhtml': '''
<html xmlns="http://www.w3.org/1999/xhtml"><head>
<style>.gone {display:none}</style></head><body>
<h1>纯标题卷</h1><a id="anchor"></a><p class="gone">HIDDEN_WORKER_BODY</p>
</body></html>''',
          'two.xhtml': _html('<p>WORKER_CHILD_TWO。</p>'),
        },
      ),
    );
    final bookUrl = 'local://${file.path}';
    final whole = await EpubParser().parse(file);
    final cache = File(PathUtils.getEpubCachePath(bookUrl));
    final originalBytes = await cache.readAsBytes();
    final reply = ReceivePort();
    final exit = ReceivePort();
    final exited = Completer<void>();
    exit.listen((_) {
      if (!exited.isCompleted) exited.complete();
    });
    final events = StreamIterator<dynamic>(reply);
    Isolate? isolate;
    EpubOpenedMessage? opened;
    EpubCompletedMessage? completed;
    EpubFailedMessage? failed;
    const expected = [
      (title: '正文卷', volume: false, level: 0, parent: null),
      (title: '正文卷子章', volume: false, level: 2, parent: 'epub-toc-0'),
      (title: '纯标题卷', volume: true, level: 0, parent: null),
      (title: '纯标题卷子章', volume: false, level: 2, parent: 'epub-toc-2'),
    ];
    try {
      isolate = await Isolate.spawn(
        epubOpenWorkerMain,
        EpubOpenRequest(
          replyPort: reply.sendPort,
          bookUrl: bookUrl,
          filePath: file.path,
          projectRoot: root.path,
          privateStorage: false,
          targetChapterIndex: 0,
        ),
        onExit: exit.sendPort,
      );
      while (completed == null && failed == null) {
        expect(
          await events.moveNext().timeout(const Duration(seconds: 30)),
          isTrue,
        );
        final event = events.current;
        if (event is EpubFailedMessage) failed = event;
        if (event is EpubOpenedMessage) {
          opened = event;
        }
        if (event is EpubCompletedMessage) completed = event;
      }
      await exited.future.timeout(const Duration(seconds: 5));
      // Let the worker close its ZIP and cache handles even when a behavioral
      // assertion is red; killing on the opened flag would leak Windows IO.
      expect(failed, isNull, reason: failed?.error);
      expect(opened, isNotNull, reason: '首屏消息先于 completed');
      expect(_shape(opened!.chapters), expected, reason: 'worker 首屏目录标记');
      expect(opened.offsetsFinal, isFalse);
      expect(opened.targetChapterIndex, 0);
      expect(opened.chapters.every((c) => c.startIndex == -1), isTrue);
      expect(_visible(opened.previewText!), contains('WORKER_PARENT_TEXT'));
      expect(opened.previewText, isNot(contains('WORKER_CHILD_ONE')));
      expect(completed, isNotNull);
      expect(_shape(completed!.chapters), expected, reason: 'worker 最终目录标记');
      for (var i = 0; i < completed.chapters.length; i++) {
        expect(
          (completed.chapters[i].startIndex, completed.chapters[i].endIndex),
          (whole.chapters[i].startIndex, whole.chapters[i].endIndex),
        );
      }
      expect(await cache.readAsBytes(), originalBytes);
      expect(await cache.readAsString(), isNot(contains('HIDDEN_WORKER_BODY')));
      expect(await EpubParser.isCacheValid(file, bookUrl), isTrue);
    } finally {
      if (isolate != null && !exited.isCompleted) {
        isolate.kill(priority: Isolate.immediate);
        await exited.future.timeout(const Duration(seconds: 5));
      }
      await events.cancel();
      reply.close();
      exit.close();
    }
  });
}
