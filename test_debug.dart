import 'lib/analyzer/analyze_by_jsonpath.dart';
import 'lib/analyzer/analyze_by_jsoup.dart';
import 'lib/analyzer/js_object_parser.dart';

void main() {
  print('=== 测试 JSONPath 解析 ===\n');

  // 测试1: 标准JSON
  print('测试1: 标准JSON');
  final json1 = '{"code": 0, "data": {"books": [{"name": "测试书名"}]}}';
  final analyzer1 = AnalyzeByJSonPath(json1);
  final result1 = analyzer1.getStringList(r'$.data.books[*].name');
  print('结果: $result1\n');

  // 测试2: 非标准boolean
  print('测试2: 非标准boolean');
  final json2 = '{"code": 0, "success": truthy, "data": {"books": []}}';
  try {
    final analyzer2 = AnalyzeByJSonPath(json2);
    print('解析成功, keys: ${analyzer2._data.keys.toList()}\n');
  } catch (e) {
    print('解析失败: $e\n');
  }

  // 测试3: QQ浏览器格式的JSON
  print('测试3: QQ浏览器格式的JSON');
  final json3 = '''{
    "code": 0,
    "msg": "",
    "data": {
      "state": [
        {
          "id": 0,
          "groupID": "novel_search_guide",
          "moduleName": "NotSupport",
          "items": []
        },
        {
          "id": 5230,
          "groupID": "90000001_1125470312",
          "moduleName": "NovelAggregation",
          "dataName": "novel_search_list",
          "items": [
            {"name": "测试书名", "author": "测试作者"}
          ]
        }
      ]
    }
  }''';
  final analyzer3 = AnalyzeByJSonPath(json3);
  print('顶层keys: ${analyzer3._data.keys.toList()}');
  final result3 = analyzer3.getStringList(r'$.data.state[1].items[*].name');
  print('state[1].items[*].name 结果: $result3');

  // 测试自动检测路径
  final result3b = analyzer3.getStringList(r'$.books[*]');
  print('$.books[*] 结果: $result3b\n');

  // 测试4: HTML解析
  print('=== 测试 HTML 解析 ===\n');
  final html = '''
  <html>
  <head><title>测试页面</title></head>
  <body>
    <div class="bookbox">
      <div class="bookinfo">
        <a href="/book/1">书名1</a>
        <span class="author">作者1</span>
      </div>
    </div>
    <div class="bookbox">
      <div class="bookinfo">
        <a href="/book/2">书名2</a>
        <span class="author">作者2</span>
      </div>
    </div>
  </body>
  </html>
  ''';
  final htmlAnalyzer = AnalyzeByJSoup(html);
  final bookboxList = htmlAnalyzer.getStringList('.bookbox');
  print('bookbox 匹配数量: ${bookboxList.length}');
  if (bookboxList.isNotEmpty) {
    print('第一个bookbox: ${bookboxList.first.substring(0, 100)}...');
  }

  print('\n=== 测试完成 ===');
}
