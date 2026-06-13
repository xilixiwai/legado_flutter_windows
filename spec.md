# Legado-Windows 移植方案规格文档

## 1. 项目概述

将 Legado 阅读 3.0 (Android/Kotlin) 移植到 Windows 桌面版 (Flutter/Dart)。源码位于 `D:\BigModel\legado-beta`，目标项目位于 `D:\BigModel\legado-windows`。

---

## 2. Flutter 项目脚手架结构

```
legado-windows/
├── lib/
│   ├── main.dart                          # 应用入口
│   ├── app.dart                           # MaterialApp 配置、路由、主题
│   │
│   ├── core/                              # 核心基础设施
│   │   ├── constants/                     # 常量定义
│   │   │   ├── app_constants.dart
│   │   │   ├── book_type.dart             # BookType 枚举 (0=文本,1=音频,2=图片,3=文件)
│   │   │   ├── prefer_keys.dart           # 偏好设置键
│   │   │   └── app_patterns.dart          # 正则模式常量
│   │   ├── di/                            # 依赖注入
│   │   │   └── injection.dart
│   │   ├── exceptions/                    # 自定义异常
│   │   ├── extensions/                    # Dart 扩展函数
│   │   └── utils/                         # 通用工具
│   │       ├── md5_utils.dart
│   │       ├── url_util.dart
│   │       ├── time_utils.dart
│   │       ├── file_utils.dart
│   │       ├── debounce.dart
│   │       └── logger.dart                  # 日志工具类
│   │
│   ├── data/                              # 数据层 (drift ORM)
│   │   ├── database/
│   │   │   ├── app_database.dart          # drift @DriftDatabase 主类
│   │   │   ├── app_database.g.dart        # 生成代码
│   │   │   ├── tables/
│   │   │   │   ├── books_table.dart       # books 表定义
│   │   │   │   ├── book_groups_table.dart # book_groups 表
│   │   │   │   ├── book_sources_table.dart# book_sources 表
│   │   │   │   ├── chapters_table.dart    # chapters 表
│   │   │   │   ├── search_books_table.dart# searchBooks 表
│   │   │   │   ├── search_keywords_table.dart
│   │   │   │   ├── replace_rules_table.dart
│   │   │   │   ├── bookmarks_table.dart
│   │   │   │   ├── cookies_table.dart
│   │   │   │   ├── rss_sources_table.dart
│   │   │   │   ├── rss_articles_table.dart
│   │   │   │   ├── rss_stars_table.dart
│   │   │   │   ├── rss_read_records_table.dart
│   │   │   │   ├── txt_toc_rules_table.dart
│   │   │   │   ├── read_records_table.dart
│   │   │   │   ├── http_tts_table.dart
│   │   │   │   ├── caches_table.dart
│   │   │   │   ├── rule_subs_table.dart
│   │   │   │   ├── dict_rules_table.dart
│   │   │   │   ├── keyboard_assists_table.dart
│   │   │   │   └── servers_table.dart
│   │   │   └── views/
│   │   │       └── book_source_part.dart  # book_sources_part 视图
│   │   ├── dao/                           # drift DAO (对应原版21个DAO)
│   │   │   ├── book_dao.dart
│   │   │   ├── book_group_dao.dart
│   │   │   ├── book_source_dao.dart
│   │   │   ├── book_chapter_dao.dart
│   │   │   ├── search_book_dao.dart
│   │   │   ├── search_keyword_dao.dart
│   │   │   ├── replace_rule_dao.dart
│   │   │   ├── bookmark_dao.dart
│   │   │   ├── cookie_dao.dart
│   │   │   ├── rss_source_dao.dart
│   │   │   ├── rss_article_dao.dart
│   │   │   ├── rss_star_dao.dart
│   │   │   ├── rss_read_record_dao.dart
│   │   │   ├── txt_toc_rule_dao.dart
│   │   │   ├── read_record_dao.dart
│   │   │   ├── http_tts_dao.dart
│   │   │   ├── cache_dao.dart
│   │   │   ├── rule_sub_dao.dart
│   │   │   ├── dict_rule_dao.dart
│   │   │   ├── keyboard_assists_dao.dart
│   │   │   └── server_dao.dart
│   │   └── entities/                      # 数据实体 (Dart data class)
│   │       ├── book.dart
│   │       ├── book_chapter.dart
│   │       ├── book_group.dart
│   │       ├── book_source.dart
│   │       ├── book_source_part.dart
│   │       ├── search_book.dart
│   │       ├── search_keyword.dart
│   │       ├── replace_rule.dart
│   │       ├── bookmark.dart
│   │       ├── cookie.dart
│   │       ├── rss_source.dart
│   │       ├── rss_article.dart
│   │       ├── rss_star.dart
│   │       ├── rss_read_record.dart
│   │       ├── txt_toc_rule.dart
│   │       ├── read_record.dart
│   │       ├── http_tts.dart
│   │       ├── cache.dart
│   │       ├── rule_sub.dart
│   │       ├── dict_rule.dart
│   │       ├── keyboard_assist.dart
│   │       ├── server.dart
│   │       └── rule/                      # 书源子规则模型
│   │           ├── search_rule.dart
│   │           ├── explore_rule.dart
│   │           ├── book_info_rule.dart
│   │           ├── book_list_rule.dart
│   │           ├── toc_rule.dart
│   │           ├── content_rule.dart
│   │           └── review_rule.dart
│   │
│   ├── network/                           # 网络层 (dio)
│   │   ├── dio_client.dart                # Dio 单例 + 拦截器配置
│   │   ├── cookie_manager.dart            # Cookie 管理
│   │   ├── api_exception.dart             # 异常封装
│   │   └── str_response.dart              # 响应封装
│   │
│   ├── analyzer/                          # 解析引擎 (核心! 完全重写)
│   │   ├── analyze_rule.dart              # 规则解析总入口 (对应 AnalyzeRule.kt)
│   │   ├── analyze_url.dart               # URL 规则解析 (对应 AnalyzeUrl.kt)
│   │   ├── rule_analyzer.dart             # 通用规则切分器 (对应 RuleAnalyzer.kt)
│   │   ├── analyze_by_jsoup.dart          # CSS/HTML 选择器 (对应 AnalyzeByJSoup.kt)
│   │   ├── analyze_by_xpath.dart          # XPath 解析 (对应 AnalyzeByXPath.kt)
│   │   ├── analyze_by_jsonpath.dart       # JSONPath 解析 (对应 AnalyzeByJSonPath.kt)
│   │   ├── analyze_by_regex.dart          # 正则解析 (对应 AnalyzeByRegex.kt)
│   │   ├── rule_data.dart                 # 规则变量存储
│   │   ├── js_runtime.dart               # JS 运行时封装 (替代 Rhino)
│   │   └── js_extensions.dart             # JS 扩展方法集 (对应 JsExtensions.kt)
│   │
│   ├── model/                             # 业务模型层
│   │   ├── web_book.dart                  # 网络书籍操作 (搜索/详情/目录/正文)
│   │   ├── book_list.dart                 # 搜索/发现列表解析
│   │   ├── book_info.dart                 # 书籍详情页解析
│   │   ├── book_chapter_list.dart         # 目录列表解析
│   │   ├── book_content.dart              # 正文内容解析
│   │   ├── read_book.dart                 # 阅读状态管理
│   │   ├── cache_book.dart                # 书籍缓存管理
│   │   ├── content_processor.dart         # 内容处理器 (替换规则)
│   │   └── search_model.dart              # 搜索模型
│   │
│   ├── config/                            # 配置管理
│   │   ├── app_config.dart                # 应用全局配置
│   │   ├── read_book_config.dart          # 阅读器配置 (字体/背景/翻页)
│   │   └── theme_config.dart              # 主题配置
│   │
│   ├── providers/                         # 状态管理 (Riverpod)
│   │   ├── database_provider.dart         # 数据库实例 Provider
│   │   ├── book_provider.dart             # 书架状态
│   │   ├── book_source_provider.dart      # 书源管理状态
│   │   ├── search_provider.dart           # 搜索状态
│   │   ├── read_provider.dart             # 阅读状态
│   │   └── theme_provider.dart            # 主题状态
│   │
│   ├── ui/                                # UI 层
│   │   ├── home/                          # 主界面 (书架)
│   │   │   ├── home_page.dart
│   │   │   ├── bookshelf_page.dart        # 书架页
│   │   │   ├── bookshelf_grid.dart        # 网格布局
│   │   │   └── bookshelf_list.dart        # 列表布局
│   │   ├── search/                        # 搜索
│   │   │   ├── search_page.dart
│   │   │   └── search_result_page.dart
│   │   ├── book_info/                     # 书籍详情
│   │   │   └── book_info_page.dart
│   │   ├── source/                        # 书源管理
│   │   │   ├── book_source_page.dart
│   │   │   └── book_source_edit_page.dart
│   │   ├── reader/                        # 阅读器 (最复杂的UI)
│   │   │   ├── read_page.dart             # 阅读主页面
│   │   │   ├── read_view.dart             # 核心阅读 Widget
│   │   │   ├── page_view/                 # 翻页组件
│   │   │   │   ├── page_delegate.dart     # 翻页委托基类
│   │   │   │   ├── simulation_delegate.dart # 仿真翻页
│   │   │   │   ├── slide_delegate.dart    # 平移翻页
│   │   │   │   ├── scroll_delegate.dart   # 滚动翻页
│   │   │   │   └── cover_delegate.dart    # 覆盖翻页
│   │   │   ├── page_entities/             # 页面数据模型
│   │   │   │   ├── text_page.dart
│   │   │   │   ├── text_chapter.dart
│   │   │   │   ├── text_line.dart
│   │   │   │   └── text_paragraph.dart
│   │   │   ├── provider/                  # 排版引擎
│   │   │   │   ├── chapter_provider.dart  # 章节排版 (分页算法)
│   │   │   │   └── text_page_factory.dart # 页面工厂
│   │   │   └── read_menu.dart             # 阅读菜单 (设置/目录/进度)
│   │   ├── explore/                       # 发现页
│   │   │   └── explore_page.dart
│   │   ├── settings/                      # 设置页
│   │   │   └── settings_page.dart
│   │   └── widgets/                       # 通用组件
│   │       ├── book_cover.dart
│   │       ├── loading_widget.dart
│   │       ├── error_widget.dart
│   │       └── custom_app_bar.dart
│   │
│   └── help/                              # 辅助工具层
│       ├── book/
│       │   ├── book_help.dart             # 书籍帮助类
│       │   └── content_processor.dart     # 内容处理器
│       ├── storage/
│       │   └── backup_restore.dart        # 备份恢复
│       └── http/
│           └── backstage_webview.dart     # 需要JS渲染的页面处理
│
├── assets/                                # 静态资源
│   ├── bg/                                # 阅读背景图片
│   ├── default_data/
│   │   ├── book_sources.json
│   │   └── read_config.json
│   └── font/
│       └── number.ttf
│
├── test/                                  # 测试
│   ├── analyzer/                          # 解析引擎测试
│   │   ├── analyze_rule_test.dart
│   │   ├── analyze_by_jsoup_test.dart
│   │   └── analyze_by_jsonpath_test.dart
│   ├── dao/                               # DAO 测试
│   └── model/                             # 模型测试
│
├── pubspec.yaml
└── analysis_options.yaml
```

