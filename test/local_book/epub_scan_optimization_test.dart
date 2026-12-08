import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/utils/path_utils.dart';
import 'package:path/path.dart' as p;

Archive _archive(String body, {bool withToc = false}) {
  final archive = Archive()
    ..addFile(
      ArchiveFile.string(
        'META-INF/container.xml',
        '<container><rootfiles><rootfile full-path="O/book.opf"/></rootfiles></container>',
      ),
    )
    ..addFile(
      ArchiveFile.string(
        'O/book.opf',
        '<package><metadata><title>scan</title></metadata><manifest>'
            '<item id="a" href="a.xhtml" media-type="application/xhtml+xml"/>'
            '${withToc ? '<item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>' : ''}'
            '</manifest><spine${withToc ? ' toc="ncx"' : ''}>'
            '<itemref idref="a"/></spine></package>',
      ),
    )
    ..addFile(
      ArchiveFile.string('O/a.xhtml', '<html><body>$body</body></html>'),
    );
  if (withToc) {
    archive.addFile(
      ArchiveFile.string(
        'O/toc.ncx',
        '<ncx><navMap><navPoint id="a"><navLabel><text>scan</text></navLabel>'
            '<content src="a.xhtml"/></navPoint></navMap></ncx>',
      ),
    );
  }
  return archive;
}

Future<File> _input(Directory root, String body, {bool withToc = false}) async {
  final file = File(p.join(root.path, 'input.epub'));
  await file.writeAsBytes(
    ZipEncoder().encode(_archive(body, withToc: withToc)),
  );
  return file;
}

Future<String> _parse(Directory root, String body, String name) async {
  final result = await EpubParser().parse(await _input(root, body));
  final snapshotRoot = Platform.environment['EPUB_A1_SNAPSHOT_DIR'];
  if (snapshotRoot != null) {
    // All fields below are stable across independently created temporary roots.
    // Preserve the complete marker stream and chapter coordinates, not a digest.
    final output = File(p.join(snapshotRoot, '$name.json'));
    await output.parent.create(recursive: true);
    await output.writeAsString(
      jsonEncode({
        'content': result.fullContent,
        'chapters': [
          for (final chapter in result.chapters)
            {
              'title': chapter.title,
              'start': chapter.startIndex,
              'end': chapter.endIndex,
              'volume': chapter.isVolume,
              'level': chapter.level,
              'parent': chapter.parentId,
            },
        ],
      }),
    );
  }
  return result.fullContent;
}

List<EpubListItem> _items(String content) => content
    .split('\n')
    .map(EpubParagraphMarker.tryParse)
    .map((block) => block?.paragraph?.listItem)
    .whereType<EpubListItem>()
    .toList();

Map<String, Object> _signature(EpubListItem item) => {
  'id': item.id,
  'groups': item.groups,
  'type': item.type,
  'ordinal': item.ordinal,
  'depth': item.depth,
  'first': item.first,
  'manual': item.manual,
  'label': item.label,
};

