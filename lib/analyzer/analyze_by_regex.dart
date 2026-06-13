class AnalyzeByRegex {
  static List<String>? getElement(String content, List<String> regs, {int index = 0}) {
    if (regs.isEmpty || index >= regs.length) return null;

    final pattern = RegExp(regs[index], dotAll: true);
    final match = pattern.firstMatch(content);

    if (match == null) return null;

    if (index + 1 == regs.length) {
      final info = <String>[];
      for (var i = 0; i <= match.groupCount; i++) {
        info.add(match.group(i) ?? '');
      }
      return info;
    } else {
      final result = StringBuffer();
      for (final m in pattern.allMatches(content)) {
        result.write(m.group(0));
      }
      return getElement(result.toString(), regs, index: index + 1);
    }
  }

  static List<List<String>> getElements(String content, List<String> regs, {int index = 0}) {
    if (regs.isEmpty || index >= regs.length) return [];

    final pattern = RegExp(regs[index], dotAll: true);
    final matches = pattern.allMatches(content).toList();

    if (matches.isEmpty) return [];

    if (index + 1 == regs.length) {
      final books = <List<String>>[];
      for (final match in matches) {
        final info = <String>[];
        for (var i = 0; i <= match.groupCount; i++) {
          info.add(match.group(i) ?? '');
        }
        books.add(info);
      }
      return books;
    } else {
      final result = StringBuffer();
      for (final match in matches) {
        result.write(match.group(0));
      }
      return getElements(result.toString(), regs, index: index + 1);
    }
  }

  static String replaceGroup(String content, String regex, String replacement) {
    final pattern = RegExp(regex, dotAll: true);
    return content.replaceAllMapped(pattern, (match) {
      var result = replacement;
      for (var i = 0; i <= match.groupCount; i++) {
        result = result.replaceAll('\$$i', match.group(i) ?? '');
      }
      return result;
    });
  }

  static String? matchGroup(String content, String regex, int groupIndex) {
    final pattern = RegExp(regex, dotAll: true);
    final match = pattern.firstMatch(content);
    if (match == null) return null;
    if (groupIndex < 0 || groupIndex > match.groupCount) return null;
    return match.group(groupIndex);
  }

  static List<String> matchAllGroup(String content, String regex, int groupIndex) {
    final pattern = RegExp(regex, dotAll: true);
    final result = <String>[];
    for (final match in pattern.allMatches(content)) {
      if (groupIndex >= 0 && groupIndex <= match.groupCount) {
        result.add(match.group(groupIndex) ?? '');
      }
    }
    return result;
  }
}