---

## 3. 关键依赖选择

```yaml
dependencies:
  flutter:
    sdk: flutter

  # === 数据库 ===
  drift: ^2.22.0                    # SQLite ORM (替代 Room)
  sqlite3_flutter_libs: ^0.5.0      # SQLite 原生库
  path_provider: ^2.1.0             # 应用目录
  path: ^1.9.0

  # === 网络 ===
  dio: ^5.7.0                       # HTTP 客户端 (替代 OkHttp)
  cookie_jar: ^4.0.0                # Cookie 管理
  dio_cookie_manager: ^3.1.0        # Dio Cookie 拦截器

  # === 解析引擎 ===
  html: ^0.15.4                     # HTML 解析 (替代 Jsoup, Dart 原生)
  html_unescape: ^2.0.0             # HTML 实体解码
  xpath_selector: ^3.0.1            # XPath 解析
  json_path: ^2.0.0                 # JSONPath 解析 (替代 jayway)
  petitparser: ^6.0.0               # 解析器组合子 (用于自定义规则切分)

  # === JS 引擎 ===
  flutter_js: ^0.8.0                # JavaScript 运行时 (替代 Rhino)
  # 或者使用:
  # flutter_quickjs: ^0.1.0         # QuickJS 绑定 (更轻量)

  # === 状态管理 ===
  flutter_riverpod: ^2.6.0          # 状态管理 (替代 ViewModel)
  riverpod_annotation: ^2.3.0

  # === UI ===
  google_fonts: ^6.2.0              # 自定义字体
  cached_network_image: ^3.4.0      # 网络图片缓存
  flutter_svg: ^2.0.0               # SVG 支持
  shimmer: ^3.0.0                   # 加载闪烁效果
  animated_text_kit: ^4.2.0         # 文字动画

  # === 工具 ===
  json_annotation: ^4.9.0           # JSON 序列化
  freezed_annotation: ^2.4.0        # 不可变数据类
  collection: ^1.19.0               # 集合工具
  intl: ^0.19.0                     # 国际化
  shared_preferences: ^2.3.0        # 轻量偏好存储
  file_picker: ^8.1.0               # 文件选择
  share_plus: ^10.0.0               # 分享
  url_launcher: ^6.3.0              # URL 启动
  uuid: ^4.5.0                      # UUID 生成

dev_dependencies:
  flutter_test:
    sdk: flutter
  drift_dev: ^2.22.0                # drift 代码生成
  build_runner: ^2.4.0              # 代码生成运行器
  json_serializable: ^6.8.0         # JSON 序列化生成
  freezed: ^2.5.0                   # 不可变数据类生成
  riverpod_generator: ^2.4.0        # Riverpod 代码生成
  flutter_lints: ^5.0.0
```

