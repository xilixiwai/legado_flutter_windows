import 'package:flutter/material.dart';
import '../../config/app_constants.dart';
import '../../data/entities/book.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../theme/liquid_study_material.dart';

/// Real Book entity plus a bounded local image provider. No database side effects.
@immutable
class LiquidStudyItem {
  const LiquidStudyItem({
    required this.book,
    this.cover,
    required this.status,
    required this.isOnline,
  });
  final Book book;
  final ImageProvider? cover;
  final String status;
  final bool isOnline;
}

class LiquidStudyBookCard extends StatefulWidget {
  const LiquidStudyBookCard({
    super.key,
    required this.item,
    this.selected = false,
    this.selectionMode = false,
    required this.onTap,
    required this.onSelect,
    this.coverWidget,
    this.onSecondaryTap,
    this.onLongPress,
  });
  final LiquidStudyItem item;
  final bool selected, selectionMode;
  final VoidCallback onTap, onSelect;
  final Widget? coverWidget;
  final VoidCallback? onSecondaryTap, onLongPress;

  @override
  State<LiquidStudyBookCard> createState() => _LiquidStudyBookCardState();
}

class _LiquidStudyBookCardState extends State<LiquidStudyBookCard> {
  bool _hovered = false, _focused = false;

  @override
  Widget build(BuildContext context) {
    final c = LiquidStudyColors.of(context);
    const inset = LiquidStudyLayout.cardInset;
    final book = widget.item.book;
    final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
    return Semantics(
      label: '${book.name}，${book.author}，${widget.item.status}',
      button: true,
      selected: widget.selected,
      child: Transform.translate(
        offset: Offset(0, _hovered ? -3 : 0),
        child: LiquidStudyGlass(
          radius: LiquidStudyLayout.cardRadius,
          hovered: _hovered,
          focused: _focused,
          selected: widget.selected,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(LiquidStudyLayout.cardRadius),
              overlayColor: const WidgetStatePropertyAll(Colors.transparent),
              onHover: (value) => setState(() => _hovered = value),
              onFocusChange: (value) => setState(() => _focused = value),
              onTap: widget.selectionMode ? widget.onSelect : widget.onTap,
              onLongPress: widget.onLongPress ?? widget.onSelect,
              onSecondaryTap: widget.onSecondaryTap ?? widget.onSelect,
              child: Padding(
                padding: const EdgeInsets.all(inset),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(
                              LiquidStudyLayout.coverRadius,
                            ),
                            child:
                                widget.coverWidget ??
                                LiquidStudyCover(
                                  key: ValueKey('study-cover-${book.bookUrl}'),
                                  item: widget.item,
                                ),
                          ),
                          if (widget.selectionMode || widget.selected)
                            Positioned(
                              right: 6,
                              top: 6,
                              child: _SelectionBadge(selected: widget.selected),
                            ),
                        ],
                      ),
                    ),
                    // The 5px air seam prevents the cover becoming the text backdrop.
                    const SizedBox(height: 5),
                    Container(
                      key: ValueKey('study-info-${book.bookUrl}'),
                      height: LiquidStudyLayout.informationHeight * scale,
                      padding: const EdgeInsets.fromLTRB(7, 6, 5, 5),
                      decoration: BoxDecoration(
                        color: c.information,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            height: 34 * scale,
                            child: Tooltip(
                              message: book.name,
                              child: Text(
                                book.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: AppFontSize.bodySmall,
                                  height: 1.30,
                                  fontWeight: FontWeight.w600,
                                  color: c.ink,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Tooltip(
                            message: book.author.isEmpty
                                ? '作者未提供'
                                : book.author,
                            child: Text(
                              book.author.isEmpty ? '作者未提供' : book.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppFontSize.tiny,
                                height: 1.35,
                                color: c.muted,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Row(
                            children: [
                              Icon(
                                widget.item.isOnline
                                    ? AppIcons.onlineBook
                                    : AppIcons.localBook,
                                size: 10,
                                color: c.muted,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  widget.item.status,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: AppFontSize.micro,
                                    height: 1.2,
                                    color: c.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LiquidStudyCover extends StatelessWidget {
  const LiquidStudyCover({super.key, required this.item});
  final LiquidStudyItem item;
  @override
  Widget build(BuildContext context) {
    final c = LiquidStudyColors.of(context);
    Widget fallback() => ColoredBox(
      color: c.canvas,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.book, size: 26, color: c.muted),
            const SizedBox(height: 8),
            Text(
              '暂无封面',
              style: TextStyle(fontSize: AppFontSize.small, color: c.muted),
            ),
          ],
        ),
      ),
    );
    if (item.cover == null) return fallback();
    return Image(
      image: item.cover!,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
      gaplessPlayback: true,
      errorBuilder: (_, error, stack) => fallback(),
    );
  }
}

class _SelectionBadge extends StatelessWidget {
  const _SelectionBadge({required this.selected});
  final bool selected;
  @override
  Widget build(BuildContext context) {
    final c = LiquidStudyColors.of(context);
    return Container(
      width: 25,
      height: 25,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? c.accent : Theme.of(context).colorScheme.surface,
        border: Border.all(color: c.rimLight, width: 1),
      ),
      child: Icon(
        selected ? AppIcons.selected : AppIcons.unselected,
        size: 17,
        color: selected ? c.onAccent : c.muted,
      ),
    );
  }
}
