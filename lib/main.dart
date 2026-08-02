import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:desktop_multi_window/desktop_multi_window.dart';

import 'config/app_constants.dart';
import 'config/app_version.dart';
import 'data/database/app_database.dart';
import 'data/dao/cache_dao.dart';
import 'data/dao/reading_session_dao.dart';
import 'ui/reader/lyrics_overlay.dart';
import 'providers/book_source_provider.dart';
import 'providers/search_provider.dart';
import 'providers/chapter_provider.dart';
import 'providers/book_detail_provider.dart';
import 'providers/bookshelf_provider.dart';
import 'providers/replace_rule_provider.dart';
import 'providers/bookmark_provider.dart';
import 'providers/reading_stats_provider.dart';
import 'providers/tts_provider.dart';
import 'providers/read_config_provider.dart';
import 'providers/rule_sub_provider.dart';
import 'providers/rss_provider.dart';
import 'providers/subscription_provider.dart';
import 'providers/privacy_mode_provider.dart';
import 'ui/bookshelf/bookshelf_page.dart';
import 'ui/bookshelf/batch_source_change_page.dart';
import 'ui/bookshelf/group_management_page.dart';
import 'ui/bookshelf/web_service_import_page.dart';
import 'ui/search/search_page.dart';
import 'ui/source/book_source_page.dart';
import 'ui/settings/replace_rule_page.dart';
import 'ui/settings/txt_toc_rule_settings_page.dart';
import 'ui/reader/reading_stats_page.dart';
import 'ui/settings/tts_engine_page.dart';
import 'ui/settings/log_viewer_page.dart';
import 'ui/settings/settings_page.dart';
import 'ui/source/rule_sub_page.dart';
import 'ui/rss/rss_page.dart';
import 'ui/subscription/subscription_page.dart';
import 'ui/privacy/privacy_mode_dialog.dart';
import 'ui/theme/app_icons.dart';
import 'ui/theme/app_theme.dart';
import 'utils/logger.dart';
import 'utils/window_utils.dart';
import 'utils/path_utils.dart';
import 'utils/source_args_store.dart';
import 'utils/source_cookie_store.dart';
import 'utils/source_info_map_store.dart';
import 'utils/source_login_header_store.dart';
import 'utils/source_variable_store.dart';

void _preloadSqlite() {
  try {
    DynamicLibrary.open('sqlite3.dll');
    LogHelper.info('sqlite3.dll 预加载成功');
  } catch (e) {
    LogHelper.warning('sqlite3.dll 预加载失败（尝试绝对路径）', error: e);
    try {
      DynamicLibrary.open('${Directory.current.path}\\sqlite3.dll');
      LogHelper.info('sqlite3.dll 预加载成功（绝对路径）');
    } catch (e2) {
      LogHelper.warning('sqlite3.dll 绝对路径加载也失败', error: e2);
    }
  }
}

void main(List<String> arguments) async {
  WidgetsFlutterBinding.ensureInitialized();
  final startupWatch = Stopwatch()..start();

  // 检查是否为子窗口（听书悬浮窗）
  // desktop_multi_window 启动子窗口时传入: ["multi_window", windowId, arguments]
  if (arguments.length >= 3 &&
      arguments[0] == 'multi_window' &&
      arguments[2].contains('lyrics_overlay')) {
    final windowId = int.tryParse(arguments[1]) ?? -1;
    LogHelper.info('[LyricsOverlay] child window start: windowId=$windowId');
    final windowController = WindowController.fromWindowId(windowId);
    runApp(LyricsOverlayApp(windowController: windowController));
    return;
  }

  // 捕获 Flutter 框架错误（防止 RenderBox was not laid out 刷屏）
  FlutterError.onError = (FlutterErrorDetails details) {
    final errorStr = details.exceptionAsString();
    // 忽略布局相关错误（这些通常是无害的时序问题）
    if (errorStr.contains('RenderBox was not laid out') ||
        errorStr.contains('_debugDuringDeviceUpdate') ||
        errorStr.contains('RenderObject.layout')) {
      LogHelper.warning(
        '忽略布局错误: ${errorStr.length > 100 ? errorStr.substring(0, 100) : errorStr}',
      );
      return;
    }
    // 其他错误正常上报
    FlutterError.presentError(details);
  };

  // 捕获异步错误
  PlatformDispatcher.instance.onError = (error, stack) {
    final errorStr = error.toString();
    if (errorStr.contains('RenderBox was not laid out') ||
        errorStr.contains('_debugDuringDeviceUpdate')) {
      LogHelper.warning('忽略异步布局错误');
      return true;
    }
    return false;
  };

  // 预加载 SQLite 原生库
  _preloadSqlite();

  // 初始化路径
  PathUtils.init();
  await PathUtils.ensureDirectories();

  // 初始化日志配置
  await LogConfig.init();

  if (WindowUtils.isDesktop()) {
    await WindowUtils.initWindow();
  }

  final privacyMode = PrivacyModeProvider();
  await privacyMode.initialize();
  runApp(
    PrivacySessionRoot(privacyMode: privacyMode, startupWatch: startupWatch),
  );
}

