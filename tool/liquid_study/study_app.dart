import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:legado_windows/config/app_constants.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/ui/bookshelf/liquid_study_book_card.dart';
import 'package:legado_windows/ui/bookshelf/liquid_study_page.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'comparison_surfaces.dart';

enum StudyDesign { codex, glm, deepseek }

extension StudyDesignLabel on StudyDesign {
  String get label => switch (this) {
    StudyDesign.codex => 'Codex · 光汐',
    StudyDesign.glm => 'GLM · 1.0.96',
    StudyDesign.deepseek => 'DeepSeek · 现有稿',
  };
}

Future<List<LiquidStudyItem>> loadStudyItems([
  String directory = 'tool/liquid_study/fixtures',
]) async {
  final manifest =
      jsonDecode(await File('$directory/manifest.json').readAsString())
          as Map<String, dynamic>;
  return Future.wait(
    (manifest['books'] as List).map((entry) async {
      final row = entry as Map<String, dynamic>;
      final bytes = await File('$directory/${row['cover']}').readAsBytes();
      if (sha256.convert(bytes).toString() != row['coverSha256']) {
        throw StateError('封面校验失败：${row['cover']}');
      }
      // URL and file-path identities are intentionally replaced; displayed fields
      // are copied verbatim from the pre-existing read-only rendering snapshot.
      final online = row['isOnline'] as bool;
      return LiquidStudyItem(
        book: Book(
          bookUrl: row['id'] as String,
          name: row['title'] as String,
          author: row['author'] as String,
          latestChapterTitle: row['status'] as String,
          totalChapterNum: row['totalChapters'] as int,
          type: row['type'] as int,
        ),
        cover: ResizeImage(
          MemoryImage(bytes),
          width: 420,
          allowUpscaling: false,
        ),
        status: row['status'] as String,
        isOnline: online,
      );
    }),
  );
}

/// The same specimen runs in Flutter's test rasterizer and in Windows Release.
/// The review controls are outside the captured bookshelf, not part of its UI.
class StudyApp extends StatefulWidget {
  const StudyApp({
    super.key,
    required this.items,
    this.initialDesign = StudyDesign.codex,
    this.initialDark = false,
    this.reviewControls = true,
  });
  final List<LiquidStudyItem> items;
  final StudyDesign initialDesign;
  final bool initialDark, reviewControls;
  @override
  State<StudyApp> createState() => StudyAppState();
}

class StudyAppState extends State<StudyApp> {
  final captureKey = GlobalKey();
  GlobalKey<LiquidStudyPageState> pageKey = GlobalKey();
  late StudyDesign design = widget.initialDesign;
  late bool dark = widget.initialDark;
  Set<int> selectedIndices = {};
  bool selectionMode = false;
  int? comparisonHoverIndex;
  String _captureStatus = '隔离样板 · 无数据库连接 · F8 导出画面';

  void show({
    required StudyDesign variant,
    required bool night,
    bool selection = false,
  }) {
    setState(() {
      design = variant;
      dark = night;
      selectionMode = selection;
      selectedIndices = selection ? {0, 2} : {};
      comparisonHoverIndex = null;
      pageKey = GlobalKey();
    });
  }

  void setComparisonHover(int? index) {
    setState(() => comparisonHoverIndex = index);
  }

  Future<void> capture([String? label]) async {
    await WidgetsBinding.instance.endOfFrame;
    final boundary =
        captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final dpr = View.of(captureKey.currentContext!).devicePixelRatio;
    final picture = await boundary.toImage(pixelRatio: dpr);
    final bytes = await picture.toByteData(format: ui.ImageByteFormat.png);
    final name =
        label ??
        '${design.name}-${dark ? 'dark' : 'light'}-${DateTime.now().millisecondsSinceEpoch}';
    const outputRoot = String.fromEnvironment(
      'LIQUID_STUDY_OUTPUT',
      defaultValue: 'build/liquid-study',
    );
    final out = Directory('$outputRoot/native');
    await out.create(recursive: true);
    await File(
      '${out.path}/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    await File('${out.path}/$name.json').writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'renderer': 'Flutter Windows Release',
        'design': design.name,
        'dark': dark,
        'logicalWidth': boundary.size.width,
        'logicalHeight': boundary.size.height,
        'devicePixelRatio': dpr,
        'physicalWidth': picture.width,
        'physicalHeight': picture.height,
        'bookCount': widget.items.length,
        'selectionMode': pageKey.currentState?.selectionMode ?? selectionMode,
        'selectedIds':
            pageKey.currentState?.selectedIds.toList() ??
            selectedIndices.toList(),
      }),
    );
    picture.dispose();
    if (mounted) setState(() => _captureStatus = '已导出：$name.png');
  }

  @override
  Widget build(BuildContext context) {
    final base = dark
        ? AppTheme.dark(profile: AppVisualProfile.liquid)
        : AppTheme.light(profile: AppVisualProfile.liquid);
    final theme = design == StudyDesign.codex
        ? LiquidStudyColors(dark).theme
        : base.copyWith(
            textTheme: base.textTheme.apply(
              fontFamily: 'Segoe UI',
              fontFamilyFallback: const ['Microsoft YaHei UI'],
            ),
          );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Liquid · 独立设计样板',
      theme: theme,
      themeAnimationDuration: Duration.zero,
      home: CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.f8): capture},
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: theme.scaffoldBackgroundColor,
            body: Column(
              children: [
                Expanded(
                  child: RepaintBoundary(
                    key: captureKey,
                    child: design == StudyDesign.codex
                        ? LiquidStudyPage(
                            key: pageKey,
                            items: widget.items,
                            initialSelectionMode: selectionMode,
                            initialSelection: selectedIndices
                                .map((i) => widget.items[i].book.bookUrl)
                                .toSet(),
                            onToggleBrightness: () =>
                                setState(() => dark = !dark),
                          )
                        : ComparisonShelf(
                            dark: dark,
                            deepseek: design == StudyDesign.deepseek,
                            selectionMode: selectionMode,
                            selectedIndices: selectedIndices,
                            hoverIndex: comparisonHoverIndex,
                            books: widget.items
                                .map(
                                  (item) => ComparisonBook(
                                    title: item.book.name,
                                    author: item.book.author,
                                    status: item.status,
                                    isOnline: item.isOnline,
                                    cover: LiquidStudyCover(item: item),
                                  ),
                                )
                                .toList(),
                          ),
                  ),
                ),
                if (widget.reviewControls)
                  Container(
                    height: LiquidStudyLayout.reviewBarHeight,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    color: theme.colorScheme.surface,
                    child: Row(
                      children: [
                        DropdownButtonHideUnderline(
                          child: DropdownButton<StudyDesign>(
                            value: design,
                            style: theme.textTheme.bodySmall,
                            items: [
                              for (final variant in StudyDesign.values)
                                DropdownMenuItem(
                                  value: variant,
                                  child: Text(variant.label),
                                ),
                            ],
                            onChanged: (variant) {
                              if (variant != null) {
                                show(variant: variant, night: dark);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 14),
                        TextButton(
                          onPressed: () => setState(() => dark = !dark),
                          child: Text(
                            dark ? '切换浅色' : '切换深色',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        TextButton(
                          onPressed: () => show(
                            variant: design,
                            night: dark,
                            selection: !selectionMode,
                          ),
                          child: const Text(
                            '多选状态',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                        const Spacer(),
                        Flexible(
                          child: Text(
                            _captureStatus,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
