"""Freeze pre-existing comparison surfaces and public shelf display fixtures.

Reads only the earlier rendering snapshot, never the live databases. The source
root is supplied explicitly; writes are limited to this study's tool directory.
"""
from pathlib import Path
import hashlib
import json
import shutil
import sqlite3
import sys
import posixpath
import re
import zipfile
import xml.etree.ElementTree as ET

SOURCE = Path(sys.argv[1]).resolve()
DEST = Path(__file__).resolve().parents[1]


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read(rel):
    return (SOURCE / rel).read_text(encoding="utf-8-sig")


def between(text, start, end):
    return text[text.index(start):text.index(end, text.index(start))]


snapshot = SOURCE / "build/liquid-theme-phase1-20261112"
db_path = snapshot / "render-liquid.db"
cache = json.loads((snapshot / "cover-cache.json").read_text(encoding="utf-8-sig"))
cover_by_url = {row["url"]: row["relativePath"] for row in cache}
db = sqlite3.connect(db_path.as_uri() + "?mode=ro&immutable=1", uri=True)
db.row_factory = sqlite3.Row
rows = db.execute("SELECT name, author, cover_url, latest_chapter_title, total_chapter_num, type FROM books ORDER BY max(dur_chapter_time,last_check_time,sync_time) DESC").fetchall()
db.close()
books = []
for row in rows:
    relative = cover_by_url.get(row["cover_url"])
    if relative is None:
        continue
    source_cover = snapshot / "image-cache/libCachedImageData" / relative
    if not source_cover.is_file():
        continue
    name = f"cover-{len(books) + 1:02d}.jpg"
    shutil.copyfile(source_cover, DEST / "fixtures" / name)
    books.append({
        "id": f"shelf-{len(books) + 1:02d}",
        "title": row["name"],
        "author": row["author"],
        "cover": name,
        "status": row["latest_chapter_title"] or "",
        "totalChapters": row["total_chapter_num"],
        "type": row["type"],
        "isOnline": True,
        "coverSha256": digest(source_cover),
    })

def normalized(value):
    return re.sub(r"[\W_]", "", value or "")

epub_sources = []
epub_candidates = list((SOURCE / "build/epub-phase1-20261108/inputs").glob("*.epub"))
epub_candidates += list((SOURCE / "build/epub-phase1-20261108/supplement/inputs").glob("*.epub"))
for epub in epub_candidates:
    with zipfile.ZipFile(epub) as archive:
        container = ET.fromstring(archive.read("META-INF/container.xml"))
        opf_path = next(e.attrib["full-path"] for e in container.iter() if e.tag.endswith("rootfile"))
        package = ET.fromstring(archive.read(opf_path))
        title = next((e.text for e in package.iter() if e.tag.endswith("}title")), "") or ""
        author = next((e.text for e in package.iter() if e.tag.endswith("}creator")), "") or ""
        match = next((row for row in rows if normalized(row["name"]) == normalized(title)), None)
        if match is None:
            # A title with subtitle may be represented by its main title in the
            # earlier real shelf. Never match a wholly unrelated short title.
            match = next((row for row in rows if len(normalized(row["name"])) >= 4 and normalized(title).startswith(normalized(row["name"]))), None)
        if match is None or any(b["title"] == match["name"] for b in books):
            epub_sources.append({"source": str(epub.relative_to(SOURCE)).replace('\\', '/'), "metadataTitle": title, "matched": match is not None, "included": False})
            continue
        manifest = [e for e in package.iter() if e.tag.endswith("}item")]
        cover_id = next((e.attrib.get("content") for e in package.iter() if e.tag.endswith("}meta") and e.attrib.get("name") == "cover"), None)
        cover_item = next((e for e in manifest if "cover-image" in e.attrib.get("properties", "").split()), None)
        if cover_item is None:
            cover_item = next((e for e in manifest if e.attrib.get("id") == cover_id), None)
        if cover_item is None:
            continue
        entry = posixpath.normpath(posixpath.join(posixpath.dirname(opf_path), cover_item.attrib["href"]))
        content = archive.read(entry)
        ext = Path(entry).suffix.lower()
        name = f"cover-{len(books) + 1:02d}{ext}"
        (DEST / "fixtures" / name).write_bytes(content)
        books.append({"id": f"shelf-{len(books) + 1:02d}", "title": match["name"], "author": match["author"] or author, "cover": name,
            "status": "本地 EPUB", "totalChapters": match["total_chapter_num"], "type": match["type"], "isOnline": False,
            "coverSha256": hashlib.sha256(content).hexdigest()})
        epub_sources.append({"source": str(epub.relative_to(SOURCE)).replace('\\', '/'), "metadataTitle": title, "matched": True, "included": True,
            "sourceSha256": digest(epub), "entry": entry, "extractedCoverSha256": hashlib.sha256(content).hexdigest()})