/// 按当前会话选择公共或私密资料库，并在切换时销毁旧 Provider 作用域。
///
/// 这样所有直接读取 [AppDatabase] 的页面和 Provider 都只能拿到当前模式的
/// 数据库，不需要在每个查询路径手动追加隐私过滤条件。
class PrivacySessionRoot extends StatefulWidget {
  const PrivacySessionRoot({
    required this.privacyMode,
    required this.startupWatch,
    super.key,
  });

  final PrivacyModeProvider privacyMode;
  final Stopwatch startupWatch;

  @override
  State<PrivacySessionRoot> createState() => _PrivacySessionRootState();
}

class _PrivacySessionRootState extends State<PrivacySessionRoot> {
  late AppDatabase _database;
  bool _usingPrivateDatabase = false;
  bool _isSwitchingDatabase = false;
  int _switchRevision = 0;
  Completer<void>? _activeScopeDisposer;

  @override
  void initState() {
    super.initState();
    // 每次进程启动都固定从公共资料库开始。
    PathUtils.usePrivateStorage(false);
    _database = AppDatabase();
    widget.privacyMode.addListener(_handlePrivacyModeChanged);
    _scheduleCacheCleanup(_database);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      LogHelper.info(
        '[Startup] firstFrameMs=${widget.startupWatch.elapsedMilliseconds}',
      );
    });
  }

  @override
  void dispose() {
    widget.privacyMode.removeListener(_handlePrivacyModeChanged);
    unawaited(_database.close());
    super.dispose();
  }

  void _handlePrivacyModeChanged() {
    final targetPrivate = widget.privacyMode.isPrivateMode;
    if (targetPrivate == _usingPrivateDatabase && !_isSwitchingDatabase) return;
    final revision = ++_switchRevision;
    unawaited(_switchDatabase(targetPrivate, revision));
  }

  Future<void> _switchDatabase(bool usePrivateDatabase, int revision) async {
    try {
      if (usePrivateDatabase) {
        await PathUtils.ensurePrivateDirectories();
      }
      if (!mounted || revision != _switchRevision) return;

      // 静态书源状态可能保存 Cookie、变量或登录 Header，必须在资料库切换前
      // 清空，避免内存中的公共状态被私密会话复用，或反向泄露。
      _clearSourceSessionState();
      LogBuffer.clear();
      final previousDatabase = _database;
      final previousScopeDisposed = Completer<void>();
      _activeScopeDisposer = previousScopeDisposed;
      setState(() => _isSwitchingDatabase = true);

      // 不能再依赖固定等待两帧：阅读页 dispose 会结束阅读会话并异步写入
      // 统计。先由旧 AppDataScope 的 dispose 明确确认 Provider/页面已经卸载，
      // 再关闭对应 SQLite，避免退出隐私模式时旧 DAO 访问已关闭数据库。
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || revision != _switchRevision) return;
      final scopeDisposed = await _waitForScopeDisposal(previousScopeDisposed);
      if (!mounted || revision != _switchRevision) return;
      // 确保子页面的 dispose 与其中触发的阅读统计写入都已经完成。
      await WidgetsBinding.instance.endOfFrame;
      await _waitForPendingReadingSessions(previousDatabase);
      if (!mounted || revision != _switchRevision) return;
      if (scopeDisposed) {
        if (identical(_activeScopeDisposer, previousScopeDisposed)) {
          _activeScopeDisposer = null;
        }
        await _closeDatabaseSafely(previousDatabase);
      } else {
        LogHelper.warning('资料库界面释放超时，延后关闭旧资料库');
        unawaited(
          previousScopeDisposed.future.then(
            (_) => _closeDatabaseSafely(previousDatabase),
          ),
        );
      }
      if (!mounted || revision != _switchRevision) return;

      // 常规路径先关闭旧资料库，再创建目标资料库，避免 Drift 在同一进程中
      // 同时持有两个资料库实例而产生无意义的多实例告警。
      PathUtils.usePrivateStorage(usePrivateDatabase);
      final nextDatabase = usePrivateDatabase
          ? AppDatabase.atPath(PathUtils.privateDbPath)
          : AppDatabase();

      setState(() {
        _database = nextDatabase;
        _usingPrivateDatabase = usePrivateDatabase;
        _isSwitchingDatabase = false;
      });
      _scheduleCacheCleanup(nextDatabase);
    } catch (error, stackTrace) {
      LogHelper.error('切换隐私资料库失败', error: error, stackTrace: stackTrace);
      if (mounted && revision == _switchRevision) {
        setState(() => _isSwitchingDatabase = false);
      }
    }
  }

  Future<bool> _waitForScopeDisposal(Completer<void> scopeDisposed) async {
    try {
      await scopeDisposed.future.timeout(const Duration(seconds: 3));
      return true;
    } on TimeoutException {
      return false;
    }
  }

  Future<void> _waitForPendingReadingSessions(AppDatabase database) async {
    try {
      await ReadingSessionDao.waitForPendingWrites(
        database,
      ).timeout(const Duration(seconds: 3));
    } on TimeoutException {
      LogHelper.warning('等待旧资料库阅读统计写入超时');
    } catch (error, stackTrace) {
      LogHelper.warning('等待旧资料库阅读统计写入失败', error: error, stackTrace: stackTrace);
    }
  }

  Future<void> _closeDatabaseSafely(AppDatabase database) async {
    try {
      await database.close();
    } catch (error, stackTrace) {
      LogHelper.error('关闭旧资料库失败', error: error, stackTrace: stackTrace);
    }
  }

  void _clearSourceSessionState() {
    SourceArgsStore.replaceAll({});
    SourceInfoMapStore.replaceAll({});
    SourceLoginHeaderStore.replaceAll({});
    SourceVariableStore.replaceAll({});
    SourceCookieStore.replaceAll({});
    SourceCookieStore.clearPersistence();
  }

  void _scheduleCacheCleanup(AppDatabase database) {
    CacheDao(database).deleteExpiredCaches().catchError((error) {
      LogHelper.warning('清理过期缓存失败', error: error);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PrivacyModeProvider>.value(
      value: widget.privacyMode,
      child: _isSwitchingDatabase
          ? const _DatabaseSwitchingApp()
          : AppDataScope(
              key: ValueKey('database-private-$_usingPrivateDatabase'),
              database: _database,
              onDisposed: () {
                // 在移除旧 Provider 树后通知资料库切换流程；该回调不触发 UI
                // 更新，只用于保证旧数据库不会在页面 dispose 前被关闭。
                _activeScopeDisposer?.complete();
              },
            ),
    );
  }
}

class _DatabaseSwitchingApp extends StatelessWidget {
  const _DatabaseSwitchingApp();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: Center(child: CircularProgressIndicator())),
    );
  }
}

