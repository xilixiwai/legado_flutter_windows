# 全应用页面与功能入口地图

本表用于新主题、共享组件改动和 UI 回归盘点。入口及组件名按本分支源码核对；目录结构可随源码变动，任何新增的 route、dialog、sheet、overlay 或 native window 都应同步更新本表。

## 覆盖口径

- **32 个页面／主要视觉表面**：统计有独立页面职责的页面类。书架、发现、书源、订阅四个主入口分别计数；发现页中的搜索结果和书源探索视图也作为不同内容态列出。主题封装器、同一 RSS 页面内源列表／文章列表态、书源管理器和规则订阅管理器的 Moon 子组件不重复计为页面。
- **33 组弹窗／Sheet／抽屉／菜单覆盖入口**：按源码调用点的功能簇计数；同一功能簇中列出的确认、选择和进度变体都纳入覆盖。此口径用于逐入口核对，并非应用运行时控件实例数。
- **1 个独立原生窗口功能**：阅读悬浮窗；它含主浮窗和自身设置面板。独立 Flutter 播放引擎与原生 companion 是同一用户功能，不重复计数。

视觉作用域：**共享底图**表示由 `LegadoApp` 的 `AppThemeBackdrop` 在 Navigator 内容之后提供；**MoonThemeTokens**表示当前主题扩展可用；**MoonSceneScope**表示亮场景前景／衬底状态可用；**独立原生窗口**表示 Windows companion 自身合成。前三者可同时作用，不是互斥标签。

全局壳层与 Provider 注册在 [`lib/main.dart`](../../lib/main.dart)：`LegadoApp` 包装 `MoonSceneScope`、`MoonWindowChrome` 与 `AppThemeBackdrop`；`MainPage` 使用 IndexedStack 承载四个主入口。视觉骨架见 [`lib/ui/theme/moon_chrome.dart`](../../lib/ui/theme/moon_chrome.dart)。主数据作用域注册 `BookshelfProvider`、`SearchProvider`、`BookSourceProvider`、`BookDetailProvider`、`ChapterProvider`、`BookmarkProvider`、`ReadConfigProvider`、`TtsProvider`、`ReadingStatsProvider`、`ReplaceRuleProvider`、`RuleSubProvider`、`RssProvider`、`SubscriptionProvider` 和 `PrivacyModeProvider`；下表列出页面直接相关依赖。

## 页面与主要视觉表面（32）

