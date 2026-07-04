/// 测试HTML解析逻辑
/// 模拟悠久小说的搜索结果页面

import 'lib/analyzer/analyze_by_jsoup.dart';

void main() {
  print('=== 测试HTML解析 ===\n');

  // 模拟1: 正常的搜索结果页面（包含.bookbox）
  print('测试1: 正常页面（包含.bookbox）');
  final html1 = '''
  <!DOCTYPE html>
  <html>
  <head>
    <meta charset="utf-8">
    <title>小说搜索结果 - 悠久小说网</title>
  </head>
  <body>
    <div class="result-list">
      <div class="bookbox">
        <div class="bookimg">
          <img src="/cover/1.jpg">
        </div>
        <div class="bookinfo">
          <a href="/book/1" class="bookname">测试书名1</a>
          <div class="author">作者1</div>
          <div class="intro">简介1</div>
        </div>
      </div>
      <div class="bookbox">
        <div class="bookimg">
          <img src="/cover/2.jpg">
        </div>
        <div class="bookinfo">
          <a href="/book/2" class="bookname">测试书名2</a>
          <div class="author">作者2</div>
          <div class="intro">简介2</div>
        </div>
      </div>
    </div>
  </body>
  </html>
  ''';

  final analyzer1 = AnalyzeByJSoup(html1);
  final bookboxList1 = analyzer1.getStringList('.bookbox');
  print('bookbox 匹配数量: ${bookboxList1.length}');
  if (bookboxList1.isNotEmpty) {
    print('第一个bookbox长度: ${bookboxList1.first.length} 字符');
  }
  print('');

  // 模拟2: 搜索结果为空的页面
  print('测试2: 搜索结果为空');
  final html2 = '''
  <!DOCTYPE html>
  <html>
  <head>
    <meta charset="utf-8">
    <title>小说搜索结果 - 悠久小说网</title>
  </head>
  <body>
    <div class="result-list">
      <div class="empty-result">
        <p>没有找到相关小说</p>
      </div>
    </div>
  </body>
  </html>
  ''';

  final analyzer2 = AnalyzeByJSoup(html2);
  final bookboxList2 = analyzer2.getStringList('.bookbox');
  print('bookbox 匹配数量: ${bookboxList2.length}');
  print('');

  // 模拟3: 移动版页面（结构不同）
  print('测试3: 移动版页面（结构不同）');
  final html3 = '''
  <!DOCTYPE html>
  <html>
  <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>搜索结果 - 悠久小说网</title>
  </head>
  <body>
    <div class="search-result">
      <div class="book-item">
        <a href="/book/1">
          <h3>测试书名1</h3>
          <p>作者1</p>
        </a>
      </div>
    </div>
  </body>
  </html>
  ''';

  final analyzer3 = AnalyzeByJSoup(html3);
  final bookboxList3 = analyzer3.getStringList('.bookbox');
  print('bookbox 匹配数量: ${bookboxList3.length}');

  // 检查页面中的class
  final classRegex = RegExp(r'class="([^"]*)"');
  final allClasses = classRegex.allMatches(html3)
      .map((m) => m.group(1))
      .where((c) => c != null && c.isNotEmpty)
      .toSet()
      .toList();
  print('页面中的class: $allClasses');
  print('');

  // 模拟4: 反爬页面
  print('测试4: 反爬页面');
  final html4 = '''
  <!DOCTYPE html>
  <html>
  <head>
    <meta charset="utf-8">
    <title>访问验证</title>
  </head>
  <body>
    <div class="verify-box">
      <h1>请完成验证</h1>
      <p>检测到异常访问，请完成验证后继续</p>
    </div>
  </body>
  </html>
  ''';

  final analyzer4 = AnalyzeByJSoup(html4);
  final bookboxList4 = analyzer4.getStringList('.bookbox');
  print('bookbox 匹配数量: ${bookboxList4.length}');
  print('');

  print('=== 测试完成 ===');
}