### 依赖选择说明

| 原项目 (Kotlin) | Flutter 替代 | 说明 |
|---|---|---|
| Room | drift | 最成熟的 Flutter SQLite ORM，支持类型安全查询、Migration、代码生成 |
| OkHttp + Cronet | dio | Flutter 社区标准 HTTP 客户端，支持拦截器、CookieJar、Multipart |
| Jsoup | html (package:html) | Dart 原生 HTML 解析，提供 DOM API，但不如 Jsoup 强大，需补充自定义 CSS 选择器 |
| Rhino (JS引擎) | flutter_js 或 QuickJS | flutter_js 基于系统 JS 引擎；QuickJS 更轻量，解释执行，无 JIT |
| jayway JsonPath | json_path | Dart 原生 JSONPath 实现 |
| seimicrawler XPath | xpath_selector | Dart XPath 解析器 |
| Kotlin Coroutines | Dart async/await + Isolate | Dart 原生异步，CPU 密集任务用 Isolate |
| Glide | cached_network_image | Flutter 标准网络图片方案 |
| RecyclerView + 自定义View | CustomPainter + PageView | 阅读器用 CustomPainter 绘制文字，PageView 管理翻页 |
| ExoPlayer | flutter_tts + HTTP TTS | 本地 TTS (flutter_tts/SAPI) + 在线 TTS 双模式，整体完成后添加 |
| EventBus | Riverpod + Stream | 使用响应式状态管理替代事件总线 |

