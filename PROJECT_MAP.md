# Legado Windows 项目地图

## 项目概览

> **本文件由 `.trae/skills/project-mapper` 生成，`AGENTS.md` 和 `.trae/rules/debug-workflow.md` 都要求「执行任务前先读它」——所以它过期比不存在更糟：读的人会当真。改动 `lib/` 结构后请重新生成或就地更新。
> 版本号别再往这里写死，看 `pubspec.yaml`。

## 项目概览

- **项目名称**: legado_windows (Legado 阅读 Windows 桌面版)
- **版本**: 见 `pubspec.yaml` 与 `lib/config/app_version.dart`（1.0.x Stable 补丁线）
- **技术栈**: 
  - Flutter 3.44 / Dart 3.12
  - 状态管理: Provider + ChangeNotifier
  - 数据库: Drift (SQLite)
  - 网络请求: Dio
  - 解析引擎: HTML/XPath/JsonPath/正则表达式
  - TTS: flutter_tts（离线高音质引擎 sherpa_onnx / KOKORO 已于 b89fbe5e 移除）
- **平台**: Windows Desktop
- **功能**: 
  - 多源网络小说阅读器
  - 书源管理（导入、搜索、订阅）
  - 本地书籍导入（TXT/EPUB）
  - 章节内容解析与缓存
  - TTS 语音朗读
  - 阅读统计与书签
  - 数据备份与恢复
  - RSS 订阅阅读

## 目录结构

```
lib/
├── main.dart                    # 应用入口，Provider 配置，路由导航
├── analyzer/                    # 规则解析引擎
│   ├── rule_analyzer.dart       # 规则解析器核心
│   ├── analyze_by_jsonpath.dart # JsonPath 解析
│   ├── analyze_by_jsoup.dart    # HTML Jsoup 风格解析
│   ├── analyze_by_regex.dart    # 正则表达式解析
│   ├── analyze_by_xpath.dart    # XPath 解析
│   ├── analyze_url.dart         # URL 解析与构建
│   ├── js_extensions.dart       # JavaScript 扩展
│   └── js_runtime.dart          # JavaScript 运行时
├── data/                        # 数据层
│   ├── database/                # Drift 数据库定义
│   │   ├── tables/              # 数据库表定义（21 张表）
│   │   ├── views/               # 数据库视图
│   │   ├── app_database.dart    # 数据库主类
│   │   └── book_source_migration.dart # 书源迁移
│   ├── entities/                # 数据实体类
│   │   ├── rule/                # 书源规则实体（7 种规则）
│   │   ├── book.dart            # 书籍实体
│   │   ├── book_chapter.dart    # 章节实体
│   │   ├── book_source.dart     # 书源实体
│   │   └── ...                  # 其他实体类
│   └── dao/                     # 数据访问对象（DAO）
│       ├── book_dao.dart        # 书籍 DAO
│       ├── book_source_dao.dart # 书源 DAO
│       └── ...                  # 其他 DAO
├── model/                       # 业务逻辑层
│   ├── local_book/              # 本地书籍处理
│   │   ├── epub_parser.dart     # EPUB 解析器
│   │   ├── epub_open_worker.dart # EPUB 首开 worker（阶段化构建 isolate）
│   │   ├── txt_parser.dart      # TXT 解析器
│   │   └── local_book_import_service.dart # 本地书籍导入
│   ├── book_chapter_list.dart   # 章节目录获取服务
│   ├── book_content.dart        # 章节内容获取服务
│   ├── book_info.dart           # 书籍详情获取服务
│   ├── web_book.dart            # 在线书籍搜索服务
│   ├── search_result_aggregator.dart # 搜索结果聚合
│   ├── content_processor.dart   # 内容处理器
│   ├── chapter_preloader.dart   # 章节预加载
│   ├── dio_helper.dart          # Dio 网络工具
│   ├── backup_service.dart      # 备份服务
│   ├── rss_service.dart         # RSS 服务
│   └── online_tts_service.dart  # 在线 TTS 服务
├── providers/                   # 状态管理层（12 个 Provider）
│   ├── bookshelf_provider.dart  # 书架状态
│   ├── search_provider.dart     # 搜索状态
│   ├── chapter_provider.dart    # 章节状态
│   ├── book_detail_provider.dart # 书籍详情状态
│   ├── read_config_provider.dart # 阅读配置
│   ├── tts_provider.dart        # TTS 状态
│   └── ...                      # 其他 Provider
├── ui/                          # 界面层
│   ├── bookshelf/               # 书架页面
│   │   ├── bookshelf_page.dart  # 书架主页面
│   │   └── batch_source_change_page.dart # 批量换源
│   ├── reader/                  # 阅读器
│   │   ├── read_page.dart       # 阅读主页面
│   │   ├── read_view.dart       # 阅读视图
│   │   ├── page_view/           # 翻页动画
│   │   ├── painter/             # 文本绘制
│   │   └── provider/            # 阅读器本地状态
│   ├── search/                  # 搜索页面
│   │   ├── search_page.dart     # 搜索主页面
│   │   └── search_result_page.dart # 搜索结果
│   ├── source/                  # 书源管理
│   │   ├── book_source_page.dart # 书源列表
│   │   └── book_source_edit_page.dart # 书源编辑
│   ├── settings/                # 设置页面
│   │   ├── settings_page.dart   # 设置主页面
│   │   └── replace_rule_page.dart # 替换规则
│   ├── rss/                     # RSS 阅读
│   │   └── rss_page.dart        # RSS 主页面
│   └── book_info/               # 书籍详情
│       ├── book_info_page.dart  # 书籍详情页
│       └── chapter_list_page.dart # 章节列表
└── utils/                       # 工具类
    ├── logger.dart              # 日志工具（分级、去重、调试模式）
    ├── url_utils.dart           # URL 补全工具
    ├── path_utils.dart          # 路径工具
    └── window_utils.dart        # 窗口工具
```