| 分类 | 页面／表面 | 精确源码路径 | 入口触发路径 | 视觉作用域 | 核心功能依赖 | 换肤／加主题逐页核对 |
| --- | --- | --- | --- | --- | --- | --- |
| 主框架 | 书架 | [`lib/ui/bookshelf/bookshelf_page.dart`](../../lib/ui/bookshelf/bookshelf_page.dart) | `MainPage._pageForIndex(0)`；`MoonFrame` 导航 | 共享底图、MoonThemeTokens、MoonSceneScope | `BookshelfProvider`、`BookSourceProvider`、`BookmarkProvider`、`ReadConfigProvider` | 封面／列表与筛选状态；多选、空／载入态；抽屉和窗口搜索不能重复造功能 |
| 主框架 | 发现／在线搜索 | [`lib/ui/search/search_page.dart`](../../lib/ui/search/search_page.dart) | `MainPage._pageForIndex(1)`；空词显示书源探索入口 | 共享底图、MoonThemeTokens、MoonSceneScope | `SearchProvider`、`BookSourceProvider`、`AppDatabase`；独立搜索包装器会创建局部 `SearchProvider` | 搜索中／历史／空结果；书源登录和清历史入口；书架标题栏搜索只筛书架，不混为在线搜索 |
| 主框架 | 发现中的书源探索内容态 | [`lib/ui/search/explore_page.dart`](../../lib/ui/search/explore_page.dart) | `SearchPage` 根据选中书源／探索卡片组装 `ExplorePage` | 共享底图、MoonThemeTokens、MoonSceneScope | `WebBook.exploreBooks`、`ExploreResultPaginator`、`AppDatabase`、书源变量工具 | 书源类型、分页、封面大／小视图、空／错态、窄窗；它是发现内容态，不另造导航 |
| 主框架 | 发现搜索结果内容态 | [`lib/ui/search/search_result_page.dart`](../../lib/ui/search/search_result_page.dart) | `SearchPage` 搜索结果显示 `SearchResultPage` | 共享底图、MoonThemeTokens、MoonSceneScope | `SearchProvider`、`BookDetailProvider`、`BookSourceProvider` | 结果卡片、书源分组、选中／加载和跳详情；验证搜索链路与原入口 |
| 主框架 | 书源管理 | [`lib/ui/source/book_source_page.dart`](../../lib/ui/source/book_source_page.dart)、[`lib/ui/source/book_source_manager_moon.dart`](../../lib/ui/source/book_source_manager_moon.dart) | `MainPage._pageForIndex(2)`；主题下由 `BookSourcePage` 组装 `MoonBookSourceManagerPage` | 共享底图、MoonThemeTokens、MoonSceneScope | `BookSourceProvider`、`AppDatabase`、Cookie／缓存 DAO、`Dio` | 搜索、类型／启用／分组过滤、多选、分页、登录、导入导出和删除；Moon 子组件是本页视图而非另一页 |
| 主框架 | 内容订阅管理 | [`lib/ui/subscription/subscription_page.dart`](../../lib/ui/subscription/subscription_page.dart) | `MainPage._pageForIndex(3)` | 共享底图、MoonThemeTokens、MoonSceneScope | `SubscriptionProvider`、`BookSourceProvider` | 来源管理、增删改／导入、刷新、主题对话框及源操作菜单 |
| 内容订阅 | 文章列表 | [`lib/ui/subscription/article_list_page.dart`](../../lib/ui/subscription/article_list_page.dart) | 从 `SubscriptionPage` 选择订阅源后 push `ArticleListPage` | 共享底图、MoonThemeTokens、MoonSceneScope | `SubscriptionProvider` | 未读／收藏／加载与批量操作；条目菜单另计 Sheet |
| 内容订阅 | 文章正文 | [`lib/ui/subscription/article_list_page.dart`](../../lib/ui/subscription/article_list_page.dart) | `_showArticleContent` push 文件内 `_SubscriptionArticleContentPage` | 共享底图、MoonThemeTokens、MoonSceneScope | `SubscriptionProvider.loadArticleContent` | 正文滚动、图文和阅读状态；保持加载接口与阅读器数据流独立 |
| RSS | RSS 来源与文章阅读（同一页面两态） | [`lib/ui/rss/rss_page.dart`](../../lib/ui/rss/rss_page.dart)、[`lib/ui/rss/rss_source_list_moon.dart`](../../lib/ui/rss/rss_source_list_moon.dart)、[`lib/ui/rss/rss_article_list_moon.dart`](../../lib/ui/rss/rss_article_list_moon.dart) | `MoonMainMenuAction.rssReader`；`RssPage` 按 `currentSourceUrl` 切换列表 | 共享底图、MoonThemeTokens、MoonSceneScope | `RssProvider`、`CachedNetworkImage`、`url_launcher` | 来源／文章两态、刷新中／错误／重试、已读／收藏、布局宽度和增删来源弹窗 |
| 书籍 | 书籍详情 | [`lib/ui/book_info/book_info_page.dart`](../../lib/ui/book_info/book_info_page.dart) | 书架、搜索结果或订阅书籍卡片 push `BookInfoPage` | 共享底图、MoonThemeTokens、MoonSceneScope | `BookDetailProvider`、`BookSourceProvider`、`ChapterProvider`、`TtsProvider`、`BookContentService` | 封面、目录、更新、换源、导入与阅读入口；本地／在线书状态及加载／错误 |
| 书籍 | 章节目录页 | [`lib/ui/book_info/chapter_list_page.dart`](../../lib/ui/book_info/chapter_list_page.dart) | 书籍详情页章节列表的独立路由 | 共享底图、MoonThemeTokens、MoonSceneScope | `ChapterProvider`、`BookDetailProvider` | 章节滚动、当前章、批量更新和内容可读性 |
| 书架工具 | 分组管理页 | [`lib/ui/bookshelf/group_management_page.dart`](../../lib/ui/bookshelf/group_management_page.dart) | `MoonMainMenuAction.groupManagement`；书籍／书架入口 | 共享底图、MoonThemeTokens、MoonSceneScope | `BookshelfProvider`、`AppDatabase`、`BookGroupDao` | 分组列表、创建／排序／重命名／删除、阅读入口和组内批操作 |
| 书架工具 | 批量换源页 | [`lib/ui/bookshelf/batch_source_change_page.dart`](../../lib/ui/bookshelf/batch_source_change_page.dart) | `MoonMainMenuAction.batchSourceChange` | 共享底图、MoonThemeTokens、MoonSceneScope | `BookshelfProvider`、`BookSourceProvider` | 选择、匹配、无源、执行中和完成状态；不改变批量换源逻辑 |
| 数据导入 | Web Service 导入页 | [`lib/ui/bookshelf/web_service_import_page.dart`](../../lib/ui/bookshelf/web_service_import_page.dart) | 书架导入 Sheet 选择“导入 Web Service 数据” | 共享底图、MoonThemeTokens、MoonSceneScope | `BookshelfProvider`、`BookSourceProvider`、`AppDatabase` | Android Web Service 连接、书架数据解析、来源匹配与冲突导入；敏感信息不出现在视觉样例 |
| 搜索／源 | 在线搜索包装页面 | [`lib/ui/search/search_page.dart`](../../lib/ui/search/search_page.dart) | `BookInfoPage` 以初始关键词 push `OnlineBookSearchPage` | 共享底图、MoonThemeTokens、MoonSceneScope | `AppDatabase`、包装器内新建的 `SearchProvider`、`BookSourceProvider` | 初始关键词、离开方式、搜索／结果状态；它复用 `SearchPage`，不复制一套搜索布局 |
| 书源 | 书源编辑页 | [`lib/ui/source/book_source_edit_page.dart`](../../lib/ui/source/book_source_edit_page.dart) | `BookSourcePage` 的新增／编辑入口 | 共享底图、MoonThemeTokens、MoonSceneScope | `BookSourceProvider`、`AppDatabase`、`Dio`、Cookie／缓存 DAO | 表单密度、规则编辑器、测试／日志弹窗、导入值及明暗切换 |
| 书源 | 书源登录页 | [`lib/ui/source/book_source_login_page.dart`](../../lib/ui/source/book_source_login_page.dart) | 书源列表或详情触发登录 | 共享底图、MoonThemeTokens、MoonSceneScope | `BookSourceProvider`、Cookie／登录 header／变量存储 | WebView、登录表单、Cookie 编辑与错误状态；检查敏感字段遮蔽 |
| 书源 | 书源迁移页 | [`lib/ui/source/book_source_migration_page.dart`](../../lib/ui/source/book_source_migration_page.dart) | `BookSourcePage` 数据迁移入口 | 共享底图、MoonThemeTokens、MoonSceneScope | `AppDatabase`、`BookSourceProvider` | 迁移来源、确认、进度、结果和不可逆提示 |
| 书源规则 | 书源订阅管理 | [`lib/ui/source/rule_sub_page.dart`](../../lib/ui/source/rule_sub_page.dart)、[`lib/ui/source/rule_sub_manager_moon.dart`](../../lib/ui/source/rule_sub_manager_moon.dart) | `MoonMainMenuAction.sourceSubscriptions`；主题下路由内部切换 `MoonRuleSubManagerPage` | 共享底图、MoonThemeTokens、MoonSceneScope | `RuleSubProvider` | 订阅列表、更新／启用、添加／删除弹窗；保留列表操作和状态 |
| 书源规则 | TXT 目录规则设置 | [`lib/ui/settings/txt_toc_rule_settings_page.dart`](../../lib/ui/settings/txt_toc_rule_settings_page.dart) | `MoonMainMenuAction.chapterRules` | 共享底图、MoonThemeTokens、MoonSceneScope | `ReadConfigProvider`、规则数据库访问 | 规则列表、试用／编辑、导入、删除和排序 |
| 阅读器 | 阅读页 | [`lib/ui/reader/read_page.dart`](../../lib/ui/reader/read_page.dart)、[`lib/ui/reader/read_view.dart`](../../lib/ui/reader/read_view.dart) | 书架、书籍详情或分组阅读入口；按书籍类型选择阅读器 | 共享底图、MoonThemeTokens、MoonSceneScope；正文由独立阅读配置绘制 | `ChapterProvider`、`BookDetailProvider`、`BookshelfProvider`、`ReadConfigProvider`、`BookmarkProvider`、`TtsProvider`、`BookContentService`、`ChapterPreloader`、`WebServiceReaderService`、`WebServiceProgressSyncController`、`LyricsOverlayService` | 正文／工具栏／目录／设置／听书条分层；含 Android Web Service 绑定目录、正文缓存隔离、UTF-16 字符偏移与双向进度同步；原有翻页、选字、滚轮、章间导航和状态恢复保持一致 |
| 阅读器 | 漫画阅读页 | [`lib/ui/reader/manga_reader_page.dart`](../../lib/ui/reader/manga_reader_page.dart) | 书籍详情或书架检测漫画后打开 | 共享底图、MoonThemeTokens、MoonSceneScope；漫画资源独立加载 | `BookDetailProvider`、`ChapterProvider`、`ReadConfigProvider` | 图片适配、章节切换、加载／预载弹窗和缩放；不要把小说分页控件套入 |
| 阅读器 | 视频播放页 | [`lib/ui/reader/video_player_page.dart`](../../lib/ui/reader/video_player_page.dart) | 书籍详情或书架检测视频内容后打开 | 共享底图、MoonThemeTokens、MoonSceneScope；视频由 WebView／平台视图绘制 | 书籍／章节入口、`webview_windows`、视频解析与播放器接口 | 播放器平台层、控制条、章节选择 Sheet、窗口尺寸及返回行为 |
| 阅读器 | 阅读统计 | [`lib/ui/reader/reading_stats_page.dart`](../../lib/ui/reader/reading_stats_page.dart)、[`lib/ui/reader/reading_stats_moon.dart`](../../lib/ui/reader/reading_stats_moon.dart) | `MoonFrame.onStats` 或 `moon_reading_summary.dart` | 共享底图、MoonThemeTokens、MoonSceneScope | `ReadingStatsProvider`、`AppDatabase` | 图表、时间／范围菜单、记录空态、删除／清空确认及图例 |
| 阅读器规则 | 书籍目录规则页 | [`lib/ui/reader/book_toc_rule_page.dart`](../../lib/ui/reader/book_toc_rule_page.dart) | 阅读页“更多／章节规则”入口 | 共享底图、MoonThemeTokens、MoonSceneScope | `BookDetailProvider`、`ChapterProvider`、TXT 目录设置入口 | 当前书规则、打开 TXT 规则子页、保存返回与扫描状态 |
| 设置 | 设置页 | [`lib/ui/settings/settings_page.dart`](../../lib/ui/settings/settings_page.dart)、[`lib/ui/settings/settings_page_moon.dart`](../../lib/ui/settings/settings_page_moon.dart) | `MainPage._openMoonSettings`；`MoonFrame` 的设置按钮 | 共享底图、MoonThemeTokens、MoonSceneScope | `ReadConfigProvider`、`BookshelfProvider`、`PrivacyModeProvider`、备份／恢复服务 | 外观、阅读、资源、数据、安全各分区与弹窗；应用外观不得覆盖阅读配置 |
| 设置 | 应用背景设置 | [`lib/ui/settings/app_background_settings.dart`](../../lib/ui/settings/app_background_settings.dart) | 设置页“应用背景”入口 | 共享底图、MoonThemeTokens、MoonSceneScope | `ReadConfigProvider`、`AppBackgroundCatalog`、`AppBackgroundConfig` | 默认／用户图片、适配／明暗场景、错误回退与预览；持久化单一来自 ReadConfigProvider |
| 设置 | TTS 引擎页 | [`lib/ui/settings/tts_engine_page.dart`](../../lib/ui/settings/tts_engine_page.dart) | 设置入口、阅读页朗读设置导航或主菜单 | 共享底图、MoonThemeTokens、MoonSceneScope | `TtsProvider`、`ReadConfigProvider`、`OnlineTtsEngine` | 系统／网络引擎、代理地址、试用、删除和编辑入口 |
| 设置 | TTS 引擎编辑页 | [`lib/ui/settings/tts_engine_page.dart`](../../lib/ui/settings/tts_engine_page.dart) | TTS 引擎页新增或编辑引擎 | 共享底图、MoonThemeTokens、MoonSceneScope | `TtsProvider`、在线 TTS 配置 | 编辑表单、请求模板、保存／验证和错误；凭据遮蔽 |
| 设置 | 替换规则页 | [`lib/ui/settings/replace_rule_page.dart`](../../lib/ui/settings/replace_rule_page.dart) | `MoonMainMenuAction.replaceRules` | 共享底图、MoonThemeTokens、MoonSceneScope | `ReplaceRuleProvider` | 规则排序、启用、导入导出、删除确认与结果 |
| 设置 | 替换规则编辑页 | [`lib/ui/settings/replace_rule_edit_page.dart`](../../lib/ui/settings/replace_rule_edit_page.dart) | 替换规则页新增／编辑入口 | 共享底图、MoonThemeTokens、MoonSceneScope | `ReplaceRuleProvider` | 规则编辑、正则选项、预览和保存；行为不得随换肤改变 |
| 设置 | 日志查看页 | [`lib/ui/settings/log_viewer_page.dart`](../../lib/ui/settings/log_viewer_page.dart) | `MoonMainMenuAction.logs` | 共享底图、MoonThemeTokens、MoonSceneScope | `LogHelper`／日志文件读取 | 长行、级别过滤、滚动与清除确认；不得将真实私有日志用于设计样例 |