---

## 4. drift 数据库迁移方案

### 4.1 策略：直接定义最终 Schema，不做版本迁移

由于 Windows 端是全新项目，不需要经历原版的 75 个版本迁移。直接定义版本 75 的最终 Schema 即可。

**好处**：
- 无需编写任何迁移代码
- 数据库结构干净，无历史包袱
- 与原版 schema 100% 兼容

**导入原版数据**：如果用户需要从 Android 端导入 `legado.db`，可以：
1. 将原版 SQLite 文件拷贝到 Windows 端
2. drift 支持直接打开已有的 SQLite 文件
3. 只要表结构匹配，即可无缝读取

### 4.2 drift Table 定义示例

**books 表** (`tables/books_table.dart`):

```dart
import 'package:drift/drift.dart';

class Books extends Table {
  TextColumn get bookUrl => text().withDefault(const Constant(''))();
  TextColumn get tocUrl => text().withDefault(const Constant(''))();
  TextColumn get origin => text().withDefault(const Constant('loc_book'))();
  TextColumn get originName => text().withDefault(const Constant(''))();
  TextColumn get name => text().withDefault(const Constant(''))();
  TextColumn get author => text().withDefault(const Constant(''))();
  TextColumn get kind => text().nullable()();
  TextColumn get customTag => text().nullable()();
  TextColumn get coverUrl => text().nullable()();
  TextColumn get customCoverUrl => text().nullable()();
  TextColumn get intro => text().nullable()();
  TextColumn get customIntro => text().nullable()();
  TextColumn get charset => text().nullable()();
  IntColumn get type => integer().withDefault(const Constant(0))();
  IntColumn get group => integer().withDefault(const Constant(0))();
  TextColumn get latestChapterTitle => text().nullable()();
  IntColumn get latestChapterTime => integer().withDefault(const Constant(0))();
  IntColumn get lastCheckTime => integer().withDefault(const Constant(0))();
  IntColumn get lastCheckCount => integer().withDefault(const Constant(0))();
  IntColumn get totalChapterNum => integer().withDefault(const Constant(0))();
  TextColumn get durChapterTitle => text().nullable()();
  IntColumn get durChapterIndex => integer().withDefault(const Constant(0))();
  IntColumn get durChapterPos => integer().withDefault(const Constant(0))();
  IntColumn get durChapterTime => integer().withDefault(const Constant(0))();
  TextColumn get wordCount => text().nullable()();
  BoolColumn get canUpdate => boolean().withDefault(const Constant(true))();
  IntColumn get order => integer().withDefault(const Constant(0))();
  IntColumn get originOrder => integer().withDefault(const Constant(0))();
  TextColumn get variable => text().nullable()();
  TextColumn get readConfig => text().nullable()();
  IntColumn get syncTime => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {bookUrl};

  @override
  List<Set<Column>> get uniqueKeys => [
    {name, author},
  ];
}
```

**book_sources 表** (`tables/book_sources_table.dart`):

```dart
class BookSources extends Table {
  TextColumn get bookSourceUrl => text()();
  TextColumn get bookSourceName => text()();
  TextColumn get bookSourceGroup => text().nullable()();
  IntColumn get bookSourceType => integer().withDefault(const Constant(0))();
  TextColumn get bookUrlPattern => text().nullable()();
  IntColumn get customOrder => integer().withDefault(const Constant(0))();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  BoolColumn get enabledExplore => boolean().withDefault(const Constant(true))();
  TextColumn get jsLib => text().nullable()();
  BoolColumn get enabledCookieJar => boolean().nullable()();
  TextColumn get concurrentRate => text().nullable()();
  TextColumn get header => text().nullable()();
  TextColumn get loginUrl => text().nullable()();
  TextColumn get loginUi => text().nullable()();
  TextColumn get loginCheckJs => text().nullable()();
  TextColumn get coverDecodeJs => text().nullable()();
  TextColumn get bookSourceComment => text().nullable()();
  TextColumn get variableComment => text().nullable()();
  IntColumn get lastUpdateTime => integer().withDefault(const Constant(0))();
  IntColumn get respondTime => integer().withDefault(const Constant(180000))();
  IntColumn get weight => integer().withDefault(const Constant(0))();
  TextColumn get exploreUrl => text().nullable()();
  TextColumn get exploreScreen => text().nullable()();
  TextColumn get searchUrl => text().nullable()();
  TextColumn get ruleExplore => text().nullable()();
  TextColumn get ruleSearch => text().nullable()();
  TextColumn get ruleBookInfo => text().nullable()();
  TextColumn get ruleToc => text().nullable()();
  TextColumn get ruleContent => text().nullable()();
  TextColumn get ruleReview => text().nullable()();

  @override
  Set<Column> get primaryKey => {bookSourceUrl};
}
```

**chapters 表** (`tables/chapters_table.dart`):

