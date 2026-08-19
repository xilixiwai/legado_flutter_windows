/// Maps TTS sentence indices back to the reader pages that supplied them.
///
/// TTS receives the remaining rendered page text joined with newlines. Mapping
/// against that exact input keeps duplicate sentences ordered and avoids an
/// expensive full-chapter search on every playback callback.
abstract final class TtsPageSync {
  static List<int> mapSentencesToPages({
    required List<String> pageTexts,
    required List<String> sentences,
  }) {
    if (sentences.isEmpty) return const [];
    if (pageTexts.isEmpty) return List<int>.filled(sentences.length, 0);

    final pageStarts = <int>[];
    var joinedLength = 0;
    for (var i = 0; i < pageTexts.length; i++) {
      pageStarts.add(joinedLength);
      joinedLength += pageTexts[i].length;
      if (i < pageTexts.length - 1) joinedLength++;
    }
    final joinedText = pageTexts.join('\n');

    final result = <int>[];
    var searchOffset = 0;
    var lastPage = 0;
    for (final rawSentence in sentences) {
      final sentence = rawSentence.trim();
      if (sentence.isEmpty) {
        result.add(lastPage);
        continue;
      }

      final matchOffset = joinedText.indexOf(sentence, searchOffset);
      if (matchOffset < 0) {
        // Keep playback progress monotonic if an engine normalizes a segment.
        result.add(lastPage);
        continue;
      }

      while (lastPage + 1 < pageStarts.length &&
          matchOffset >= pageStarts[lastPage + 1]) {
        lastPage++;
      }
      result.add(lastPage);
      searchOffset = matchOffset + sentence.length;
    }
    return result;
  }
}
