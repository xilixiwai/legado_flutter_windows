/// Finite list identity and generated decoration, never part of body text.
class EpubListItem {
  static const types = {
    'none',
    'disc',
    'circle',
    'square',
    'decimal',
    'decimal-leading-zero',
    'lower-alpha',
    'upper-alpha',
    'lower-latin',
    'upper-latin',
    'lower-roman',
    'upper-roman',
  };
  final String id;
  final List<String> groups;
  final String type;
  final int ordinal;
  final bool first;
  final bool manual;
  const EpubListItem({
    required this.id,
    required this.groups,
    required this.type,
    required this.ordinal,
    this.first = true,
    this.manual = false,
  });
  int get depth => groups.length;
  String get label {
    if (manual || type == 'none') return '';
    if (type == 'disc') return '•';
    if (type == 'circle') return '◦';
    if (type == 'square') return '▪';
    var value = '$ordinal';
    if (type == 'decimal-leading-zero' && ordinal.abs() < 10) {
      value = '${ordinal < 0 ? '-' : ''}0${ordinal.abs()}';
    } else if (type.contains('alpha') || type.contains('latin')) {
      if (ordinal > 0) {
        var n = ordinal;
        value = '';
        while (n > 0) {
          n--;
          value = String.fromCharCode(97 + n % 26) + value;
          n ~/= 26;
        }
      }
    } else if (type.contains('roman') && ordinal > 0 && ordinal < 4000) {
      var n = ordinal;
      value = '';
      for (final (number, glyph) in [
        (1000, 'm'),
        (900, 'cm'),
        (500, 'd'),
        (400, 'cd'),
        (100, 'c'),
        (90, 'xc'),
        (50, 'l'),
        (40, 'xl'),
        (10, 'x'),
        (9, 'ix'),
        (5, 'v'),
        (4, 'iv'),
        (1, 'i'),
      ]) {
        while (n >= number) {
          value += glyph;
          n -= number;
        }
      }
    }
    return '${type.startsWith('upper-') ? value.toUpperCase() : value}.';
  }

  EpubListItem continuation() => EpubListItem(
    id: id,
    groups: groups,
    type: type,
    ordinal: ordinal,
    first: false,
    manual: manual,
  );
  Map<String, Object> toJson() => {
    'id': id,
    'g': groups,
    't': type,
    'n': ordinal,
    if (!first) 'f': false,
    if (manual) 'm': true,
  };
  factory EpubListItem.fromJson(dynamic data) {
    final m = data as Map<String, dynamic>;
    final groups = (m['g'] as List).cast<String>();
    if (groups.isEmpty || !types.contains(m['t'])) {
      throw const FormatException('Invalid list item');
    }
    return EpubListItem(
      id: m['id'] as String,
      groups: groups,
      type: m['t'] as String,
      ordinal: m['n'] as int,
      first: m['f'] != false,
      manual: m['m'] == true,
    );
  }
  // Only unambiguous written labels suppress generated decoration. Ordinary
  // numbers such as years, decimal quantities and prose remain untouched.
  static bool hasWrittenLabel(String text) => RegExp(
    r'^(?:[•◦▪●○■]\s*|\[\d+\]|[（(](?:\d+|[一二三四五六七八九十百]+)[)）]|\d+[、．)]|\d+\.(?!\d)|[一二三四五六七八九十百]+、|(?:[A-Za-z]|[ivxlcdmIVXLCDM]+)[.)]\s)',
  ).hasMatch(text.trimLeft());
}
