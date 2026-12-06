import 'package:flutter/material.dart';

import '../../data/entities/book.dart';
import '../../model/book_reading_progress.dart';
import '../theme/app_icons.dart';
import '../theme/moon_theme.dart';

/// Real shelf item: only the surface changes; all actions are passed from the shelf.
class MoonBookCard extends StatefulWidget {
  const MoonBookCard({
    required this.book,
    required this.cover,
    required this.selected,
    required this.selectionMode,
    required this.online,
    required this.manga,
    required this.onTap,
    required this.onLongPress,
    required this.onSecondaryTap,
    required this.onSelect,
    this.effectiveChapterIndex,
    super.key,
  });

  final Book book;
  final int? effectiveChapterIndex;
  final Widget cover;
  final bool selected, selectionMode, online, manga;
  final VoidCallback onTap, onLongPress, onSecondaryTap, onSelect;

  @override
  State<MoonBookCard> createState() => _MoonBookCardState();
}

class _MoonBookCardState extends State<MoonBookCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = MoonThemeTokens.of(context);
    final book = widget.book;
    final progress = BookReadingProgress.calculate(
      chapterIndex: widget.effectiveChapterIndex ?? book.durChapterIndex,
      totalChapters: book.totalChapterNum,
    );
    return Semantics(
      button: true,
      selected: widget.selected,
      label: '${book.name}，${book.author}',
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onSecondaryTap: widget.onSecondaryTap,
          child: MoonGlassPanel(
            radius: 14,
            selected: widget.selected,
            hovered: _hovered,
            shadow: false,
            fill: widget.selected
                ? c.glassSelected
                : c.material(const Color(0x1F5B7CB1)),
            child: InkWell(
              onTap: widget.onTap,
              onLongPress: widget.onLongPress,
              borderRadius: BorderRadius.circular(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          widget.cover,
                          if (progress != null)
                            Positioned(
                              bottom: 0,
                              left: 0,
                              right: 0,
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(8, 16, 8, 7),
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      Color(0xB3102038),
                                    ],
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(5),
                                        child: LinearProgressIndicator(
                                          value: progress.value,
                                          minHeight: 5,
                                          color: c.accent,
                                          backgroundColor: c.ink.withValues(
                                            alpha: .28,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 7),
                                    Text(
                                      progress.label,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (widget.online && !widget.selectionMode)
                            Positioned(
                              top: 6,
                              right: 6,
                              child: Icon(
                                AppIcons.onlineBook,
                                size: 17,
                                color: c.ink,
                              ),
                            ),
                          if (widget.manga && !widget.selectionMode)
                            Positioned(
                              top: 6,
                              left: 6,
                              child: Tooltip(
                                message: '漫画',
                                triggerMode: TooltipTriggerMode.manual,
                                child: Icon(
                                  AppIcons.imageBook,
                                  size: 17,
                                  color: c.ink,
                                ),
                              ),
                            ),
                          if (widget.selectionMode || _hovered)
                            Positioned(
                              top: 2,
                              right: 2,
                              child: IconButton(
                                tooltip: widget.selected ? '取消选择' : '选择书籍',
                                onPressed: widget.onSelect,
                                style: IconButton.styleFrom(
                                  backgroundColor: c.surface.withValues(
                                    alpha: .88,
                                  ),
                                  minimumSize: const Size(30, 30),
                                  padding: const EdgeInsets.all(5),
                                ),
                                icon: Icon(
                                  widget.selected
                                      ? AppIcons.selected
                                      : AppIcons.unselected,
                                  size: 19,
                                  color: c.ink,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      // Stronger local backing is only needed for arbitrary or
                      // brightened scenes; default mountain details stay visible.
                      color: MoonSceneScope.needsTextBackingOf(context)
                          ? c.copyTextBacking
                          : Colors.transparent,
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(14),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 9, 8, 9),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Tooltip(
                            message: book.name,
                            triggerMode: TooltipTriggerMode.manual,
                            child: Text(
                              book.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: c.ink,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Tooltip(
                            message: book.author.isEmpty ? '未知作者' : book.author,
                            triggerMode: TooltipTriggerMode.manual,
                            child: Text(
                              book.author.isEmpty ? '未知作者' : book.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: c.muted),
                            ),
                          ),
                          if (widget.online &&
                              book.latestChapterTitle?.isNotEmpty == true) ...[
                            const SizedBox(height: 3),
                            Tooltip(
                              message: book.latestChapterTitle!,
                              triggerMode: TooltipTriggerMode.manual,
                              child: Text(
                                book.latestChapterTitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 10, color: c.muted),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