```dart
@DataClassName('BookChapterData')
class Chapters extends Table {
  TextColumn get url => text()();
  TextColumn get title => text()();
  BoolColumn get isVolume => boolean().withDefault(const Constant(false))();
  TextColumn get baseUrl => text()();
  TextColumn get bookUrl => text()();
  IntColumn get index => integer()();
  BoolColumn get isVip => boolean().withDefault(const Constant(false))();
  BoolColumn get isPay => boolean().withDefault(const Constant(false))();
  TextColumn get resourceUrl => text().nullable()();
  TextColumn get tag => text().nullable()();
  TextColumn get wordCount => text().nullable()();
  IntColumn get start => integer().nullable()();
  IntColumn get end => integer().nullable()();
  TextColumn get startFragmentId => text().nullable()();
  TextColumn get endFragmentId => text().nullable()();
  TextColumn get variable => text().nullable()();

  @override
  Set<Column> get primaryKey => {url, bookUrl};

  @override
  List<Set<Column>> get uniqueKeys => [
    {bookUrl, index},
  ];
}
```

### 4.3 外键关系

```dart
@DriftDatabase(tables: [
  Books, BookGroups, BookSources, Chapters, ReplaceRules,
  SearchBooks, SearchKeywords, Cookies, RssSources, RssArticles,
  RssReadRecords, RssStars, TxtTocRules, ReadRecords,
  HttpTTS, Caches, RuleSubs, DictRules, KeyboardAssists, Servers,
], views: [
  BookSourcePartView,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase(QueryExecutor e) : super(e);

  @override
  int get schemaVersion => 1;  // 直接版本1，对应原版最终schema

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await _insertDefaultGroups();
    },
    onOpen: (db) async {
      await _insertDefaultGroups();
      await _fixDataIssues();
    },
  );

  Future<void> _insertDefaultGroups() async {
    final defaultGroups = [
      BookGroupCompanion.insert(groupId: -1, groupName: '全部'),
      BookGroupCompanion.insert(groupId: -2, groupName: '本地'),
      BookGroupCompanion.insert(groupId: -3, groupName: '音频'),
      BookGroupCompanion.insert(groupId: -4, groupName: '网络未分组'),
      BookGroupCompanion.insert(groupId: -5, groupName: '本地未分组'),
      BookGroupCompanion.insert(groupId: -11, groupName: '更新失败'),
    ];
    for (final g in defaultGroups) {
      await into(bookGroups).insertOnConflictUpdate(g);
    }
  }
}
```

### 4.4 数据类型映射

| Kotlin (Room) | Dart (drift) | 说明 |
|---|---|---|
| `String` | `TextColumn` (text()) | 字符串 |
| `Int` / `Long` | `IntColumn` (integer()) | 整数，drift 统一用 int |
| `Boolean` | `BoolColumn` (boolean()) | 布尔，drift 映射为 0/1 |
| `String?` | `text().nullable()` | 可空字符串 |
| `@Embedded` | 直接展开为多个列 | drift 不支持嵌入，需手动展开 |
| `@TypeConverter(JSON)` | 在 Dart 中手动 JSON 序列化 | rule 字段存为 JSON 字符串 |

### 4.5 BookSource 规则字段处理

原版 BookSource 的 `ruleSearch`、`ruleBookInfo` 等字段是 Room 的 `@TypeConverter` 将 JSON 对象自动转换为 Kotlin data class。在 drift 中：

1. 数据库中存储为 `text()`（JSON 字符串）
2. 在 Dart 中定义对应的 data class（SearchRule、TocRule 等）
3. 提供 `fromJson` / `toJson` 扩展方法
4. 在 DAO 查询时手动反序列化

---

## 5. 阅读器 Widget 实现思路

### 5.1 核心架构

```
ReadPage (StatefulWidget)
├── ReadView (StatefulWidget) -- 核心阅读视图
│   ├── PageFlipWidget (自定义) -- 翻页容器
│   │   ├── PageDelegate (抽象基类)
│   │   │   ├── SimulationDelegate -- 仿真翻页 (Canvas 绘制)
│   │   │   ├── SlideDelegate -- 水平平移
│   │   │   ├── ScrollDelegate -- 垂直滚动
│   │   │   └── CoverDelegate -- 覆盖翻页
│   │   └── TextPageView (每一页的内容)
│   │       └── CustomPaint -> _PagePainter -- Canvas 绘制文字/图片
│   └── ReadMenu (Overlay) -- 阅读菜单
│       ├── TopBar -- 标题/返回
│       ├── BottomBar -- 进度/设置
│       └── SettingsPanel -- 字体/行距/背景/翻页模式
```

### 5.2 分页算法 (ChapterProvider)

这是阅读器最核心的算法，将一段文本切割为多页。

```dart
class ChapterProvider {
  /// 将章节文本排版为多个 TextPage
  static List<TextPage> paginateChapter({
    required String content,           // 章节文本
    required double pageWidth,         // 页面可用宽度
    required double pageHeight,        // 页面可用高度
    required double fontSize,          // 字号
    required double lineHeight,        // 行高
    required String fontFamily,        // 字体
    required double paragraphSpacing,  // 段间距
    required EdgeInsets padding,       // 页面内边距
  }) {
    // 1. 将内容按段落分割
    // 2. 使用 TextPainter 逐段测量文字
    // 3. 按行高累加，当高度超过 pageHeight 时切分到新页
    // 4. 处理图片（单独占一行或全宽度）
    // 5. 生成 TextPage → TextLine → TextColumn 层级结构
  }
}
```

