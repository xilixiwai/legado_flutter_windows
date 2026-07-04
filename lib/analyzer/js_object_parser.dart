/// JS 对象字面量解析器
/// 能解析 {ret: 0, msg: OK, summary: "包含"引号"的字符串"} 这类非标准 JSON
class JsObjectParser {
  final String _input;
  int _pos = 0;

  JsObjectParser(this._input);

  /// 解析 JS 对象字面量，返回 Dart 对象
  static dynamic parse(String input) {
    final parser = JsObjectParser(input.trim());
    return parser._parseValue();
  }

  String get _current => _pos < _input.length ? _input[_pos] : '';

  void _skipWhitespace() {
    while (_pos < _input.length && _input[_pos].trim().isEmpty) {
      _pos++;
    }
  }

  void _skipComment() {
    if (_current == '/' && _pos + 1 < _input.length) {
      if (_input[_pos + 1] == '/') {
        // 单行注释
        while (_pos < _input.length && _input[_pos] != '\n') {
          _pos++;
        }
      } else if (_input[_pos + 1] == '*') {
        // 多行注释
        _pos += 2;
        while (_pos + 1 < _input.length && !(_input[_pos] == '*' && _input[_pos + 1] == '/')) {
          _pos++;
        }
        _pos += 2;
      }
    }
  }

  dynamic _parseValue() {
    _skipWhitespace();
    _skipComment();
    _skipWhitespace();

    if (_pos >= _input.length) return null;

    switch (_current) {
      case '{':
        return _parseObject();
      case '[':
        return _parseArray();
      case '"':
      case "'":
        return _parseQuotedString();
      case 't':
      case 'f':
        return _parseBoolean();
      case 'n':
        return _parseNull();
      default:
        if (_current == '-' || _current == '.' || _isDigit(_current)) {
          try {
            return _parseNumber();
          } catch (e) {
            // 数字解析失败，回退到无引号字符串
            return _parseUnquotedString();
          }
        }
        // 无引号的字符串值（如 OK, 玄幻 等）
        return _parseUnquotedString();
    }
  }

  Map<String, dynamic> _parseObject() {
    final map = <String, dynamic>{};
    _pos++; // 跳过 {

    while (_pos < _input.length) {
      _skipWhitespace();
      _skipComment();
      _skipWhitespace();

      if (_current == '}') {
        _pos++;
        return map;
      }

      // 解析 key
      String key;
      if (_current == '"' || _current == "'") {
        key = _parseQuotedString();
      } else {
        key = _parseUnquotedKey();
      }

      _skipWhitespace();

      // 跳过冒号
      if (_current == ':') {
        _pos++;
      }

      // 解析 value
      final value = _parseValue();
      map[key] = value;

      _skipWhitespace();

      // 跳过逗号
      if (_current == ',') {
        _pos++;
      }
    }

    return map;
  }

  List<dynamic> _parseArray() {
    final list = <dynamic>[];
    _pos++; // 跳过 [

    while (_pos < _input.length) {
      _skipWhitespace();
      _skipComment();
      _skipWhitespace();

      if (_current == ']') {
        _pos++;
        return list;
      }

      list.add(_parseValue());

      _skipWhitespace();

      if (_current == ',') {
        _pos++;
      }
    }

    return list;
  }

  String _parseQuotedString() {
    final quote = _current;
    _pos++; // 跳过开始引号

    final buffer = StringBuffer();
    while (_pos < _input.length && _input[_pos] != quote) {
      if (_input[_pos] == '\\' && _pos + 1 < _input.length) {
        _pos++;
        switch (_input[_pos]) {
          case 'n':
            buffer.write('\n');
          case 'r':
            buffer.write('\r');
          case 't':
            buffer.write('\t');
          case '\\':
            buffer.write('\\');
          case '"':
            buffer.write('"');
          case "'":
            buffer.write("'");
          default:
            buffer.write(_input[_pos]);
        }
      } else {
        buffer.write(_input[_pos]);
      }
      _pos++;
    }

    if (_pos < _input.length) {
      _pos++; // 跳过结束引号
    }

    return buffer.toString();
  }

  String _parseUnquotedKey() {
    final start = _pos;
    while (_pos < _input.length &&
        (_isAlphaNumeric(_input[_pos]) || _input[_pos] == '_' || _input[_pos] == '\$')) {
      _pos++;
    }
    return _input.substring(start, _pos);
  }

  String _parseUnquotedString() {
    final start = _pos;
    // 无引号字符串：直到遇到逗号、右括号、右方括号或结尾
    while (_pos < _input.length &&
        _input[_pos] != ',' &&
        _input[_pos] != '}' &&
        _input[_pos] != ']') {
      _pos++;
    }
    // 去除尾部空白
    var result = _input.substring(start, _pos).trim();
    // 去除尾部逗号
    if (result.endsWith(',')) {
      result = result.substring(0, result.length - 1).trim();
    }
    return result;
  }

  num _parseNumber() {
    final start = _pos;
    if (_current == '-') _pos++;

    // 必须至少有一位数字
    if (_pos >= _input.length || !_isDigit(_input[_pos])) {
      _pos = start;
      throw FormatException('Not a number at position $_pos');
    }

    while (_pos < _input.length && _isDigit(_input[_pos])) {
      _pos++;
    }

    if (_pos < _input.length && _input[_pos] == '.') {
      _pos++;
      // 小数点后必须有数字
      if (_pos >= _input.length || !_isDigit(_input[_pos])) {
        _pos = start;
        throw FormatException('Invalid decimal at position $_pos');
      }
      while (_pos < _input.length && _isDigit(_input[_pos])) {
        _pos++;
      }
    }

    // 检查是否有指数部分（科学计数法）
    if (_pos < _input.length && (_input[_pos] == 'e' || _input[_pos] == 'E')) {
      final expStart = _pos;
      _pos++;
      if (_pos < _input.length && (_input[_pos] == '+' || _input[_pos] == '-')) {
        _pos++;
      }
      // 指数部分必须有数字
      if (_pos < _input.length && _isDigit(_input[_pos])) {
        while (_pos < _input.length && _isDigit(_input[_pos])) {
          _pos++;
        }
      } else {
        // 指数部分没有数字，回退到指数符号前
        _pos = expStart;
      }
    }

    final str = _input.substring(start, _pos);
    return str.contains('.') ? double.parse(str) : int.parse(str);
  }

  bool _parseBoolean() {
    if (_input.startsWith('true', _pos)) {
      _pos += 4;
      return true;
    }
    if (_input.startsWith('false', _pos)) {
      _pos += 5;
      return false;
    }
    // 不是标准 boolean，作为无引号字符串处理
    // 例如: truthy, fallback, undefined 等
    return _parseUnquotedString() == 'true';
  }

  dynamic _parseNull() {
    if (_input.startsWith('null', _pos)) {
      _pos += 4;
      return null;
    }
    // 可能是无引号字符串
    return _parseUnquotedString();
  }

  bool _isDigit(String ch) => ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57;

  bool _isAlphaNumeric(String ch) {
    final code = ch.codeUnitAt(0);
    return (code >= 48 && code <= 57) || // 0-9
        (code >= 65 && code <= 90) || // A-Z
        (code >= 97 && code <= 122) || // a-z
        code > 127; // 中文等 Unicode 字符
  }
}