class AppDataScope extends StatefulWidget {
  const AppDataScope({required this.database, this.onDisposed, super.key});

  final AppDatabase database;
  final VoidCallback? onDisposed;

  @override
  State<AppDataScope> createState() => _AppDataScopeState();
}

class _AppDataScopeState extends State<AppDataScope> {
  @override
  void dispose() {
    widget.onDisposed?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AppDatabase>.value(value: widget.database),
        ChangeNotifierProvider(
          create: (_) => BookSourceProvider(widget.database),
        ),
        ChangeNotifierProvider(create: (_) => SearchProvider(widget.database)),
        ChangeNotifierProvider(create: (_) => ChapterProvider(widget.database)),
        ChangeNotifierProvider(
          create: (_) => BookDetailProvider(widget.database),
        ),
        ChangeNotifierProvider(
          create: (_) => BookshelfProvider(widget.database),
        ),
        ChangeNotifierProvider(
          create: (_) => ReplaceRuleProvider(widget.database),
        ),
        ChangeNotifierProvider(
          create: (_) => BookmarkProvider(widget.database),
        ),
        ChangeNotifierProvider(
          create: (_) => ReadingStatsProvider(widget.database),
        ),
        ChangeNotifierProvider(create: (_) => TtsProvider(widget.database)),
        ChangeNotifierProvider(create: (_) => ReadConfigProvider()..load()),
        ChangeNotifierProvider(create: (_) => RuleSubProvider(widget.database)),
        ChangeNotifierProvider(create: (_) => RssProvider(widget.database)),
        ChangeNotifierProvider(
          create: (_) => SubscriptionProvider(widget.database),
        ),
      ],
      child: const LegadoApp(),
    );
  }
}

