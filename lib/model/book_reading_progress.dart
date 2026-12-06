/// Maps persisted directory positions to readable chapter positions without
/// changing the raw indices used by the reader, bookmarks, or media players.
class ChapterProgress {
  ChapterProgress._(this._readableIndices);

  factory ChapterProgress.fromEntries(
    Iterable<({int index, bool isVolume})> entries,
  ) {
    final readableIndices = [
      for (final entry in entries)
        if (!entry.isVolume) entry.index,
    ]..sort();
    return ChapterProgress._(readableIndices);
  }

  final List<int> _readableIndices;

  int get total => _readableIndices.length;

  /// A volume heading maps to the next readable item; a trailing heading or
  /// stale position stays on the last readable item and never proves completion.
  int effectiveIndexFor(int rawIndex) {
    if (_readableIndices.isEmpty) return 0;
    var low = 0;
    var high = _readableIndices.length;
    while (low < high) {
      final middle = low + ((high - low) ~/ 2);
      if (_readableIndices[middle] < rawIndex) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low.clamp(0, total - 1);
  }
}

/// P1 progress uses the readable chapter index only. Page number and media time
/// do not establish that the final chapter has been completed.
class BookReadingProgress {
  const BookReadingProgress._(this.value, this.label);

  final double value;
  final String label;

  static BookReadingProgress? calculate({
    required int chapterIndex,
    required int totalChapters,
  }) {
    if (totalChapters <= 0) return null;
    final ratio = (chapterIndex / totalChapters).clamp(0.0, 0.99);
    final label = ratio > 0 && ratio < 0.01
        ? '<1%'
        : '${(ratio * 100).round().clamp(0, 99)}%';
    return BookReadingProgress._(ratio, label);
  }
}