(DEST / "fixtures/manifest.json").write_text(json.dumps({"books": books}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

theme = read("lib/ui/theme/app_theme.dart")
harness = read("tool/liquid_v4_render/render_test.dart")
token_class = between(theme, "class AppLiquidTokens", "abstract final class AppTheme")
token_class = token_class[:token_class.rfind("///")].rstrip() if "///" in token_class[token_class.rfind("}\n") + 2:] else token_class
# Exact class ends before AppTheme's documentation; use balanced braces.
def class_block(text, name):
    at = text.index("class " + name)
    brace = text.index("{", at)
    depth = 1
    cursor = brace + 1
    while depth:
        if text[cursor] == "{": depth += 1
        elif text[cursor] == "}": depth -= 1
        cursor += 1
    return text[at:cursor] + "\n"

token_class = class_block(theme, "AppLiquidTokens")
token_expr = between(theme, "final liquidTokens = AppLiquidTokens(", "    // 导航悬停洗色")
token_expr = token_expr.replace("final liquidTokens =", "return", 1)
deep_backdrop = read("lib/ui/theme/liquid_backdrop.dart")
deep_glass = read("lib/ui/theme/liquid_glass.dart")
deep_card = read("lib/ui/bookshelf/shelf_book_card.dart")
deep_shell = read("lib/ui/bookshelf/book_card_surface.dart")
deep_toolbar = read("lib/ui/bookshelf/shelf_toolbar.dart")

def without_imports(source):
    return "\n".join(line for line in source.splitlines() if not line.startswith("import "))

renames = {
    "AppLiquidTokens": "_DeepTokens",
    "LiquidBackdropPainter": "_DeepBackdropPainter",
    "LiquidGlassRimPainter": "_DeepGlassRimPainter",
    "LiquidWellRimPainter": "_DeepWellRimPainter",
    "LiquidGlassSurface": "_DeepGlassSurface",
    "ShelfBookCard": "_DeepShelfBookCard",
    "BookCardSurface": "_DeepBookCardSurface",
    "_BookCardSurfaceState": "_DeepBookCardSurfaceState",
    "ShelfSearchWell": "_DeepSearchWell",
    "ShelfGroupChip": "_DeepGroupChip",
}

def adapt_deep(source):
    source = without_imports(source)
    for old in sorted(renames, key=len, reverse=True):
        source = source.replace(old, renames[old])
    source = source.replace("AppTheme.layoutOf(context)", "_deepLayout(context)")
    source = source.replace("theme.extension<_DeepTokens>()", "_deepTokens(theme.brightness == Brightness.dark)")
    source = source.replace("Theme.of(context).extension<_DeepTokens>()", "_deepTokens(Theme.of(context).brightness == Brightness.dark)")
    # Explicitly nullable preserves the original production branching without
    # changing its render path; all study themes provide the frozen tokens.
    source = source.replace("final liquid = _deepTokens", "final _DeepTokens? liquid = _deepTokens")
    return source

# Freeze the GLM drawing implementation already stored in the earlier renderer.
legacy_constants = between(harness, "List<BoxShadow> _shadows(", "// ══════════════════════════════════════════════════════════════\n// 1.")
legacy = between(harness, "class LegacyLiquid", "// ══════════════════════════════════════════════════════════════\n// 2.")
legacy = legacy.replace("SampleBook", "_FrozenBook").replace("RawImage(image: sample.cover, fit: BoxFit.cover)", "sample.cover")

header = """// Frozen comparison adapters. Generated from the pre-existing GLM 1.0.96
// renderer and the existing, uncommitted DeepSeek waterline study. These are
// reference surfaces only; no production theme is replaced. See provenance.json.
// ignore_for_file: unused_element, unnecessary_null_comparison, dead_code
import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/ui/theme/app_icons.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';

const kLegacyCardRadius = 10.0;
const kLegacyControlRadius = 8.0;

class _FrozenBook {
  const _FrozenBook(this.book, this.cover);
  final Book book;
  final Widget cover;
}

AppLayoutTokens _deepLayout(BuildContext context) =>
  AppTheme.layoutOf(context).copyWith(bookCardRadius: 14, controlRadius: 10);

_DeepTokens _deepTokens(bool dark) {
  final primary = dark ? const Color(0xFF62C9DE) : const Color(0xFF0B6E8F);
"""
header += adapt_deep(token_expr) + "\n}\n"
adapters = """
ThemeData comparisonTheme({required bool dark, required bool deepseek}) {
  final theme = dark
      ? AppTheme.dark(profile: AppVisualProfile.liquid)
      : AppTheme.light(profile: AppVisualProfile.liquid);
  if (!deepseek) return theme;
  final tokens = _deepTokens(dark);
  return theme.copyWith(
    appBarTheme: theme.appBarTheme.copyWith(backgroundColor: Colors.transparent),
    navigationRailTheme: theme.navigationRailTheme.copyWith(
      backgroundColor: tokens.barFill,
      indicatorColor: tokens.barIndicatorFill,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: tokens.barIndicatorBorder),
      ),
    ),
  );
}

Widget comparisonBackdrop({required bool dark, required bool deepseek, required Widget child}) {
  return CustomPaint(
    painter: deepseek
        ? _DeepBackdropPainter(dark ? Brightness.dark : Brightness.light)
        : LegacyBackdropPainter(dark ? Brightness.dark : Brightness.light),
    child: child,
  );
}

Widget comparisonCard({
  required BuildContext context,
  required bool dark,
  required bool deepseek,
  required Widget cover,
  required String title,
  required String author,
  required String status,
  required bool selected,
  required VoidCallback onTap,
  bool selectionMode = false,
  bool hovered = false,
  bool isOnline = true,
}) {
  final book = Book(bookUrl: isOnline ? 'https://fixture.invalid/book' : 'fixture-local.epub', name: title,
    author: author, latestChapterTitle: status);
  if (deepseek) {
    return _DeepShelfBookCard(
      book: book, cover: cover, selected: selected,
      showSelectionMark: selectionMode, isOnline: isOnline, isManga: false,
      onTap: onTap, onLongPress: () {}, onSecondaryTap: () {},
    );
  }
  return GestureDetector(
    onTap: onTap,
    child: LegacyGlassCard(sample: _FrozenBook(book, cover), selected: selected,
      hovered: hovered, showSelectionMark: selectionMode),
  );
}

Widget comparisonSearch({
  required bool dark,
  required bool deepseek,
  required TextEditingController controller,
  required FocusNode focusNode,
  required ValueChanged<String> onChanged,
}) {
  if (deepseek) return _DeepSearchWell(controller: controller,
      focusNode: focusNode, onChanged: onChanged);
  return LegacySearchWell(brightness: dark ? Brightness.dark : Brightness.light,
      focus: focusNode.hasFocus);
}

Widget comparisonChip({
  required BuildContext context,
  required bool dark,
  required bool deepseek,
  required String label,
  required IconData icon,
  required bool selected,
  required VoidCallback onSelected,
}) {
  if (deepseek) return _DeepGroupChip(label: label, icon: icon,
      selected: selected, onSelected: onSelected);
  return GestureDetector(onTap: onSelected, child: legacyChip(context,
      dark ? Brightness.dark : Brightness.light, label,
      selected: selected, icon: icon));
}
"""
shell = between(harness, "enum Variant {", "// ══════════════════════════════════════════════════════════════\n// 3.")
shell = shell.replace("SampleBook", "_FrozenBook").replace("ShelfShell", "_FrozenShelfShell").replace("ShellSpec", "_FrozenShellSpec").replace("Variant", "_FrozenVariant")
shell = shell.replace("ShelfBookCard", "_DeepShelfBookCard").replace("ShelfSearchWell", "_DeepSearchWell").replace("ShelfGroupChip", "_DeepGroupChip").replace("LiquidBackdropPainter", "_DeepBackdropPainter")
shell = shell.replace("RawImage(image: sample.cover, fit: BoxFit.cover)", "sample.cover")
shell = shell.replace("shellTheme", "_frozenShellTheme")
begin_theme = shell.index("ThemeData _frozenShellTheme(")
end_theme = shell.index("final TextEditingController", begin_theme)
shell = shell[:begin_theme] + "ThemeData _frozenShellTheme(_FrozenVariant variant, Brightness brightness) => comparisonTheme(dark: brightness == Brightness.dark, deepseek: variant == _FrozenVariant.v4);\n\n" + shell[end_theme:]
shell = shell.replace("searchController", "_frozenSearchController").replace("searchFocusNode", "_frozenSearchFocusNode")
shell = shell.replace("this.selectedIndex,", "this.selectedIndex,\n    this.selectedIndices = const {},")
shell = shell.replace("final int? selectedIndex;", "final int? selectedIndex;\n  final Set<int> selectedIndices;")
shell = shell.replace("final selected = spec.selectionMode && spec.selectedIndex == index;", "final selected = spec.selectionMode && (spec.selectedIndex == index || spec.selectedIndices.contains(index));")
shell = shell.replace("ValueKey('v4-card-$index')", "ValueKey('comparison-card-$index')").replace("ValueKey('legacy-card-$index')", "ValueKey('comparison-card-$index')")
public_shell = """
/// One real book record and its decoded cover, shared unchanged by all variants.
class ComparisonBook {
  const ComparisonBook({required this.title, required this.author,
    required this.status, required this.cover, this.isOnline = true});
  final String title;
  final String author;
  final String status;
  final Widget cover;
  final bool isOnline;
}

/// Complete earlier shelf shell: original navigation/header/search/groups/grid.
/// The six-column 0.7-aspect grid and theme-sized rail follow the earlier renderer.
/// Its own MaterialApp deliberately isolates the frozen reference theme.
class ComparisonShelf extends StatelessWidget {
  const ComparisonShelf({super.key, required this.dark, required this.deepseek,
    required this.books, this.selectionMode = false, this.selectedIndex,
    this.selectedIndices = const {},
    this.hoverIndex, this.gridOnly = false});
  final bool dark;
  final bool deepseek;
  final List<ComparisonBook> books;
  final bool selectionMode;
  final int? selectedIndex;
  final Set<int> selectedIndices;
  final int? hoverIndex;
  final bool gridOnly;
  @override
  Widget build(BuildContext context) => _FrozenShelfShell(spec: _FrozenShellSpec(
    variant: deepseek ? _FrozenVariant.v4 : _FrozenVariant.legacy,
    brightness: dark ? Brightness.dark : Brightness.light,
    books: books.map((b) => _FrozenBook(Book(
      bookUrl: b.isOnline ? 'https://fixture.invalid/book' : 'fixture-local.epub',
      name: b.title, author: b.author,
      latestChapterTitle: b.status), b.cover)).toList(),
    selectionMode: selectionMode, selectedIndex: selectedIndex,
    selectedIndices: selectedIndices,
    hoverIndex: hoverIndex, gridOnly: gridOnly,
  ));
}
"""
parts = [header, adapt_deep(token_class), adapt_deep(deep_backdrop),
         adapt_deep(deep_glass), adapt_deep(deep_shell), adapt_deep(deep_card),
         adapt_deep(deep_toolbar), legacy_constants, legacy, adapters, shell, public_shell]
(DEST / "comparison_surfaces.dart").write_text("\n\n".join(parts), encoding="utf-8")

source_files = [
  "tool/liquid_v4_render/render_test.dart", "lib/ui/theme/app_theme.dart",
  "lib/ui/theme/liquid_backdrop.dart", "lib/ui/theme/liquid_glass.dart",
  "lib/ui/bookshelf/book_card_surface.dart", "lib/ui/bookshelf/shelf_book_card.dart",
  "lib/ui/bookshelf/shelf_toolbar.dart",
]
provenance = {
  "baseline": {"version": "1.0.96+192", "commit": "0e7f6a14"},
  "deepseek": {"branch": "feat/liquid-v4-waterline", "state": "existing uncommitted worktree snapshot", "filesSha256": {p: digest(SOURCE / p) for p in source_files}},
  "fixture": {"source": "earlier rendering snapshot build/liquid-theme-phase1-20261112/render-liquid.db", "openedReadOnlyImmutable": True, "snapshotSha256": digest(db_path), "coverCount": len(books), "displayFieldsOnly": True, "originalCoverCacheManifestSha256": digest(snapshot / "cover-cache.json"), "epubExtraction": epub_sources},
  "comparisonConditions": {"priorLogicalWindow": [1280, 800], "priorPixelRatio": 2, "sameRecordsAndCoverBytesAcrossAllThreeVariants": True, "font": "Microsoft YaHei, platform system font", "adapters": "GLM frozen from existing renderer; DeepSeek frozen from existing source; common shell geometry is supplied by study harness", "caveat": "GLM search and chip are frozen drawing adapters, not interactive production widgets; DeepSeek retains production structure and state handling."},
}
(DEST / "provenance.json").write_text(json.dumps(provenance, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(json.dumps({"books": books, "comparisonLines": sum(p.count("\n") for p in parts)}, ensure_ascii=False))