**关键实现要点**：
- 使用 Flutter 的 `TextPainter` 进行文字测量（对应 Android 的 `Paint.measureText`）
- 中文排版需要处理字符间的断行（不能在标点符号前断行）
- 图片通过 `ImageProvider` 异步加载后测量尺寸
- 分页结果缓存，避免重复计算

### 5.3 翻页动画实现

#### 方案：CustomPainter + AnimationController

**仿真翻页** (最复杂)：
```dart
class SimulationDelegate extends PageDelegate {
  // 核心思路：
  // 1. 计算翻页起始角和目标角
  // 2. 使用贝塞尔曲线计算翻起的页面形状
  // 3. Canvas 绘制三部分：
  //    - 当前页（被翻起的部分 + 未翻起的部分）
  //    - 下一页（露出的部分）
  //    - 阴影层（翻起部分的背面阴影）
  // 4. 手势驱动 AnimationController
  
  @override
  void drawPage(Canvas canvas, Size size) {
    // 计算翻页角点
    final pointA = _calculateA();
    final pointB = _calculateB();
    final pointC = _calculateC();
    // 绘制贝塞尔曲线路径
    final path = _buildBezierPath(pointA, pointB, pointC);
    canvas.clipPath(path);
    // 绘制当前页
    canvas.drawImage(_currentPage, Offset.zero, Paint());
    // 绘制翻转的下一页（带矩阵变换）
    canvas.save();
    canvas.transform(_buildFlipMatrix(pointA, pointC));
    canvas.drawImage(_nextPage, Offset.zero, Paint());
    canvas.restore();
    // 绘制阴影
    _drawShadow(canvas, path);
  }
}
```

**平移翻页**：
```dart
class SlideDelegate extends PageDelegate {
  // 简单的水平位移动画
  // 两页并排，手势拖动偏移，松手后动画到下一页位置
}
```

**滚动翻页**：
```dart
class ScrollDelegate extends PageDelegate {
  // 垂直滚动，类似 ListView
  // 所有 TextPage 按行排列在一个长列表中
}
```

### 5.4 夜间模式

```dart
// 通过 ColorFilter 实现全局反色
ColorFilter invertFilter = ColorFilter.matrix([
  -1, 0, 0, 0, 255,
  0, -1, 0, 0, 255,
  0, 0, -1, 0, 255,
  0, 0, 0, 1, 0,
]);

// 或使用主题切换（推荐）
ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: Colors.black,
  textTheme: TextTheme(bodyMedium: TextStyle(color: Colors.white70)),
)
```

### 5.5 自定义字体/行距

```dart
class ReadBookConfig {
  double fontSize = 20.0;        // 字号 (12-30)
  double lineHeight = 1.5;       // 行距倍数 (1.0-3.0)
  double paragraphSpacing = 1.5; // 段间距倍数
  String fontFamily = 'system';  // 字体
  EdgeInsets padding = EdgeInsets.symmetric(horizontal: 16, vertical: 24);
  PageAnimationType animation = PageAnimationType.slide;
  bool nightMode = false;
}
```

### 5.6 阅读进度记录

```dart
// 每次翻页时记录到数据库
Future<void> saveProgress(Book book, int chapterIndex, int pageIndex) async {
  final updatedBook = book.copyWith(
    durChapterIndex: chapterIndex,
    durChapterPos: pageIndex,
    durChapterTime: DateTime.now().millisecondsSinceEpoch,
  );
  await bookDao.insertBook(updatedBook);  // INSERT OR REPLACE
}
```

---

## 6. 解析引擎重写方案 (最复杂部分)

### 6.1 核心挑战

| 原版实现 | Dart 替代方案 | 难度 |
|---|---|---|
| Jsoup (Java HTML解析) | package:html + 自定义 CSS 选择器 | 中 |
| seimicrawler XPath (JXDocument) | package:xpath_selector | 中 |
| jayway JsonPath | package:json_path | 低 |
| Mozilla Rhino (JS引擎) | flutter_js / QuickJS | 高 |
| RuleAnalyzer (平衡组切分) | 纯 Dart 重写 | 中 |
| AnalyzeRule (规则调度) | 纯 Dart 重写 | 中 |

### 6.2 分阶段实现

**Phase 1 - 基础框架** (先行实现):
1. `RuleAnalyzer` - 规则切分器（纯 Dart，无外部依赖）
2. `AnalyzeByJSonPath` - JSONPath（依赖 json_path 包，最简单）
3. `AnalyzeByRegex` - 正则（Dart 原生 RegExp）

**Phase 2 - HTML 解析**:
4. `AnalyzeByJSoup` - CSS 选择器
   - package:html 提供基础 DOM 解析
   - 需要补充实现 CSS 选择器中的属性提取（`@text`、`@href` 等）
   - 需要实现链式规则（`@` 分隔）和组合规则（`&&`/`||`/`%%`）