## 核心文件表

| 文件路径 | 主要职责 | 关键类/方法 |
|---------|---------|------------|
| `lib/main.dart` | 应用入口、Provider 配置、主页面导航 | `main()`, `LegadoApp`, `MainPage` |
| `lib/model/book_chapter_list.dart` | 章节目录获取与缓存 | `BookChapterListService.getChapterList()` |
| `lib/model/book_content.dart` | 章节内容获取与缓存 | `BookContentService.getContent()` |
| `lib/model/book_info.dart` | 书籍详情解析 | `BookInfoService.getBookInfo()` |
| `lib/model/web_book.dart` | 在线书籍搜索 | `WebBook.searchBook()`, `WebBook.exploreBooks()` |
| `lib/model/search_result_aggregator.dart` | 搜索结果去重聚合 | `SearchResultAggregator.aggregate()` |
| `lib/model/backup_service.dart` | 数据备份与恢复 | `BackupService.backupData()`, `BackupService.restoreData()` |
| `lib/model/dio_helper.dart` | Dio 网络请求配置 | `DioHelper.create()` |
| `lib/analyzer/rule_analyzer.dart` | 规则解析器核心 | `RuleAnalyzer` |
| `lib/analyzer/analyze_by_xpath.dart` | XPath 解析 | `AnalyzeByXPath` |
| `lib/analyzer/analyze_by_jsonpath.dart` | JsonPath 解析 | `AnalyzeByJsonPath` |
| `lib/data/database/app_database.dart` | Drift 数据库主类 | `AppDatabase` |
| `lib/providers/bookshelf_provider.dart` | 书架状态管理 | `BookshelfProvider` |
| `lib/providers/search_provider.dart` | 搜索状态管理 | `SearchProvider` |
| `lib/providers/chapter_provider.dart` | 章节状态管理 | `ChapterProvider` |
| `lib/providers/tts_provider.dart` | TTS 状态管理 | `TtsProvider` |
| `lib/ui/reader/read_page.dart` | 阅读器主页面 | `ReadPage`, `_loadChapterContent` |
| `lib/ui/source/book_source_edit_page.dart` | 书源编辑页（含规则测试） | `BookSourceEditPage`, `_testBookInfo`, `_testToc`, `_testContent` |
| `lib/ui/bookshelf/bookshelf_page.dart` | 书架主页面 | `BookshelfPage` |
| `lib/ui/search/search_page.dart` | 搜索主页面 | `SearchPage` |