## 弹窗、BottomSheet 与覆盖层（33 组）

| # | 表面／交互簇 | 精确源码路径 | 入口触发路径 | 视觉作用域 | 核心功能依赖 | 换肤核对要点 |
| ---: | --- | --- | --- | --- | --- | --- |
| 1 | 导入书籍方式 Sheet（多选文件／文件夹／Web Service） | [`lib/main.dart`](../../lib/main.dart) | 书架侧栏导入按钮 | 共享底图、MoonThemeTokens | `FilePicker`、`BookshelfProvider` | 窄窗、三种入口区分、返回后选择器流程 |
| 2 | 批量导入进度对话框及完成提示 | [`lib/main.dart`](../../lib/main.dart) | 书籍导入开始后显示进度；完成后 SnackBar | 共享底图、MoonThemeTokens | `BookshelfProvider.batchImportFiles` | 不可关闭进度、数量和完成／失败文案可读 |
| 3 | 关于对话框 | [`lib/main.dart`](../../lib/main.dart) | 主菜单“关于” | 共享底图、MoonThemeTokens | `AppVersion` | 窗口大小与版本文本 |
| 4 | 书架批量分组选择与多选删除确认 | [`lib/ui/bookshelf/bookshelf_page.dart`](../../lib/ui/bookshelf/bookshelf_page.dart) | 书架多选工具栏 | 共享底图、MoonThemeTokens | `BookshelfProvider`、`BookGroupDao` | 长组名、多选数量、危险操作确认 |
| 5 | 书籍操作 Sheet | [`lib/ui/bookshelf/bookshelf_page.dart`](../../lib/ui/bookshelf/bookshelf_page.dart) | 书架长按／条目操作 | 共享底图、MoonThemeTokens | `BookshelfProvider`、`BookSourceProvider` | 阅读、详情、多选、分组、删除操作准确且次序清楚 |
| 6 | 单书分组管理对话框 | [`lib/ui/bookshelf/bookshelf_page.dart`](../../lib/ui/bookshelf/bookshelf_page.dart) | 书籍操作 Sheet“管理分组” | 共享底图、MoonThemeTokens | `AppDatabase`、`BookGroupDao`、`BookshelfProvider` | 分组复选、空组提示、滚动和保存反馈 |
| 7 | 删除书籍确认 | [`lib/ui/bookshelf/bookshelf_page.dart`](../../lib/ui/bookshelf/bookshelf_page.dart) | 书籍操作或批量工具栏 | 共享底图、MoonThemeTokens | `BookshelfProvider` | 删除对象／范围明确，危险按钮对比充分 |
| 8 | 分组新建、选项 Sheet、重命名与删除确认 | [`lib/ui/bookshelf/group_management_page.dart`](../../lib/ui/bookshelf/group_management_page.dart) | 分组管理页按钮／分组条目 | 共享底图、MoonThemeTokens | `AppDatabase`、`BookGroupDao`、`BookshelfProvider` | 表单、分组操作和引用书籍提示 |
| 9 | Web Service 来源匹配选择 | [`lib/ui/bookshelf/web_service_import_page.dart`](../../lib/ui/bookshelf/web_service_import_page.dart) | 连接 Android Web Service 并解析书架后存在来源匹配项 | 共享底图、MoonThemeTokens | `BookSourceProvider`、`AppDatabase` | 长来源名、无匹配状态、选择后导入边界 |
| 10 | 详情页刷新进度、下载文件选择、目录失败／空目录重试、换源选择 | [`lib/ui/book_info/book_info_page.dart`](../../lib/ui/book_info/book_info_page.dart) | 详情页刷新目录、下载或换源操作 | 共享底图、MoonThemeTokens | `BookDetailProvider`、`ChapterProvider`、`BookSourceProvider`、文件选择服务 | 等待、成功／失败、重试／取消和候选来源状态 |
| 11 | 隐私模式退出／解锁／设置密码／清空保险库确认 | [`lib/ui/privacy/privacy_mode_dialog.dart`](../../lib/ui/privacy/privacy_mode_dialog.dart) | 主菜单或隐私模式切换 | 共享底图、MoonThemeTokens | `PrivacyModeProvider` | 密码字段、错误提示、危险清理确认；不泄露密码 |
| 12 | 清空在线搜索历史 | [`lib/ui/search/search_page.dart`](../../lib/ui/search/search_page.dart) | 搜索页历史操作 | 共享底图、MoonThemeTokens | `SearchProvider` | 清理范围、取消／确定与空历史态 |
| 13 | 阅读页付费章节确认、编码选择 Sheet、更多操作 Sheet、规则处理进度 | [`lib/ui/reader/read_page.dart`](../../lib/ui/reader/read_page.dart) | 阅读工具栏／章节事件 | 共享底图、MoonThemeTokens、MoonSceneScope | `ChapterProvider`、`ReadConfigProvider`、`TtsProvider`、规则与购买接口 | 目录、书签、搜索、日夜切换、悬浮窗等入口无重复；进度不可误关 |
| 14 | 阅读目录／书签／正文搜索抽屉 | [`lib/ui/reader/reader_drawer.dart`](../../lib/ui/reader/reader_drawer.dart)、[`lib/ui/reader/read_page.dart`](../../lib/ui/reader/read_page.dart) | 阅读页目录图标、书签入口或抽屉切换 | 共享底图、MoonThemeTokens、MoonSceneScope | `BookmarkProvider`、`ChapterProvider`、阅读页搜索回调、`CacheDao` | 单一贴边覆盖、当前章／书签／增量搜索三标签；关闭恢复正文，不重排分页或手势 |
| 15 | 阅读设置 BottomSheet | [`lib/ui/reader/read_page.dart`](../../lib/ui/reader/read_page.dart)、[`lib/ui/reader/reader_settings_moon.dart`](../../lib/ui/reader/reader_settings_moon.dart) | 阅读页底部设置控件 | 共享底图、MoonThemeTokens、MoonSceneScope | `ReadConfigProvider`、`ChapterProvider` | 正文专属纸色／图片／字号／排版；应用玻璃滑块不能重复出现 |
| 16 | 朗读设置主弹窗及引擎模式告警 | [`lib/ui/reader/tts_settings_dialog.dart`](../../lib/ui/reader/tts_settings_dialog.dart) | 阅读页朗读控制入口 | 共享底图、MoonThemeTokens、MoonSceneScope | `TtsProvider`、`MoonReaderSettingsColors` | 遮挡控制条下层文字、状态与前景可读、真实运行输入；透明只改表面 |
| 17 | 页内朗读条速度／朗读设置 Sheet 与未配置提示 | [`lib/ui/reader/tts_control_bar.dart`](../../lib/ui/reader/tts_control_bar.dart) | 阅读页显示朗读条，点击设置或未配置动作 | 共享底图、MoonThemeTokens、MoonSceneScope | `TtsProvider`、`ReadConfigProvider` | 条与菜单不互相覆盖；暂停／播放／错误态及覆盖前景 |
| 18 | 漫画预载对话框 | [`lib/ui/reader/manga_reader_page.dart`](../../lib/ui/reader/manga_reader_page.dart) | 漫画阅读页预载配置入口 | 共享底图、MoonThemeTokens | `ChapterProvider`、漫画预载器 | 选择项、处理中与关闭行为 |
| 19 | 视频章节选择 Sheet | [`lib/ui/reader/video_player_page.dart`](../../lib/ui/reader/video_player_page.dart) | 视频控制栏章节按钮 | 共享底图、MoonThemeTokens | 视频播放状态、章节列表 | 章节列表、当前选中和可用高度 |
| 20 | 阅读统计范围菜单及删除／清空记录确认 | [`lib/ui/reader/reading_stats_page.dart`](../../lib/ui/reader/reading_stats_page.dart)、[`lib/ui/reader/reading_stats_moon.dart`](../../lib/ui/reader/reading_stats_moon.dart) | 统计图表范围或记录操作 | 共享底图、MoonThemeTokens、MoonSceneScope | `ReadingStatsProvider` | 透明路由覆盖时须正确裁下层字；危险操作可辨 |
| 21 | RSS 添加源、删除确认及批量清除已读确认 | [`lib/ui/rss/rss_page.dart`](../../lib/ui/rss/rss_page.dart)、[`lib/ui/rss/rss_source_list_moon.dart`](../../lib/ui/rss/rss_source_list_moon.dart)、[`lib/ui/rss/rss_article_list_moon.dart`](../../lib/ui/rss/rss_article_list_moon.dart) | RSS 来源列表或文章工具栏 | 共享底图、MoonThemeTokens、MoonSceneScope | `RssProvider` | 用户输入、来源名称、错误说明、清除范围和确认反馈 |
| 22 | 清空日志确认 | [`lib/ui/settings/log_viewer_page.dart`](../../lib/ui/settings/log_viewer_page.dart) | 日志查看页清除按钮 | 共享底图、MoonThemeTokens | 日志文件服务 | 目录／范围、取消与确认 |
| 23 | 替换规则删除／导入及导出完成提示 | [`lib/ui/settings/replace_rule_page.dart`](../../lib/ui/settings/replace_rule_page.dart) | 替换规则列表工具栏／条目 | 共享底图、MoonThemeTokens | `ReplaceRuleProvider`、剪贴板 | 文件／剪贴板选择、规则名称与结果提示 |
| 24 | 正文预设、字体尺寸、行距、段距、字距对话框 | [`lib/ui/settings/settings_page.dart`](../../lib/ui/settings/settings_page.dart) | 阅读设置对应调节行 | 共享底图、MoonThemeTokens、MoonSceneScope | `ReadConfigProvider` | 即时调整、范围和值；不改变应用外壳 Token |
| 25 | 阅读背景／翻页／进度／布局／排序／列数选择器 | [`lib/ui/settings/settings_page.dart`](../../lib/ui/settings/settings_page.dart) | 阅读配置选项行 | 共享底图、MoonThemeTokens、MoonSceneScope | `ReadConfigProvider`、`BookshelfProvider` | 当前选择标记、长列表／窄窗、背景错误回退 |
| 26 | 数据保留期、数据恢复、清空数据确认 | [`lib/ui/settings/settings_page.dart`](../../lib/ui/settings/settings_page.dart) | 设置页数据管理操作 | 共享底图、MoonThemeTokens | `BackupService`、`ReadConfigProvider`、数据库层 | 明确恢复／清空范围和不可逆性；不为风格改变实际操作 |
| 27 | TTS 代理设置、引擎删除、源／在线 TTS 试用结果 | [`lib/ui/settings/tts_engine_page.dart`](../../lib/ui/settings/tts_engine_page.dart)、[`lib/ui/source/book_source_edit_page.dart`](../../lib/ui/source/book_source_edit_page.dart) | 引擎／书源编辑操作 | 共享底图、MoonThemeTokens | `TtsProvider`、`BookSourceProvider`、网络接口 | 凭据遮蔽、请求状态、长日志与试用结果 |
| 28 | TXT 目录规则编辑／导入／删除 | [`lib/ui/settings/txt_toc_rule_settings_page.dart`](../../lib/ui/settings/txt_toc_rule_settings_page.dart) | TXT 规则设置页工具栏／条目 | 共享底图、MoonThemeTokens | 目录规则存取与 `ReadConfigProvider` | 编辑密度、验证错误、导入条数与危险确认 |
| 29 | 书源批量导入、导出、单条导出、删除与多选删除确认 | [`lib/ui/source/book_source_page.dart`](../../lib/ui/source/book_source_page.dart) | 书源页工具栏／选中条目 | 共享底图、MoonThemeTokens、MoonSceneScope | `BookSourceProvider`、`AppDatabase`、文件／剪贴板 | 多选数、格式／来源选择、长文本、危险确认 |
| 30 | 书源测试进度／结果及手动 Cookie 编辑 | [`lib/ui/source/book_source_edit_page.dart`](../../lib/ui/source/book_source_edit_page.dart)、[`lib/ui/source/book_source_login_page.dart`](../../lib/ui/source/book_source_login_page.dart) | 书源编辑测试或登录页 Cookie 操作 | 共享底图、MoonThemeTokens | 书源规则解析、`Dio`、Cookie DAO | 运行日志与敏感 Cookie 掩码；不同状态不复用错误色 |
| 31 | 书源迁移确认、订阅规则添加／删除 | [`lib/ui/source/book_source_migration_page.dart`](../../lib/ui/source/book_source_migration_page.dart)、[`lib/ui/source/rule_sub_page.dart`](../../lib/ui/source/rule_sub_page.dart)、[`lib/ui/source/rule_sub_manager_moon.dart`](../../lib/ui/source/rule_sub_manager_moon.dart) | 迁移、源订阅列表工具栏／条目 | 共享底图、MoonThemeTokens、MoonSceneScope | `BookSourceProvider`、`RuleSubProvider`、`AppDatabase` | 不同业务操作的正文、二次确认和执行状态要分别核对 |
| 32 | 内容订阅添加／JSON 导入／来源操作与文章操作 Sheet／管理确认 | [`lib/ui/subscription/subscription_page.dart`](../../lib/ui/subscription/subscription_page.dart)、[`lib/ui/subscription/add_subscription_dialog.dart`](../../lib/ui/subscription/add_subscription_dialog.dart)、[`lib/ui/subscription/subscription_moon_dialog.dart`](../../lib/ui/subscription/subscription_moon_dialog.dart)、[`lib/ui/subscription/article_list_page.dart`](../../lib/ui/subscription/article_list_page.dart) | 订阅页工具栏、源条目、文章条目 | 共享底图、MoonThemeTokens、MoonSceneScope | `SubscriptionProvider` | 订阅字段、刷新／删除确认、文章已读／收藏动作和菜单样式 |
| 33 | 主菜单覆盖层 | [`lib/ui/main_menu/moon_main_menu.dart`](../../lib/ui/main_menu/moon_main_menu.dart)、[`lib/main.dart`](../../lib/main.dart) | `MoonFrame.onOpenMenu`；侧栏主菜单按钮 | 共享底图、MoonThemeTokens、MoonSceneScope | `MainPage._handleMoonMainMenuAction`、`PrivacyModeProvider` | 菜单层级、滚动、键盘 Escape／外部点击关闭、窄窗、隐私模式状态及所有动作路由 |