**Phase 3 - XPath**:
5. `AnalyzeByXPath`
   - 使用 xpath_selector 包
   - 需要处理 Jsoup Element 到 XPath 节点的转换

**Phase 4 - JS 引擎**:
6. `JsRuntime` + `JsExtensions`
   - 集成 flutter_js 或 QuickJS
   - 实现 `java.ajax()`、`java.base64Decode()` 等所有 JS 扩展方法
   - 实现 jsLib 共享作用域
   - 这是最复杂的部分，因为 JS 中可以调用任意系统功能

**Phase 5 - 总入口**:
7. `AnalyzeRule` - 规则调度中心
8. `AnalyzeUrl` - URL 解析器
9. `WebBook` - 业务编排层

### 6.3 CSS 选择器增强方案

package:html 的 CSS 选择器相对有限，需要补充：
- `@text` / `@ownText` / `@html` 属性提取
- `@tag.xxx` 元素选择
- `@href` 等属性选择
- 索引筛选 `[-1]`、`[0:3]`
- 链式规则 `@` 分隔
- 组合规则 `&&` / `||` / `%%`

这些需要在 `AnalyzeByJSoup` 中自行实现，因为原版 Jsoup 的 CSS 选择器非常强大，Dart 生态中没有完全等价的替代品。

---

## 7. 整体开发工作量评估

### Phase 1: 基础框架 (预计 2-3 周)
- [x] Flutter 项目初始化、目录结构搭建
- [x] drift 数据库定义 (21 个表 + 1 个视图)
- [x] 全部 DAO 接口实现
- [x] 数据实体类 (21 个 Entity + 7 个 Rule 子类)
- [x] 基础网络层 (dio 配置、Cookie 管理)
- [x] Riverpod 状态管理框架搭建
- [x] 基础 UI 框架 (路由、主题、主页骨架)

### Phase 2: 规则解析引擎 (预计 3-4 周) -- **最困难的部分**
- [x] RuleAnalyzer 规则切分器
- [x] AnalyzeByJSonPath (JSONPath)
- [x] AnalyzeByRegex (正则)
- [x] AnalyzeByJSoup (CSS 选择器 + 链式规则 + 组合逻辑)
- [x] AnalyzeByXPath (XPath)
- [x] JsRuntime + JsExtensions (JS 引擎集成)
- [x] AnalyzeRule 规则调度中心
- [x] AnalyzeUrl URL 解析器

### Phase 3: 书源管理 + 搜索 (预计 1-2 周)
- [x] 书源 CRUD 界面
- [x] 书源导入/导出 (JSON 兼容原版格式)
- [x] 书源启用/禁用/排序
- [x] WebBook 搜索流程实现
- [x] 搜索结果列表 UI

### Phase 4: 书籍详情 + 目录 (预计 1-2 周)
- [x] BookInfo 详情页解析
- [x] BookChapterList 目录解析 (含多页分页)
- [x] 详情页 UI (封面、书名、作者、简介、目录)
- [x] 章节目录列表 UI

### Phase 5: 阅读器 (预计 3-4 周) -- **第二困难的部分**
- [x] ChapterProvider 分页排版算法
- [x] TextPage/TextLine 数据模型
- [x] CustomPainter 文字渲染
- [x] 翻页动画 (仿真/平移/滚动/覆盖)
- [x] 阅读菜单 (进度条、设置面板)
- [x] 夜间模式
- [x] 自定义字体/行距/背景
- [x] 阅读进度记录与恢复
- [x] 正文内容获取与缓存

### Phase 6: 书架管理 (预计 1 周)
- [x] 书架网格/列表布局
- [x] 书籍分组管理
- [x] 书籍排序
- [x] 更新检查

### Phase 7: 精细打磨 (预计 2-3 周)
- [x] 替换规则管理
- [x] 书签管理
- [x] 阅读记录
- [x] 搜索关键词历史
- [x] 键盘快捷键
- [x] 窗口大小适配
- [x] 性能优化 (大列表虚拟化、图片缓存)
- [x] 错误处理与边界情况
- [x] 单元测试 (重点：解析引擎)

### 总计预估

| 模块 | 工时 | 复杂度 |
|---|---|---|
| 项目框架 + 数据库 | 2-3 周 | ★★☆ |
| 规则解析引擎 | 3-4 周 | ★★★★★ |
| 书源管理 + 搜索 | 1-2 周 | ★★☆ |
| 书籍详情 + 目录 | 1-2 周 | ★★☆ |
| 阅读器 | 3-4 周 | ★★★★ |
| 书架管理 | 1 周 | ★☆☆ |
| 精细打磨 | 2-3 周 | ★★★ |
| **总计** | **13-19 周** | |

### 关键风险

1. **CSS 选择器兼容性**：Dart 生态的 HTML/CSS 解析远不如 Jsoup 强大，可能需要大量自定义代码
2. **JS 引擎集成**：flutter_js / QuickJS 的性能和兼容性不如 Rhino，复杂的书源 JS 可能无法运行
3. **仿真翻页性能**：Canvas 绘制 + 贝塞尔曲线计算在高 DPI 屏幕上可能有性能问题
4. **WebView 依赖**：部分书源需要 WebView 渲染 JS 后才能获取内容，Flutter 的 Windows WebView 支持有限
5. **字体反爬虫**：QueryTTF 类需要解析 TTF 字体文件，Dart 生态缺乏成熟的 TTF 解析库

