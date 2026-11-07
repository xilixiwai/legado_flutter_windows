import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/page_entities/text_page.dart';
import 'package:legado_windows/ui/reader/painter/text_page_painter.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';

// Opt-in: the four private books/caches stay outside version control. Run once
// on the baseline, then on the fix, with identical cached bytes and settings.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final root = Platform.environment['WORD_WRAP_QA_ROOT'];
  final phase = Platform.environment['WORD_WRAP_QA_PHASE'] ?? 'after';
  const config = ReadConfig(
    fontFamily: 'word-wrap-real',
    fontSize: 19,
    lineHeight: 1.6,
    indentSource: ParagraphStyleSource.automatic,
    lineHeightSource: ParagraphStyleSource.automatic,
    paragraphSpacingSource: ParagraphStyleSource.automatic,
  );
  String hash(Object value) =>
      sha256.convert(utf8.encode(jsonEncode(value))).toString();
  List<Object?> stableCharacter(dynamic value) {
    final fields = List<Object?>.from(value as List);
    // Bubble shift is relative to the tallest baseline on its NEW line.
    // The actual value is checked against that line below, not the old line.
    if (fields[6] == true && fields[5] != null && fields[17] == 0) {
      fields[13] = null;
    }
    return fields;
  }

  setUpAll(() async {
    if (root == null) return;
    expect(
      p.isWithin(p.canonicalize(root), p.canonicalize(Directory.current.path)),
      isTrue,
    );
    await (FontLoader(config.fontFamily)..addFont(
          File(
            r'C:\Windows\Fonts\msyh.ttc',
          ).readAsBytes().then(ByteData.sublistView),
        ))
        .load();
  });
  Future<void> paint(TextPage page, String? filename) async {
    final images = <String, ui.Image>{};
    for (final path in {
      for (final l in page.lines)
        if (l.isImage) l.imagePath!,
      for (final l in page.lines)
        for (final c in l.chars)
          if (c.inlineImage != null) c.inlineImage!.path,
    }) {
      // Only the already isolated asset cache is read, never a user cache.
      expect(
        path.replaceAll('\\', '/'),
        contains('/build/epub-inline-image-qa/'),
      );
      final codec = await ui.instantiateImageCodec(
        await File(path).readAsBytes(),
      );
      images[path] = (await codec.getNextFrame()).image;
      codec.dispose();
    }
    final recorder = ui.PictureRecorder();
    TextPagePainter(
      page: page,
      config: config,
      inlineImages: images,
    ).paint(ui.Canvas(recorder), const ui.Size(650, 650));
    final picture = recorder.endRecording();
    final image = await picture.toImage(650, 650);
    if (filename != null) {
      await File(p.join(root!, 'evidence', filename)).writeAsBytes(
        (await image.toByteData(
          format: ui.ImageByteFormat.png,
        ))!.buffer.asUint8List(),
      );
    }
    image.dispose();
    picture.dispose();
    for (final image in images.values) {
      image.dispose();
    }
  }

  for (var book = 0; book < 4; book++) {
    test(
      'real book $book keeps characters/styles/anchors while reflowing',
      () async {
        final raw = await File(
          p.join(root!, 'inputs', 'book-$book.after.txt'),
        ).readAsString();
        final previous =
            jsonDecode(
                  await File(
                    p.join(root, 'inputs', 'book-$book.json'),
                  ).readAsString(),
                )
                as Map;
        final old = phase == 'after'
            ? jsonDecode(
                    await File(
                      p.join(root, 'evidence', 'baseline-$book.json'),
                    ).readAsString(),
                  )
                  as Map
            : null;
        final chapters = <Map<String, Object?>>[];
        final anchorChapters = <String, int>{};
        final allPages = <TextPage>[];
        final sampleLines = <Object>[];
        final overflows = <Object>[];
        final listMarkers = <Object>[];
        final imageSlices = <String, List<double>>{};
        var inlineImages = 0;
        for (
          var chapter = 0;
          chapter < (previous['chapterData'] as List).length;
          chapter++
        ) {
          final c = previous['chapterData'][chapter] as Map;
          var content = raw.substring(c['start'] as int, c['end'] as int);
          final title = c['title'] as String;
          if (content.trimLeft().startsWith(title)) {
            content = content.trimLeft().substring(title.length).trimLeft();
          }
          final pages =
              PageProvider(
                config: config,
                pageWidth: 650,
                pageHeight: 650,
              ).paginate(
                content: content,
                chapterIndex: chapter,
                chapterTitle: title,
              );
          allPages.addAll(pages);
          final chars = <Object>[];
          final search = displayTextForSearch(content);
          final lines = <Object>[];
          for (final page in pages) {
            var top = config.pagePaddingVertical;
            for (final entry in page.anchorLineIndices.entries) {
              expect(
                page.lines[entry.value].isImage ||
                    page.lines[entry.value].lineText.isNotEmpty,
                isTrue,
              );
              anchorChapters[entry.key] = chapter;
            }
            for (final line in page.lines) {
              top += line.topSpacing;
              if (line.isImage) {
                final key = '$chapter/${line.startOffset}/${line.imagePath}';
                final state = imageSlices.putIfAbsent(
                  key,
                  () => [0, line.imageWidth, 0],
                );
                expect(line.imageSourceTop, closeTo(state[0], 1e-8));
                state[0] += line.imageSourceHeight;
                state[2] += line.imageHeight;
              } else {
                final width = line.layoutWidth ?? 610;
                final geometry = {
                  'chapter': chapter,
                  'page': page.pageIndex,
                  'offset': line.startOffset,
                  'text': line.lineText,
                  'width': line.lineWidth,
                  'available': width,
                  'left': line.leftInPage(650, 20),
                  'top': top,
                  'height': line.lineHeight,
                  'align': line.alignment.name,
                };
                lines.add(geometry);
                if (line.lineWidth > width + 1e-6) overflows.add(geometry);
                if (line.lineText.contains('Capital') ||
                    line.lineText.contains('who.int')) {
                  sampleLines.add(geometry);
                }
                if (!line.isTitle || line.titleLevel > 0) {
                  expect(
                    search.substring(
                      line.startOffset,
                      line.startOffset + line.lineText.length,
                    ),
                    line.lineText.replaceAll(
                      EpubImageMarker.objectCharacter,
                      '\u2060',
                    ),
                  );
                }
                if (line.listMarker != null) {
                  listMarkers.add([line.listItem!.id, line.listMarker!.text]);
                }
                final positions = line.characterLefts(610);
                for (var i = 0; i < line.chars.length; i++) {
                  final ch = line.chars[i];
                  final rect = line.characterRect(i, positions);
                  if (line.usesCharacterGeometry) {
                    expect(rect.top, greaterThanOrEqualTo(-1e-6));
                    expect(
                      rect.bottom,
                      lessThanOrEqualTo(line.lineHeight + 1e-6),
                    );
                    if (ch.isSuperscript && ch.isLink && line.titleLevel == 0) {
                      final baseline = line.chars.fold<double>(
                        0,
                        (v, c) =>
                            (c.bodyBaseline ?? 0) > v ? c.bodyBaseline! : v,
                      );
                      expect(
                        ch.baselineShift,
                        closeTo(baseline - ch.bodyBaseline! + 19 * .12, 1e-6),
                      );
                    }
                  }
                  if (ch.inlineImage != null) inlineImages++;
                  chars.add([
                    ch.char,
                    ch.width,
                    ch.height,
                    ch.isBold,
                    ch.isItalic,
                    ch.linkTarget,
                    ch.isSuperscript,
                    ch.headingFontSize,
                    ch.headingWeight,
                    ch.headingBaseline,
                    ch.headingLineHeight,
                    ch.bodyFontSize,
                    ch.bodyBaseline,
                    ch.baselineShift,
                    ch.epubEmphasis?.weight,
                    ch.epubEmphasis?.italic,
                    ch.inlineImage?.path,
                    line.titleLevel,
                    line.alignment.name,
                  ]);
                }
              }
              top += line.lineHeight;
            }
            expect(top, lessThanOrEqualTo(610 + 1e-6));
            final sample = page.lines.any(
              (l) =>
                  l.lineText.contains('Capital') ||
                  l.lineText.contains('who.int'),
            );
            if (phase == 'after' || sample) {
              await paint(
                page,
                sample ? '$phase-$book-$chapter-${page.pageIndex}.png' : null,
              );
            }
          }
          final record = <String, Object?>{
            'title': title,
            'start': c['start'],
            'end': c['end'],
            'pages': pages.length,
            'pageStarts': pages.map((p) => p.startOffset).toList(),
            'chars': chars.length,
            'characterStyleHash': hash(chars.map(stableCharacter).toList()),
            'lines': lines,
          };
          final detail = File(
            p.join(root, 'evidence', '$phase-$book-$chapter-chars.json.gz'),
          );
          await detail.writeAsBytes(
            gzip.encode(utf8.encode(jsonEncode(chars))),
          );
          if (old != null) {
            final original =
                jsonDecode(
                      utf8.decode(
                        gzip.decode(
                          await File(
                            p.join(
                              root,
                              'evidence',
                              'baseline-$book-$chapter-chars.json.gz',
                            ),
                          ).readAsBytes(),
                        ),
                      ),
                    )
                    as List;
            expect(
              chars.length,
              original.length,
              reason: 'book $book chapter $chapter character count',
            );
            final originalHash = hash(original.map(stableCharacter).toList());
            if (record['characterStyleHash'] != originalHash) {
              for (var n = 0; n < chars.length; n++) {
                expect(
                  stableCharacter(chars[n]),
                  stableCharacter(original[n]),
                  reason: 'book $book chapter $chapter char $n',
                );
              }
            }
            expect(
              record['characterStyleHash'],
              originalHash,
              reason:
                  'Reflow must preserve every character and its measured style',
            );
          }
          chapters.add(record);
        }
        for (final state in imageSlices.values) {
          expect(state[0], closeTo(1, 1e-8));
        }
        var links = 0;
        if (book == 0) {
          final source =
              jsonDecode(
                    await File(
                      p.join(root, 'inputs', 'links.json'),
                    ).readAsString(),
                  )
                  as Map;
          for (final l in source['internalLinks'] as List) {
            final target = '${l['alternate']}#${l['fragment']}';
            expect(
              allPages.any((p) => p.anchorLineForTarget(target) != null),
              isTrue,
              reason: target,
            );
            links++;
          }
          expect(links, 197);
        }
        final result = {
          'book': book,
          'cacheHash': hash(raw),
          'cacheLength': raw.length,
          'chapters': chapters,
          'pages': allPages.length,
          'overflows': overflows,
          'anchors': anchorChapters,
          'listMarkers': listMarkers,
          'inlineImages': inlineImages,
          'imageSlices': imageSlices,
          'linksPassed': links,
          'samples': sampleLines,
        };
        await File(
          p.join(root, 'evidence', '$phase-$book.json'),
        ).writeAsString(jsonEncode(result));
        if (old != null) {
          expect(
            overflows,
            isEmpty,
            reason: 'All four books must fit their measured line widths',
          );
          expect(result['cacheHash'], old['cacheHash']);
          expect(anchorChapters, old['anchors']);
          expect(listMarkers, old['listMarkers']);
          expect(inlineImages, old['inlineImages']);
          expect(
            imageSlices.keys.toSet(),
            (old['imageSlices'] as Map).keys.toSet(),
          );
          for (final entry in imageSlices.entries) {
            for (var i = 0; i < 3; i++) {
              expect(
                entry.value[i],
                closeTo(old['imageSlices'][entry.key][i] as num, 1e-6),
              );
            }
          }
        }
      },
      skip: root == null,
      timeout: const Timeout(Duration(minutes: 4)),
    );
  }
}
