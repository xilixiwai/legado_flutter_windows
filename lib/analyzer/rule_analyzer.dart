class RuleAnalyzer {
  /// Interleaves non-empty branches up to the first branch's length.
  /// Later short branches skip absent items; later long tails are omitted.
  static List<T> interleave<T>(Iterable<List<T>> branches) {
    final effective = branches.where((items) => items.isNotEmpty).toList();
    if (effective.isEmpty) return <T>[];
    return [
      for (var row = 0; row < effective.first.length; row++)
        for (final items in effective)
          if (row < items.length) items[row],
    ];
  }

  final String _queue;
  int _pos = 0;
  int _start = 0;
  int _startX = 0;
  final List<String> _rule = [];
  int _step = 0;
  String elementsType = '';
  final bool _code;

  RuleAnalyzer(this._queue, {this._code = false});

  void trim() {
    if (_pos < _queue.length &&
        (_queue[_pos] == '@' || _queue[_pos].codeUnitAt(0) < 0x21)) {
      _pos++;
      while (_pos < _queue.length &&
          (_queue[_pos] == '@' || _queue[_pos].codeUnitAt(0) < 0x21)) {
        _pos++;
      }
      _start = _pos;
      _startX = _pos;
    }
  }

  void reSetPos() {
    _pos = 0;
    _startX = 0;
    _start = 0;
    _rule.clear();
  }

  bool _consumeTo(String seq) {
    _start = _pos;
    var inSingleQuote = false;
    var inDoubleQuote = false;
    var pos = _pos;

    while (pos < _queue.length) {
      final c = _queue[pos];
      if (c == "'" && !inDoubleQuote) {
        inSingleQuote = !inSingleQuote;
      } else if (c == '"' && !inSingleQuote) {
        inDoubleQuote = !inDoubleQuote;
      }

      if (!inSingleQuote && !inDoubleQuote && _queue.startsWith(seq, pos)) {
        _pos = pos;
        return true;
      }
      pos++;
    }
    return false;
  }

  bool _consumeToAny(List<String> seq) {
    var pos = _pos;
    var inSingleQuote = false;
    var inDoubleQuote = false;

    while (pos != _queue.length) {
      final c = _queue[pos];
      if (c == "'" && !inDoubleQuote) {
        inSingleQuote = !inSingleQuote;
      } else if (c == '"' && !inSingleQuote) {
        inDoubleQuote = !inDoubleQuote;
      }

      if (!inSingleQuote && !inDoubleQuote) {
        for (final s in seq) {
          if (_queue.startsWith(s, pos)) {
            _step = s.length;
            _pos = pos;
            return true;
          }
        }
      }
      pos++;
    }
    return false;
  }

  int _findToAny(List<String> chars) {
    var pos = _pos;
    while (pos != _queue.length) {
      for (final c in chars) {
        if (c.length == 1 && _queue[pos] == c) {
          return pos;
        }
      }
      pos++;
    }
    return -1;
  }

  bool _chompCodeBalanced(String open, String close) {
    var pos = _pos;
    var depth = 0;
    var otherDepth = 0;
    var inSingleQuote = false;
    var inDoubleQuote = false;

    do {
      // A trailing escape may advance one position past the end.
      if (pos >= _queue.length) break;
      final c = _queue[pos++];
      if (c != '\\') {
        if (c == "'" && !inDoubleQuote) {
          inSingleQuote = !inSingleQuote;
        } else if (c == '"' && !inSingleQuote) {
          inDoubleQuote = !inDoubleQuote;
        }
        if (inSingleQuote || inDoubleQuote) continue;
        if (c == '[') {
          depth++;
        } else if (c == ']') {
          depth--;
        } else if (depth == 0) {
          if (c == open) {
            otherDepth++;
          } else if (c == close) {
            otherDepth--;
          }
        }
      } else {
        pos++;
      }
    } while (depth > 0 || otherDepth > 0);

    if (depth > 0 || otherDepth > 0) return false;
    _pos = pos;
    return true;
  }

  bool _chompRuleBalanced(String open, String close) {
    var pos = _pos;
    var depth = 0;
    var inSingleQuote = false;
    var inDoubleQuote = false;

    do {
      if (pos >= _queue.length) break;
      final c = _queue[pos++];
      if (c == "'" && !inDoubleQuote) {
        inSingleQuote = !inSingleQuote;
      } else if (c == '"' && !inSingleQuote) {
        inDoubleQuote = !inDoubleQuote;
      }
      if (inSingleQuote || inDoubleQuote) continue;
      if (c == '\\') {
        pos++;
        continue;
      }
      if (c == open) {
        depth++;
      } else if (c == close) {
        depth--;
      }
    } while (depth > 0);

    if (depth > 0) return false;
    _pos = pos;
    return true;
  }

  bool _chompBalanced(String open, String close) {
    if (_code) {
      return _chompCodeBalanced(open, close);
    }
    return _chompRuleBalanced(open, close);
  }

  List<String> splitRule([List<String>? split]) {
    _rule.clear();
    if (split == null) {
      return _splitRuleContinue();
    }

    if (split.length == 1) {
      elementsType = split[0];
      if (!_consumeTo(elementsType)) {
        _rule.add(_queue.substring(_startX));
        return _rule;
      }
      _step = elementsType.length;
      return _splitRuleContinue();
    }

    if (!_consumeToAny(split)) {
      _rule.add(_queue.substring(_startX));
      return _rule;
    }

    final end = _pos;
    _pos = _start;

    while (true) {
      final st = _findToAny(['[', '(']);
      if (st == -1) {
        _rule.add(_queue.substring(_startX, end));
        elementsType = _queue.substring(end, end + _step);
        _pos = end + _step;
        while (_consumeTo(elementsType)) {
          _rule.add(_queue.substring(_start, _pos));
          _pos += _step;
        }
        _rule.add(_queue.substring(_pos));
        return _rule;
      }

      if (st > end) {
        _rule.add(_queue.substring(_startX, end));
        elementsType = _queue.substring(end, end + _step);
        _pos = end + _step;
        while (_consumeTo(elementsType) && _pos < st) {
          _rule.add(_queue.substring(_start, _pos));
          _pos += _step;
        }
        if (_pos > st) {
          _startX = _start;
          return _splitRuleContinue();
        } else {
          _rule.add(_queue.substring(_pos));
          return _rule;
        }
      }

      _pos = st;
      final next = _queue[_pos] == '[' ? ']' : ')';
      if (!_chompBalanced(_queue[_pos], next)) {
        throw FormatException('${_queue.substring(0, _start)}后未平衡');
      }
      if (end <= _pos) {
        _start = _pos;
        return splitRule(split);
      }
    }
  }

  List<String> _splitRuleContinue() {
    while (true) {
      final end = _pos;
      _pos = _start;

      while (true) {
        final st = _findToAny(['[', '(']);
        if (st == -1) {
          _rule.add(_queue.substring(_startX, end));
          _pos = end + _step;
          while (_consumeTo(elementsType)) {
            _rule.add(_queue.substring(_start, _pos));
            _pos += _step;
          }
          _rule.add(_queue.substring(_pos));
          return _rule;
        }

        if (st > end) {
          _rule.add(_queue.substring(_startX, end));
          _pos = end + _step;
          while (_consumeTo(elementsType) && _pos < st) {
            _rule.add(_queue.substring(_start, _pos));
            _pos += _step;
          }
          if (_pos > st) {
            _startX = _start;
            break;
          } else {
            _rule.add(_queue.substring(_pos));
            return _rule;
          }
        }

        _pos = st;
        final next = _queue[_pos] == '[' ? ']' : ')';
        if (!_chompBalanced(_queue[_pos], next)) {
          throw FormatException('${_queue.substring(0, _start)}后未平衡');
        }
        if (end <= _pos) {
          _start = _pos;
          if (!_consumeTo(elementsType)) {
            _rule.add(_queue.substring(_startX));
            return _rule;
          }
          break;
        }
      }
    }
  }

  String innerRule({
    required String inner,
    int startStep = 1,
    int endStep = 1,
    required String? Function(String) replacer,
  }) {
    final st = StringBuffer();
    while (_consumeTo(inner)) {
      final posPre = _pos;
      if (_chompCodeBalanced('{', '}')) {
        final frv = replacer(
          _queue.substring(posPre + startStep, _pos - endStep),
        );
        if (frv != null && frv.isNotEmpty) {
          st.write(_queue.substring(_startX, posPre));
          st.write(frv);
          _startX = _pos;
          continue;
        }
      }
      _pos += inner.length;
    }
    if (_startX == 0) return '';
    st.write(_queue.substring(_startX));
    return st.toString();
  }

  String innerRuleSimple({
    required String startStr,
    required String endStr,
    required String? Function(String) replacer,
  }) {
    final st = StringBuffer();
    while (_consumeTo(startStr)) {
      _pos += startStr.length;
      final posPre = _pos;
      if (_consumeTo(endStr)) {
        final frv = replacer(_queue.substring(posPre, _pos));
        st.write(_queue.substring(_startX, posPre - startStr.length));
        st.write(frv ?? '');
        _pos += endStr.length;
        _startX = _pos;
      }
    }
    if (_startX == 0) return _queue;
    st.write(_queue.substring(_startX));
    return st.toString();
  }
}