---

## 8. 书源 JSON 格式兼容性保证

### 8.1 导入导出格式完全兼容

书源 JSON 格式与原版完全互通，因为：
1. 数据模型字段名、类型完全一致
2. 序列化/反序列化逻辑保持相同
3. 导入时做字段映射，忽略未知字段
4. 导出时输出标准 JSON 格式

### 8.2 导入示例

```dart
Future<void> importBookSources(String jsonStr) async {
  final list = jsonDecode(jsonStr) as List;
  final sources = list.map((e) => BookSource.fromJson(e)).toList();
  await bookSourceDao.importSources(sources);
}
```

---

## 9. 开发顺序建议

```
Step 1: 项目初始化 (flutter create + 目录结构 + pubspec.yaml)
Step 2: drift 数据库 (所有 Table + DAO，写单元测试验证)
Step 3: 网络层 (dio 配置)
Step 4: 规则引擎 - 先做 JSONPath + Regex (最简单，可快速验证)
Step 5: 书源管理页面 (CRUD + 导入导出)
Step 6: 规则引擎 - CSS + XPath (HTML 解析)
Step 7: 搜索功能 (端到端验证规则引擎)
Step 8: 书籍详情 + 目录
Step 9: 阅读器 (先做平移翻页，再加仿真)
Step 10: 书架管理
Step 11: JS 引擎集成 (最复杂，可后置)
Step 12: 精细打磨
```

**核心策略**：先让最简单的书源（不需要 JS 的）跑通全流程，再逐步增加复杂度。

---

## 10. 日志系统

### 10.1 概述

日志系统为应用提供统一的运行诊断能力，覆盖网络请求、规则解析、数据库操作和业务逻辑的关键节点。既服务于开发阶段的调试排错，也为生产环境的崩溃排查提供依据。

### 10.2 核心设计

```
lib/core/utils/
└── logger.dart              # 日志工具类
```

**Logger 类**：四个日志级别
| 级别 | 用途 | 示例 |
|---|---|---|
| `debug` | 详细的执行过程 | 网络请求URL、响应内容长度、规则解析步骤 |
| `info` | 关键业务节点 | 开始搜索、获取详情成功、解析完成 |
| `warning` | 异常但不影响继续运行 | 字段解析返回空、响应状态码非200 |
| `error` | 影响功能的错误 | 网络超时、解析抛出异常、数据库写入失败 |

**LogHelper 类**：按功能模块分组的方法
| 模块 | 方法示例 | 植入位置 |
|---|---|---|
| `BookInfo` | `bookInfoStart`, `bookInfoFetchSuccess`, `bookInfoParseStart`, `bookInfoFieldParsed` | `model/book_info.dart` |
| `WebBook` | `searchStart`, `searchSourceStart`, `searchSourceComplete` | `model/web_book.dart` |
| `Analyzer` | `analyzerSetContent`, `analyzerParseRule`, `analyzerParseResult` | `analyzer/analyze_rule.dart` |
| `Network` | `networkRequest`, `networkResponse`, `networkError` | `model/book_info.dart` 等中的 `_fetchUrl()` |
| `Database` | `dbQueryStart`, `dbQuerySuccess`, `dbError` | `data/dao/` |

### 10.3 日志格式

```
[时间] [级别] [模块] 内容
```

示例：
```
[2025-07-04T10:30:00.000] [INFO] [BookInfo] 开始获取书籍详情: url=...
[2025-07-04T10:30:00.001] [DEBUG] [Network] 网络请求: GET https://...
[2025-07-04T10:30:00.500] [DEBUG] [Network] 网络响应: status=200, length=12345
[2025-07-04T10:30:00.502] [INFO] [BookInfo] 解析书籍信息成功: name=测试书籍
```

### 10.4 后续增强（规划中）

1. **文件写入**：error/warning 级别日志写到 `%APPDATA%/legado/logs/` 下，崩溃后可翻阅
2. **日志轮转**：每次启动建新文件，保留最近 5 个，避免无限增长
3. **性能开关**：debug 级别日志在解析高频路径（如逐字段解析）时可能拖慢性能，预留 `isDebug` 全局开关，生产环境关闭 debug 级输出

---

## 11. TTS 听书功能（后续添加）

### 11.1 概述

TTS 功能在阅读器整体稳定后开发（P4 完成后）。本地 TTS 和在线 TTS 双模式同时支持。

### 11.2 功能需求

| 模式 | 方案 | 说明 |
|---|---|---|
| 本地 TTS | `flutter_tts` 或 Windows SAPI | 离线朗读，支持语速/音调/音量调节 |
| 在线 TTS | HTTP TTS 书源 | 通过书源配置的在线语音接口朗读，数据库已有 `http_tts` 表 |

### 11.3 需要的 UI 控件

- 悬浮播放控制条（暂停/继续/停止）
- 朗读进度显示
- 语速/音调调节面板
- TTS 书源管理界面
