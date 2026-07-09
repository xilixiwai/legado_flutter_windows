import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/replace_rule.dart';
import 'package:legado_windows/model/content_processor.dart';

void main() {
  group('ContentProcessor replace rule filtering', () {
    ReplaceRule rule({
      String name = 'rule',
      String pattern = 'old',
      String replacement = 'new',
      bool isEnabled = true,
      bool isRegex = false,
      bool ignoreCase = true,
      String bookSourceUrl = '',
      String? scope,
      bool scopeTitle = false,
      bool scopeContent = true,
      String? excludeScope,
      int? scopeType,
    }) {
      return ReplaceRule(
        name: name,
        pattern: pattern,
        replacement: replacement,
        isEnabled: isEnabled,
        isRegex: isRegex,
        ignoreCase: ignoreCase,
        bookSourceUrl: bookSourceUrl,
        scope: scope,
        scopeTitle: scopeTitle,
        scopeContent: scopeContent,
        excludeScope: excludeScope,
        scopeType: scopeType,
      );
    }

    test('applies content rules only to content scope', () {
      final rules = [
        rule(name: 'content', scopeContent: true, scopeTitle: false),
        rule(name: 'title', scopeContent: false, scopeTitle: true),
      ];

      final contentRules = ContentProcessor.filterReplaceRules(
        rules: rules,
        targetScopeType: ContentProcessor.scopeContent,
        bookName: '大奉打更人',
        bookOrigin: 'http://wap.ujxsw.org/',
      );

      expect(contentRules.map((rule) => rule.name), ['content']);
    });

    test('applies title rules only to title scope', () {
      final rules = [
        rule(name: 'content', scopeContent: true, scopeTitle: false),
        rule(name: 'title', scopeContent: false, scopeTitle: true),
      ];

      final titleRules = ContentProcessor.filterReplaceRules(
        rules: rules,
        targetScopeType: ContentProcessor.scopeTitle,
        bookName: '大奉打更人',
        bookOrigin: 'http://wap.ujxsw.org/',
      );

      expect(titleRules.map((rule) => rule.name), ['title']);
    });

    test('uses legacy scopeType when imported rule provides it', () {
      final rules = [
        rule(
          name: 'toc',
          scopeContent: false,
          scopeType: ContentProcessor.scopeToc,
        ),
        rule(name: 'content', scopeContent: true),
      ];

      final tocRules = ContentProcessor.filterReplaceRules(
        rules: rules,
        targetScopeType: ContentProcessor.scopeToc,
        bookName: '大奉打更人',
        bookOrigin: 'http://wap.ujxsw.org/',
      );

      expect(tocRules.map((rule) => rule.name), ['toc']);
    });

    test('matches scope by book name and book origin', () {
      final rules = [
        rule(name: 'book', scope: '大奉打更人'),
        rule(name: 'origin', scope: 'wap.ujxsw.org'),
        rule(name: 'other', scope: '其他书籍'),
      ];

      final matched = ContentProcessor.filterReplaceRules(
        rules: rules,
        bookName: '大奉打更人',
        bookOrigin: 'http://wap.ujxsw.org/##@鱼',
      );

      expect(matched.map((rule) => rule.name), ['book', 'origin']);
    });

    test('matches multiple scope entries separated by common delimiters', () {
      final rules = [rule(name: 'multi', scope: '其他书， 大奉打更人; another')];

      final matched = ContentProcessor.filterReplaceRules(
        rules: rules,
        bookName: '大奉打更人',
        bookOrigin: 'http://wap.ujxsw.org/',
      );

      expect(matched.map((rule) => rule.name), ['multi']);
    });

    test('excludeScope blocks matching book or origin', () {
      final rules = [
        rule(name: 'blocked-book', excludeScope: '大奉打更人'),
        rule(name: 'blocked-origin', excludeScope: 'wap.ujxsw.org'),
        rule(name: 'allowed', excludeScope: '其他书籍'),
      ];

      final matched = ContentProcessor.filterReplaceRules(
        rules: rules,
        bookName: '大奉打更人',
        bookOrigin: 'http://wap.ujxsw.org/',
      );

      expect(matched.map((rule) => rule.name), ['allowed']);
    });

    test('trims bookSourceUrl before exact source filtering', () {
      final rules = [
        rule(name: 'source', bookSourceUrl: ' http://wap.ujxsw.org/##@鱼 '),
        rule(name: 'other-source', bookSourceUrl: 'http://example.com'),
      ];

      final matched = ContentProcessor.filterReplaceRules(
        rules: rules,
        bookName: '大奉打更人',
        bookOrigin: 'http://wap.ujxsw.org/##@鱼',
        bookSourceUrl: 'http://wap.ujxsw.org/##@鱼',
      );

      expect(matched.map((rule) => rule.name), ['source']);
    });

    test('supports match-all scope aliases', () {
      final rules = [
        rule(name: 'star', scope: '*'),
        rule(name: 'all', scope: 'ALL'),
        rule(name: 'cn', scope: '全部'),
      ];

      final matched = ContentProcessor.filterReplaceRules(
        rules: rules,
        bookName: '大奉打更人',
        bookOrigin: 'http://wap.ujxsw.org/',
      );

      expect(matched.map((rule) => rule.name), ['star', 'all', 'cn']);
    });
  });

  group('ContentProcessor replace rule application', () {
    test('plain text replacement honors ignoreCase', () {
      final result = ContentProcessor.applyReplaceRules(
        content: '正文广告【www.aiyoushen.com】结尾',
        rules: const [
          ReplaceRule(
            name: '广告域名',
            pattern: '【wwW.aiyouShen.cOm】',
            replacement: '',
            isRegex: false,
            ignoreCase: true,
          ),
        ],
      );

      expect(result, '正文广告结尾');
    });
  });
}
