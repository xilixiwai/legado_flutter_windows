import 'dart:convert';

import '../data/dao/cache_dao.dart';
import '../data/entities/book_source.dart';
import '../utils/source_login_info_store.dart';
import '../utils/source_login_script_runner.dart';
import 'source_login_ui.dart';

class SourceLoginForm {
  final List<SourceLoginUiItem> items;
  final Map<String, String> values;

  const SourceLoginForm({required this.items, required this.values});
}

/// Prepares the first form only. Live reUiView/upUiData callbacks and automatic
/// initialization of every source.getLoginInfoMap consumer are separate work.
abstract final class SourceLoginFormLoader {
  static Future<SourceLoginForm> load({
    required BookSource source,
    required CacheDao cacheDao,
  }) async {
    var saved = await SourceLoginInfoStore.load(cacheDao, source.bookSourceUrl);
    var ui = source.loginUi;
    final script = SourceLoginUiItem.unwrapScript(ui);
    if (script != null) {
      final loginJs = SourceLoginUiItem.unwrapScript(source.loginUrl) ?? '';
      final result = await SourceLoginScriptRunner.run(
        source: source,
        cacheDao: cacheDao,
        loginInfo: saved,
        script:
            '''$loginJs
          ;
          (function() {
            var value;
            try { value = eval(${jsonEncode(script)}); }
            catch (error) {
              if (error instanceof SyntaxError &&
                  /return not in a function|Illegal return statement|return.*outside.*function/i.test(error.message)) {
                // Direct eval keeps loginUrl helpers and the source bridge in
                // scope, including UI scripts that use a top-level return.
                value = eval(${jsonEncode('(function() {\n$script\n})()')});
              } else { throw error; }
            }
            return typeof value === 'string' ? value : JSON.stringify(value);
          })();
        ''',
      );
      ui = result.value;
      try {
        if (ui == null || jsonDecode(ui) is! List) {
          throw const FormatException();
        }
      } catch (_) {
        throw const FormatException('动态登录表单生成失败：脚本须返回 JSON 数组');
      }
      // Explicit put/remove calls made during generation own the latest state.
      saved = await SourceLoginInfoStore.load(cacheDao, source.bookSourceUrl);
    }
    final items = SourceLoginUiItem.parseList(ui);
    final values = <String, String>{...saved};
    for (final item in items.where((item) => item.isInput || item.isChoice)) {
      values[item.name] = item.initialValue(saved);
    }
    // Persist defaults before actions, retaining explicit empty text and keys
    // not represented by visible controls. No write for an unchanged form.
    if (values.length != saved.length ||
        values.entries.any((entry) => saved[entry.key] != entry.value)) {
      await SourceLoginInfoStore.save(cacheDao, source.bookSourceUrl, values);
    }
    return SourceLoginForm(items: items, values: values);
  }
}