## 状态管理 (Providers)

| Provider | 文件路径 | 职责 |
|----------|---------|------|
| `BookshelfProvider` | `lib/providers/bookshelf_provider.dart` | 书架书籍列表、排序、分组、搜索过滤 |
| `SearchProvider` | `lib/providers/search_provider.dart` | 在线搜索状态、搜索结果、多源聚合 |
| `ChapterProvider` | `lib/providers/chapter_provider.dart` | 章节列表加载、排序、缓存管理 |
| `BookDetailProvider` | `lib/providers/book_detail_provider.dart` | 书籍详情加载、书源切换 |
| `BookSourceProvider` | `lib/providers/book_source_provider.dart` | 书源列表管理、启用/禁用、排序 |
| `ReadConfigProvider` | `lib/providers/read_config_provider.dart` | 阅读配置（字体、字号、间距、夜间模式） |
| `TtsProvider` | `lib/providers/tts_provider.dart` | TTS 朗读状态、进度控制、语音选择 |
| `BookmarkProvider` | `lib/providers/bookmark_provider.dart` | 书签管理 |
| `ReadingStatsProvider` | `lib/providers/reading_stats_provider.dart` | 阅读统计（时长、字数、进度） |
| `ReplaceRuleProvider` | `lib/providers/replace_rule_provider.dart` | 内容替换规则管理 |
| `RuleSubProvider` | `lib/providers/rule_sub_provider.dart` | 书源订阅管理 |
| `RssProvider` | `lib/providers/rss_provider.dart` | RSS 订阅源管理 |

## 数据库表

| 表名 | 实体类 | 文件路径 | 用途 |
|------|--------|---------|------|
| `Books` | `Book` | `lib/data/entities/book.dart` | 书籍信息 |
| `Chapters` | `BookChapter` | `lib/data/entities/book_chapter.dart` | 章节信息 |
| `BookSources` | `BookSource` | `lib/data/entities/book_source.dart` | 书源配置 |
| `BookGroups` | `BookGroup` | `lib/data/entities/book_group.dart` | 书籍分组 |
| `SearchBooks` | `SearchBook` | `lib/data/entities/search_book.dart` | 搜索结果缓存 |
| `SearchKeywords` | `SearchKeyword` | `lib/data/entities/search_keyword.dart` | 搜索历史 |
| `ReplaceRules` | `ReplaceRule` | `lib/data/entities/replace_rule.dart` | 内容替换规则 |
| `Bookmarks` | `Bookmark` | `lib/data/entities/bookmark.dart` | 书签 |
| `Cookies` | `Cookie` | `lib/data/entities/cookie.dart` | Cookie 存储 |
| `RssSources` | `RssSource` | `lib/data/entities/rss_source.dart` | RSS 源 |
| `RssArticles` | `RssArticle` | `lib/data/entities/rss_article.dart` | RSS 文章 |
| `RssStars` | `RssStar` | `lib/data/entities/rss_star.dart` | RSS 收藏 |
| `RssReadRecords` | `RssReadRecord` | `lib/data/entities/rss_read_record.dart` | RSS 阅读记录 |
| `TxtTocRules` | `TxtTocRule` | `lib/data/entities/txt_toc_rule.dart` | TXT 目录规则 |
| `ReadRecords` | `ReadRecord` | `lib/data/entities/read_record.dart` | 阅读记录 |
| `HttpTTS` | `HttpTTS` | `lib/data/entities/http_tts.dart` | HTTP TTS 配置 |
| `Caches` | `Cache` | `lib/data/entities/cache.dart` | 通用缓存 |
| `RuleSubs` | `RuleSub` | `lib/data/entities/rule_sub.dart` | 书源订阅 |
| `DictRules` | `DictRule` | `lib/data/entities/dict_rule.dart` | 字典规则 |
| `KeyboardAssists` | `KeyboardAssist` | `lib/data/entities/keyboard_assist.dart` | 键盘快捷键 |
| `Servers` | `Server` | `lib/data/entities/server.dart` | WebDAV 服务器配置 |