## 独立原生窗口（1）

| 功能 | 精确源码路径 | 入口触发路径 | 视觉作用域 | 核心功能依赖 | 换肤／加主题核对 |
| --- | --- | --- | --- | --- | --- |
| 阅读／听书悬浮窗及其设置面板 | [`lib/ui/reader/read_page.dart`](../../lib/ui/reader/read_page.dart)、[`lib/ui/reader/lyrics_overlay.dart`](../../lib/ui/reader/lyrics_overlay.dart)、[`native/overlay_poc/main.cpp`](../../native/overlay_poc/main.cpp)、[`native/overlay_poc/ipc_pipe.cpp`](../../native/overlay_poc/ipc_pipe.cpp)、[`native/overlay_poc/README.md`](../../native/overlay_poc/README.md) | 阅读页工具栏或“更多”中的“听书悬浮窗” | 独立原生窗口 | `LyricsOverlayService`、`LyricsOverlayPreferences`、`TtsProvider`、named-pipe IPC 与 Windows companion | 主题不改 native geometry／IPC；应用内外壳明暗不混入；`0%` 背景仍保持正文 Alpha `255`，核对浅密文／深密文／亮背景、悬停控制、设置面板与 DPI |

## 增量维护检查

新增页面或入口时按以下步骤更新本表：

1. 从 `lib/main.dart` 的 `MainPage`、`MoonMainMenuAction`、`MoonFrame` 以及相关调用文件确认真实触发入口；不能只按文件名猜测页面可达性。
2. 搜索 `Navigator.push`／`buildMoonPageRoute`、`showDialog`、`showModalBottomSheet`、`OverlayEntry`，逐项登记页面、弹层和遮盖层。主页面中的列表／文章等状态若共用同一路由，注明子状态并避免重复计数。
3. 对照 Provider／Service 实际调用和上层主题包装，记录 `AppThemeBackdrop`、`MoonThemeTokens`、`MoonSceneScope` 或原生窗口边界。页面层不自行建立第二个视觉或功能控制源。
4. 更新本页统计口径，并在新主题验收时逐行核对空／加载／错误／选中／展开、明暗外壳、亮场景、窄窗、键盘和真实入口。