class LegadoApp extends StatefulWidget {
  const LegadoApp({super.key});

  @override
  State<LegadoApp> createState() => _LegadoAppState();
}

class _LegadoAppState extends State<LegadoApp> {
  @override
  Widget build(BuildContext context) {
    return Consumer<ReadConfigProvider>(
      builder: (context, configProvider, _) {
        return MaterialApp(
          title: 'Legado 阅读',
          debugShowCheckedModeBanner: false,
          locale: const Locale('zh', 'CN'),
          supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          theme: AppTheme.light(profile: configProvider.appVisualProfile),
          darkTheme: AppTheme.dark(profile: configProvider.appVisualProfile),
          themeMode: configProvider.isNightMode
              ? ThemeMode.dark
              : ThemeMode.light,
          home: const MainPage(),
        );
      },
    );
  }
}

class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  int _currentIndex = 0;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchController = TextEditingController();

  late final List<Widget?> _pageCache = List<Widget?>.filled(4, null);

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPrivateMode = context.watch<PrivacyModeProvider>().isPrivateMode;

    return LayoutBuilder(
      builder: (context, constraints) {
        final useNavigationRail =
            constraints.maxWidth >= AppTheme.navigationRailBreakpoint;
        final layout = AppTheme.layoutOf(context);
        final extendNavigationRail =
            constraints.maxWidth >= AppTheme.extendedNavigationRailBreakpoint &&
            !layout.dense;
        final pages = IndexedStack(
          index: _currentIndex,
          children: _buildIndexedPages(
            useNavigationRail: useNavigationRail,
            isPrivateMode: isPrivateMode,
          ),
        );
        return Scaffold(
          key: _scaffoldKey,
          body: useNavigationRail
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _currentIndex,
                      extended: extendNavigationRail,
                      minExtendedWidth: layout.navigationWidth,
                      leading: _buildMainMenuLeading(
                        extended: extendNavigationRail,
                        layout: layout,
                      ),
                      onDestinationSelected: _selectMainPage,
                      destinations: const [
                        NavigationRailDestination(
                          icon: Icon(AppIcons.library),
                          label: Text('书架'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(AppIcons.discover),
                          label: Text('发现'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(AppIcons.sources),
                          label: Text('书源'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(AppIcons.subscriptions),
                          label: Text('订阅'),
                        ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: pages),
                  ],
                )
              : pages,
          bottomNavigationBar: useNavigationRail
              ? null
              : NavigationBar(
                  selectedIndex: _currentIndex,
                  onDestinationSelected: _selectMainPage,
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(AppIcons.library),
                      label: '书架',
                    ),
                    NavigationDestination(
                      icon: Icon(AppIcons.discover),
                      label: '发现',
                    ),
                    NavigationDestination(
                      icon: Icon(AppIcons.sources),
                      label: '书源',
                    ),
                    NavigationDestination(
                      icon: Icon(AppIcons.subscriptions),
                      label: '订阅',
                    ),
                  ],
                ),
          drawer: _buildDrawer(),
        );
      },
    );
  }

  Widget _buildMainMenuLeading({
    required bool extended,
    required AppLayoutTokens layout,
  }) {
    if (!extended) {
      return Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 6),
        child: IconButton(
          icon: const Icon(AppIcons.menu),
          tooltip: '主菜单',
          onPressed: _openMainMenu,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
      child: SizedBox(
        width: layout.navigationWidth - 16,
        height: 48,
        child: TextButton.icon(
          style: TextButton.styleFrom(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            foregroundColor: Theme.of(context).colorScheme.onSurface,
          ),
          onPressed: _openMainMenu,
          icon: const Icon(AppIcons.menu),
          label: const Text('主菜单'),
        ),
      ),
    );
  }

  Widget _buildBookshelfShell({
    required Widget child,
    required bool useNavigationRail,
    required bool isPrivateMode,
  }) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: useNavigationRail
            ? null
            : IconButton(
                icon: const Icon(AppIcons.menu),
                tooltip: '主菜单',
                onPressed: _openMainMenu,
              ),
        title: const Text('书架'),
        actions: _buildAppBarActions(isPrivateMode),
      ),
      body: Column(
        children: [
          _buildBookshelfSearchBar(),
          Expanded(child: child),
        ],
      ),
    );
  }

  Widget _buildBookshelfSearchBar() {
    final layout = AppTheme.layoutOf(context);
    return Padding(
      padding: const EdgeInsets.all(8),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: '搜索书架...',
          prefixIcon: const Icon(AppIcons.search),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(AppIcons.close),
                  tooltip: '清空搜索',
                  onPressed: () {
                    _searchController.clear();
                    context.read<BookshelfProvider>().setSearchKeyword('');
                    setState(() {});
                  },
                )
              : null,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(layout.controlRadius),
          ),
        ),
        onChanged: (value) {
          context.read<BookshelfProvider>().setSearchKeyword(value.trim());
          setState(() {});
        },
      ),
    );
  }

  Widget _buildMainSectionShell({
    required String title,
    required Widget child,
    required bool useNavigationRail,
    required bool isPrivateMode,
  }) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: useNavigationRail
            ? null
            : IconButton(
                icon: const Icon(AppIcons.menu),
                tooltip: '主菜单',
                onPressed: _openMainMenu,
              ),
        title: Text(title),
        actions: _buildAppBarActions(isPrivateMode),
      ),
      body: child,
    );
  }

  void _selectMainPage(int index) {
    setState(() => _currentIndex = index);
  }

  void _openMainMenu() {
    _scaffoldKey.currentState?.openDrawer();
  }

  List<Widget> _buildIndexedPages({
    required bool useNavigationRail,
    required bool isPrivateMode,
  }) {
    return List<Widget>.generate(4, (index) {
      final shouldBuild = index == _currentIndex || _pageCache[index] != null;
      final rawPage = shouldBuild
          ? _pageForIndex(index, showMainMenuButton: !useNavigationRail)
          : const SizedBox.shrink();
      final page = switch (index) {
        0 => _buildBookshelfShell(
          child: rawPage,
          useNavigationRail: useNavigationRail,
          isPrivateMode: isPrivateMode,
        ),
        1 => _buildMainSectionShell(
          title: '发现',
          child: rawPage,
          useNavigationRail: useNavigationRail,
          isPrivateMode: isPrivateMode,
        ),
        _ => rawPage,
      };
      return TickerMode(enabled: index == _currentIndex, child: page);
    });
  }

  Widget _pageForIndex(int index, {required bool showMainMenuButton}) {
    if (index == 2) {
      return BookSourcePage(
        key: const ValueKey('book-source-page'),
        onOpenMainMenu: _openMainMenu,
        showMainMenuButton: showMainMenuButton,
      );
    }
    if (index == 3) {
      return SubscriptionPage(
        key: const ValueKey('subscription-page'),
        onOpenMainMenu: _openMainMenu,
        showMainMenuButton: showMainMenuButton,
      );
    }

    final cached = _pageCache[index];
    if (cached != null) return cached;

    final page = switch (index) {
      0 => const BookshelfPage(),
      1 => const SearchPage(),
      _ => const BookshelfPage(),
    };
    _pageCache[index] = page;
    return page;
  }

  List<Widget> _buildAppBarActions(bool isPrivateMode) {
    final actions = <Widget>[
      if (isPrivateMode)
        IconButton(
          icon: const Icon(AppIcons.lock),
          tooltip: '退出隐私模式',
          onPressed: () => PrivacyModeDialog.show(context),
        ),
    ];
    switch (_currentIndex) {
      case 0: // 书架
        actions.add(
          IconButton(
            icon: const Icon(AppIcons.add),
            onPressed: () => _showImportDialog(),
            tooltip: '导入书籍',
          ),
        );
        break;
      case 1: // 搜索
      case 2: // 书源
      default:
        break;
    }
    return actions;
  }

  void _showImportDialog() {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Text(
                '导入书籍',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            ListTile(
              leading: const Icon(AppIcons.fileImport),
              title: const Text('导入文件（多选）'),
              subtitle: const Text('支持 TXT、EPUB 格式'),
              onTap: () {
                Navigator.pop(context);
                _importFiles();
              },
            ),
            ListTile(
              leading: const Icon(AppIcons.folderImport),
              title: const Text('导入文件夹'),
              subtitle: const Text('扫描文件夹内所有书籍文件'),
              onTap: () {
                Navigator.pop(context);
                _importFolder();
              },
            ),
            ListTile(
              leading: const Icon(AppIcons.webService),
              title: const Text('导入 Web Service 数据'),
              subtitle: const Text('书源、在线书籍和阅读进度'),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const WebServiceImportPage(),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  /// 多选文件导入
  Future<void> _importFiles() async {
    final provider = context.read<BookshelfProvider>();
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['txt', 'epub'],
        allowMultiple: true,
        dialogTitle: '选择书籍文件（可多选）',
      );

      if (result == null || result.files.isEmpty) return;

      final files = result.files
          .where((f) => f.path != null)
          .map((f) => File(f.path!))
          .toList();

      await _batchImport(provider, files);
    } catch (e) {
      LogHelper.error('多选导入异常', error: e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('导入异常: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  /// 导入文件夹
  Future<void> _importFolder() async {
    final provider = context.read<BookshelfProvider>();
    try {
      final directoryPath = await FilePicker.platform.getDirectoryPath(
        dialogTitle: '选择书籍文件夹',
      );

      if (directoryPath == null) return;

      // 扫描文件夹
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('正在扫描文件夹...'),
            duration: Duration(seconds: 1),
          ),
        );
      }

      final directory = Directory(directoryPath);
      final List<File> bookFiles = [];
      const supportedExtensions = {'.txt', '.epub'};

      await for (final entity in directory.list(recursive: true)) {
        if (entity is File) {
          final ext = entity.path.split('.').last.toLowerCase();
          if (supportedExtensions.contains('.$ext')) {
            bookFiles.add(entity);
          }
        }
      }

      if (bookFiles.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('文件夹中没有找到支持的书籍文件')));
        }
        return;
      }

      await _batchImport(provider, bookFiles);
    } catch (e) {
      LogHelper.error('文件夹导入异常', error: e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('导入异常: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  /// 批量导入（带进度提示）
  Future<void> _batchImport(
    BookshelfProvider provider,
    List<File> files,
  ) async {
    final total = files.length;

    // 显示进度对话框
    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('正在导入'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const LinearProgressIndicator(),
              const SizedBox(height: 16),
              Text('共 $total 个文件，请稍候...'),
            ],
          ),
        ),
      );
    }

    final (success, fail) = await provider.batchImportFiles(files);

    // 关闭进度对话框
    if (mounted && Navigator.canPop(context)) {
      Navigator.pop(context);
    }

    // 显示结果
    if (mounted) {
      final msg = fail > 0
          ? '导入完成: 成功 $success 本, 失败 $fail 本'
          : '导入完成: 成功 $success 本';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Widget _buildDrawer() {
    final privacyMode = context.watch<PrivacyModeProvider>();
    final colorScheme = Theme.of(context).colorScheme;
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            height: 112,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow,
              border: Border(
                bottom: BorderSide(color: colorScheme.outlineVariant),
              ),
            ),
            child: Row(
              children: [
                Icon(AppIcons.book, color: colorScheme.primary),
                const SizedBox(width: 12),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Legado 阅读',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Windows 桌面版',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          _buildDrawerSection(
            icon: AppIcons.dashboard,
            title: '主要',
            initiallyExpanded: true,
            children: [
              _buildDrawerTabItem(AppIcons.library, '书架', 0),
              _buildDrawerTabItem(AppIcons.discover, '发现', 1),
              _buildDrawerTabItem(AppIcons.sources, '书源', 2),
              _buildDrawerTabItem(AppIcons.subscriptions, '订阅', 3),
            ],
          ),
          _buildDrawerSection(
            icon: AppIcons.tools,
            title: '书源与规则',
            children: [
              _buildDrawerPageItem(
                AppIcons.changeSource,
                '批量换源',
                const BatchSourceChangePage(),
              ),
              _buildDrawerPageItem(
                AppIcons.manageGroups,
                '分组管理',
                const GroupManagementPage(),
              ),
              _buildDrawerPageItem(
                AppIcons.subscriptions,
                '书源订阅',
                const RuleSubPage(),
              ),
              _buildDrawerPageItem(
                AppIcons.replaceRules,
                '替换规则',
                const ReplaceRulePage(),
              ),
              _buildDrawerPageItem(
                AppIcons.chapterRules,
                '章节规则',
                const TxtTocRuleSettingsPage(),
              ),
            ],
          ),
          _buildDrawerSection(
            icon: AppIcons.readingTools,
            title: '阅读工具',
            children: [
              _buildDrawerPageItem(
                AppIcons.rssReader,
                'RSS 阅读',
                const RssPage(),
              ),
              _buildDrawerPageItem(
                AppIcons.readingStats,
                '阅读统计',
                const ReadingStatsPage(),
              ),
              _buildDrawerPageItem(
                AppIcons.tts,
                'TTS 书源',
                const TtsEnginePage(),
              ),
            ],
          ),
          _buildDrawerSection(
            icon: AppIcons.settings,
            title: '系统',
            children: [
              ListTile(
                leading: Icon(
                  privacyMode.isPrivateMode ? AppIcons.unlock : AppIcons.lock,
                ),
                title: Text(privacyMode.isPrivateMode ? '退出隐私模式' : '隐私模式'),
                subtitle: Text(privacyMode.isPrivateMode ? '已开启' : '未开启'),
                onTap: () {
                  Navigator.pop(context);
                  PrivacyModeDialog.show(context);
                },
              ),
              _buildDrawerPageItem(
                AppIcons.settings,
                '设置',
                const SettingsPage(),
              ),
              _buildDrawerPageItem(
                AppIcons.logs,
                '日志查看',
                const LogViewerPage(),
              ),
              ListTile(
                leading: const Icon(AppIcons.info),
                title: const Text('关于'),
                onTap: () {
                  Navigator.pop(context);
                  _showAboutDialog();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerSection({
    required IconData icon,
    required String title,
    required List<Widget> children,
    bool initiallyExpanded = false,
  }) {
    return ExpansionTile(
      leading: Icon(icon),
      title: Text(title),
      initiallyExpanded: initiallyExpanded,
      childrenPadding: const EdgeInsets.only(left: 8, bottom: 4),
      children: children,
    );
  }

  Widget _buildDrawerTabItem(IconData icon, String title, int index) {
    final colorScheme = Theme.of(context).colorScheme;
    final isSelected = _currentIndex == index;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        selected: isSelected,
        selectedTileColor: colorScheme.secondaryContainer,
        selectedColor: colorScheme.onSecondaryContainer,
        shape: const StadiumBorder(),
        onTap: () {
          setState(() => _currentIndex = index);
          Navigator.pop(context);
        },
      ),
    );
  }

  Widget _buildDrawerPageItem(IconData icon, String title, Widget page) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      onTap: () {
        Navigator.pop(context);
        Navigator.push(context, MaterialPageRoute(builder: (_) => page));
      },
    );
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('关于 Legado'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Legado 阅读 Windows 桌面版'),
            SizedBox(height: 8),
            Text('版本: ${AppVersion.displayVersion}'),
            SizedBox(height: 8),
            Text('基于 Flutter 构建'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }
}