## 书源规则实体

| 规则类型 | 文件路径 | 用途 |
|---------|---------|------|
| `BookInfoRule` | `lib/data/entities/rule/book_info_rule.dart` | 书籍详情解析规则 |
| `SearchRule` | `lib/data/entities/rule/search_rule.dart` | 搜索结果解析规则 |
| `ExploreRule` | `lib/data/entities/rule/explore_rule.dart` | 发现/排行榜解析规则 |
| `TocRule` | `lib/data/entities/rule/toc_rule.dart` | 章节目录解析规则 |
| `ContentRule` | `lib/data/entities/rule/content_rule.dart` | 正文内容解析规则 |
| `BookListRule` | `lib/data/entities/rule/book_list_rule.dart` | 书籍列表解析规则 |
| `ReviewRule` | `lib/data/entities/rule/review_rule.dart` | 书评解析规则 |

## 关键配置

| 配置项 | 位置 | 默认值 |
|--------|------|--------|
| 数据库版本 | `lib/data/database/app_database.dart` | schemaVersion = 2 |
| 目录缓存过期 | `lib/model/book_chapter_list.dart` | 7 天 |
| 正文缓存过期 | `lib/model/book_content.dart` | 30 天 |
| 最大分页数 | `lib/model/book_chapter_list.dart` | 50 页 |
| 日志配置 | `lib/utils/logger.dart` | LogConfig.init() |
| 日志级别 | `lib/utils/logger.dart` | info (默认), debug (调试模式) |
| 日志去重窗口 | `lib/utils/logger.dart` | 1000ms |
| 窗口初始化 | `lib/utils/window_utils.dart` | WindowUtils.initWindow() |
| SQLite 预加载 | `lib/main.dart` | sqlite3.dll |
| 全局错误捕获 | `lib/main.dart` | FlutterError.onError |
| 默认请求头 | `lib/model/book_chapter_list.dart` | 移动端 UA |

## 工具类

| 文件路径 | 主要职责 | 关键方法 |
|---------|---------|---------|
| `lib/utils/logger.dart` | 日志系统（分级、去重、持久化） | `LogConfig.init()`, `Logger.debug/info/warning/error` |
| `lib/utils/url_utils.dart` | URL 补全工具 | `UrlUtils.absolute()`, `UrlUtils.fromAttribute()` |
| `lib/utils/path_utils.dart` | 路径工具 | `PathUtils.init()`, `PathUtils.ensureDirectories()` |
| `lib/utils/window_utils.dart` | 窗口管理 | `WindowUtils.initWindow()` |

## 网络层

- **Dio 配置**: `lib/model/dio_helper.dart`
- **Cookie 管理**: `dio_cookie_manager`
- **并发控制**: `lib/model/concurrent_rate_limiter.dart`
- **请求去重**: `lib/model/book_content.dart` (inflightRequests)

## 解析引擎

- **核心解析器**: `lib/analyzer/rule_analyzer.dart`
- **支持的解析方式**:
  - XPath (基于 `xpath_selector`)
  - JsonPath (基于 `json_path`)
  - Jsoup 风格选择器 (基于 `html`)
  - 正则表达式
  - JavaScript 执行 (基于 `flutter_js`)

## 导航路由

应用采用命令式导航 (`Navigator.push`)，主要页面路由：

- 书架 → `BookshelfPage`
- 搜索 → `SearchPage`
- 书源管理 → `BookSourcePage`
- 阅读器 → `ReadPage`
- 书籍详情 → `BookInfoPage`
- 设置 → `SettingsPage`
- 批量换源 → `BatchSourceChangePage`
- 书源订阅 → `RuleSubPage`
- RSS 阅读 → `RssPage`
- 替换规则 → `ReplaceRulePage`
- TTS 设置 → `TtsEnginePage`
- 阅读统计 → `ReadingStatsPage`
- 日志查看 → `LogViewerPage`

## 使用规则

在未来的开发任务中，应优先查阅此地图来定位文件和理解结构，而不是盲目搜索。
当项目结构发生重大变化时，应更新此文档。