Map<String, Object> _expected(
  int id,
  List<int> groups,
  String type,
  int ordinal, {
  bool first = true,
  bool manual = false,
  required String label,
}) => {
  'id': 'O/a.xhtml#li$id',
  'groups': [for (final group in groups) 'O/a.xhtml#list$group'],
  'type': type,
  'ordinal': ordinal,
  'depth': groups.length,
  'first': first,
  'manual': manual,
  'label': label,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late String temporaryParent;

  setUp(() async {
    temporaryParent = await Directory.systemTemp.resolveSymbolicLinks();
    root = await Directory.systemTemp.createTemp('epub-scan-');
    PathUtils.init(projectRoot: root.path);
    PathUtils.usePrivateStorage(false);
  });

  tearDown(() async {
    PathUtils.init();
    if (await root.exists()) {
      final resolved = await root.resolveSymbolicLinks();
      if (!p.isWithin(temporaryParent, resolved) ||
          !p.basename(resolved).startsWith('epub-scan-')) {
        throw StateError(
          'Refusing to delete a directory outside this test root',
        );
      }
      await Directory(resolved).delete(recursive: true);
    }
  });

  test(
    'list positions, nested groups, ordinals and continuations stay stable',
    () async {
      final content = await _parse(
        root,
        '<ol start="3"><li id="a"><p>A</p><p>More</p><ul><li>Nested</li></ul>'
            '<p>After child</p></li><li value="9">B</li><li>C</li></ol>'
            '<ol><li>1. Handwritten</li><li>2026年</li></ol>',
        'nested-continuations',
      );
      // The label getter preserves the item's label on continuation blocks;
      // first controls whether the reader displays it again.
      expect(_items(content).map(_signature), [
        _expected(0, [0], 'decimal', 3, label: '3.'),
        _expected(0, [0], 'decimal', 3, first: false, label: '3.'),
        _expected(1, [0, 1], 'circle', 1, label: '◦'),
        _expected(0, [0], 'decimal', 3, first: false, label: '3.'),
        _expected(2, [0], 'decimal', 9, label: '9.'),
        _expected(3, [0], 'decimal', 10, label: '10.'),
        _expected(4, [2], 'decimal', 1, manual: true, label: ''),
        _expected(5, [2], 'decimal', 2, label: '2.'),
      ]);
    },
  );

  test(
    'many sibling lists preserve document ids, nested groups and continuations',
    () async {
      final body = StringBuffer();
      final expected = <Map<String, Object>>[];
      for (var group = 0; group < 128; group++) {
        final ordered = group.isEven;
        final outer = ordered ? 'ol' : 'ul';
        final inner = ordered ? 'ul' : 'ol';
        final ordinal = group - 64;
        final manual = group % 3 == 0;
        final type = ordered ? 'decimal' : 'disc';
        final label = manual
            ? ''
            : ordered
            ? '$ordinal.'
            : '•';
        final innerType = ordered ? 'circle' : 'decimal';
        final innerLabel = ordered ? '◦' : '1.';
        final lastOrdinal = ordered ? group + 11 : ordinal + 1;
        body.write(
          '<$outer start="$ordinal">text<!--before--><li>'
          '<p>${manual ? '1. Written' : 'Head'} $group</p><p>More $group</p>'
          '<$inner><li>Inner $group</li></$inner><p>Tail $group</p></li>'
          '<!--between--><li value="${group + 11}">End $group</li></$outer>',
        );
        final id = group * 3;
        final list = group * 2;
        expected.addAll([
          _expected(id, [list], type, ordinal, manual: manual, label: label),
          _expected(
            id,
            [list],
            type,
            ordinal,
            first: false,
            manual: manual,
            label: label,
          ),
          _expected(id + 1, [list, list + 1], innerType, 1, label: innerLabel),
          _expected(
            id,
            [list],
            type,
            ordinal,
            first: false,
            manual: manual,
            label: label,
          ),
          _expected(
            id + 2,
            [list],
            type,
            lastOrdinal,
            label: ordered ? '$lastOrdinal.' : '•',
          ),
        ]);
      }
      final content = await _parse(root, body.toString(), 'many-sibling-lists');
      expect(_items(content).map(_signature), expected);
    },
  );

  for (final shape in ['flat-items', 'sibling-nested-lists']) {
    test(
      'optional A1 scale benchmark: $shape',
      () async {
        for (final count in [500, 1000, 2000, 4000]) {
          final body = shape == 'flat-items'
              ? '<ol>${List.generate(count, (i) => '<li>Item $i</li>').join()}</ol>'
              : List.generate(count ~/ 2, (i) {
                  final outer = i.isEven ? 'ol' : 'ul';
                  final inner = i.isEven ? 'ul' : 'ol';
                  return '<$outer><li><p>Item $i</p><$inner><li>Nested $i</li>'
                      '</$inner><p>Continuation $i</p></li></$outer>';
                }).join();
          // Input generation, ZIP creation/opening and initial DOM/style caches
          // are outside the timer. convertChapter always executes list setup;
          // it does not call ensureCache and no finishBuild is needed here.
          final file = await _input(root, body, withToc: true);
          final session = await EpubParseSession.open(
            file,
            'local://${file.path}',
          );
          expect(session, isNotNull);
          final active = session!;
          try {
            final expected = await active.convertChapter(0);
            expect(
              _items(expected).where((item) => item.first),
              hasLength(count),
            );
            await active.convertChapter(0);
            final samples = <int>[];
            for (var run = 0; run < 5; run++) {
              final stopwatch = Stopwatch()..start();
              final content = await active.convertChapter(0);
              stopwatch.stop();
              expect(content, expected);
              samples.add(stopwatch.elapsedMicroseconds);
            }
            final sorted = [...samples]..sort();
            // Emit every completed scale for the external silence watchdog.
            // ignore: avoid_print
            print(
              'A1_BENCHMARK ${jsonEncode({'shape': shape, 'items': count, 'lists': shape == 'flat-items' ? 1 : count, 'samples_us': samples, 'median_us': sorted[sorted.length ~/ 2]})}',
            );
          } finally {
            await active.close();
          }
        }
      },
      skip: Platform.environment['EPUB_A1_BENCHMARK'] != '1',
      timeout: const Timeout(Duration(minutes: 2)),
    );
  }
}
