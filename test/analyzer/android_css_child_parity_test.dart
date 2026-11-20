import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_by_jsoup.dart';

void main() {
  // Jsoup child positions are one-based element indexes, excluding text nodes.
  const html =
      '<div>text<h2 id="h">head</h2>\n'
      '<p id="a">A</p><p id="b">B</p><i id="i">I</i>'
      '<p id="c">C</p></div><section><p id="only">one</p></section>';

  test('nth-child counts elements, not whitespace or same-type siblings', () {
    final rule = AnalyzeByJSoup(html);
    expect(rule.getStringList('div > p:nth-child(2)@id'), ['a']);
    expect(rule.getStringList('div > :nth-child(1)@id'), ['h']);
    expect(rule.getStringList('div > :nth-child(0)@id'), isEmpty);
  });

  test('nth-child supports An+B, negative steps, odd and even', () {
    final rule = AnalyzeByJSoup(html);
    expect(rule.getStringList('div > :nth-child(2n+1)@id'), ['h', 'b', 'c']);
    expect(rule.getStringList('div > :nth-child(-n+2)@id'), ['h', 'a']);
    expect(rule.getStringList('div > :nth-child(even)@id'), ['a', 'i']);
  });

  test('nth-last-child and first/last/only-child retain element positions', () {
    final rule = AnalyzeByJSoup(html);
    expect(rule.getStringList('div > p:nth-last-child(3)@id'), ['b']);
    expect(rule.getStringList('div > :first-child@id'), ['h']);
    expect(rule.getStringList('div > :last-child@id'), ['c']);
    expect(rule.getStringList('p:only-child@id'), ['only']);
  });

  test('child and type positions can be combined and negated', () {
    final rule = AnalyzeByJSoup(html);
    expect(rule.getStringList('div > p:nth-child(3):nth-of-type(2)@id'), ['b']);
    expect(rule.getStringList('div > p:not(:nth-child(2))@id'), ['b', 'c']);
    expect(rule.getStringList('div > p:not(:nth-child(bad))@id'), isEmpty);
  });
}
