import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config/app_constants.dart';
import 'config/app_version.dart';
import 'data/database/app_database.dart';
import 'data/dao/cache_dao.dart';
import 'model/temp_progress_manager.dart';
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
import 'ui/bookshelf/desktop_book_drop.dart';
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
import 'ui/theme/native_window_theme.dart';
import 'ui/theme/liquid_backdrop.dart';
import 'ui/theme/liquid_study_backdrop.dart';
import 'ui/theme/optical_chrome.dart';
import 'ui/theme/optical_business.dart';
import 'ui/theme/moon_chrome.dart';
import 'ui/theme/moon_window_chrome.dart';
import 'ui/theme/moon_shelf_search.dart';
import 'ui/theme/moon_theme.dart';
import 'ui/theme/app_background.dart';
import 'ui/main_menu/moon_main_menu.dart';
import 'utils/logger.dart';
import 'utils/close_diagnostics.dart';
import 'utils/window_utils.dart';
import 'utils/path_utils.dart';
import 'utils/source_args_store.dart';
import 'utils/source_cookie_store.dart';
import 'utils/source_info_map_store.dart';
import 'utils/source_login_header_store.dart';
import 'utils/source_variable_store.dart';

/// 应用级 ScaffoldMessenger。
///
/// 资料库切换失败时，页面树可能正处在「切库中 → 恢复」的重建过程中，这时
/// 用页面级 context 取 ScaffoldMessenger 可能拿不到，提示会丢失。放在
/// MaterialApp 上保证提示一定显示在用户面前。
final GlobalKey<ScaffoldMessengerState> _appScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

/// 只取异常的类型与简短描述用于界面提示；不写入密码、哈希或盐。
String _describeError(Object error) {
  final text = error.toString();
  return text.length > 160 ? '${text.substring(0, 160)}…' : text;
}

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

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final startupWatch = Stopwatch()..start();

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
    LogHelper.error(
      '[FlutterError] $errorStr',
      error: details.exception,
      stackTrace: details.stack,
    );
    // 其他错误正常上报
    FlutterError.presentError(details);
  };

  // 捕获异步错误
  ui.PlatformDispatcher.instance.onError = (error, stack) {
    final errorStr = error.toString();
    if (errorStr.contains('RenderBox was not laid out') ||
        errorStr.contains('_debugDuringDeviceUpdate')) {
      LogHelper.warning('Ignored async layout error');
      return true;
    }
    LogHelper.error(
      '[UncaughtAsync] $errorStr',
      error: error,
      stackTrace: stack,
    );
    return true;
  };

  _preloadSqlite();

  // 隐私模式会同时持有公共库和私密库两个 AppDatabase 实例，drift 在 debug
  // 构建下会为此打出「created the database class multiple times」警告并附一整
  // 段栈。它只按 runtimeType 计数，不比对 QueryExecutor —— 而这两个实例指向
  // 不同文件（PathUtils.dbPath 与 privateDbPath），executor 各自独立，不存在
  // 警告里说的那种竞争。切换模式时也不能关掉旧库（见 PrivacySessionRoot
  // ._switchDatabase 的注释），所以两个实例必然并存，警告每次切换都会重复。
  //
  // 抑制它的代价：若以后真的对同一个文件开了两个实例，drift 不会再提醒。
  // 判断依据是路径来自 PathUtils 的两个常量 getter，不随运行状态变化。
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  // 初始化路径
  PathUtils.init();
  await PathUtils.ensureDirectories();

  // 初始化日志配置
  await LogConfig.init();
  await CloseDiagnostics.initialize();

  // 首帧前预读外观快照，避免持久化了非默认外观（如 Liquid）时按默认
  // 外壳渲染一帧再跳变；等待页与切库后的新 Provider 作用域共用该快照。
  await ReadConfigProvider.preloadAppearance();
  if (WindowUtils.isDesktop()) {
    await WindowUtils.initWindow(
      customTitleBar:
          ReadConfigProvider.preloadedProfile == AppVisualProfile.moonHiddenSea,
    );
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
    this.databaseFactoryForTesting,
    this.progressFactoryForTesting,
    this.dataScopeBuilderForTesting,
    super.key,
  });

  final PrivacyModeProvider privacyMode;
  final Stopwatch startupWatch;
  // 测试替身只替换文件/数据库和页面展示，仍执行真实切换流程。
  final AppDatabase Function(bool isPrivate)? databaseFactoryForTesting;
  final TempProgressManager Function(bool isPrivate)? progressFactoryForTesting;
  final Widget Function(AppDatabase, TempProgressManager)?
  dataScopeBuilderForTesting;

  @override
  State<PrivacySessionRoot> createState() => _PrivacySessionRootState();
}

class _PrivacySessionRootState extends State<PrivacySessionRoot> {
  late AppDatabase _database;
  late TtsProvider _ttsProvider;
  late TempProgressManager _tempProgress;
  AppDatabase? _publicDatabase;
  AppDatabase? _privateDatabase;
  bool _usingPrivateDatabase = false;
  bool _isSwitchingDatabase = true;
  bool _progressReady = false;
  Object? _switchError;
  int _switchRevision = 0;

  @override
  void initState() {
    super.initState();
    // 每次进程启动都固定从公共资料库开始。
    PathUtils.usePrivateStorage(false);
    _tempProgress = _progressForScope(false);
    _publicDatabase =
        widget.databaseFactoryForTesting?.call(false) ?? AppDatabase();
    _database = _publicDatabase!;
    _ttsProvider = TtsProvider(_database);
    widget.privacyMode.addListener(_handlePrivacyModeChanged);
    unawaited(_switchDatabase(false, _switchRevision));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      LogHelper.info(
        '[Startup] firstFrameMs=${widget.startupWatch.elapsedMilliseconds}',
      );
    });
  }

  @override
  void dispose() {
    CloseDiagnostics.event('root_dispose', phase: 'begin');
    CloseDiagnostics.disposeHeartbeat();
    widget.privacyMode.removeListener(_handlePrivacyModeChanged);
    _ttsProvider.dispose();
    final databases = <AppDatabase>{?_publicDatabase, ?_privateDatabase};
    for (final database in databases) {
      unawaited(_closeDatabaseSafely(database));
    }
    super.dispose();
  }

  void _handlePrivacyModeChanged() {
    final targetPrivate = widget.privacyMode.isPrivateMode;
    if (targetPrivate == _usingPrivateDatabase && !_isSwitchingDatabase) return;
    final revision = ++_switchRevision;
    unawaited(_switchDatabase(targetPrivate, revision));
  }

  TempProgressManager _progressForScope(bool isPrivate) =>
      widget.progressFactoryForTesting?.call(isPrivate) ??
      TempProgressManager(isPrivate: isPrivate);

  Future<void> _switchDatabase(bool usePrivateDatabase, int revision) async {
    try {
      // 首次异步等待前标记切换，确保目录准备期间的反向请求也递增代次。
      setState(() {
        _isSwitchingDatabase = true;
        _switchError = null;
      });
      if (usePrivateDatabase) {
        await PathUtils.ensurePrivateDirectories();
      }
      if (!mounted || revision != _switchRevision) return;

      // 静态书源状态可能保存 Cookie、变量或登录 Header，必须在资料库切换前
      // 清空，避免内存中的公共状态被私密会话复用，或反向泄露。
      _clearSourceSessionState();
      LogBuffer.clear();

      // 先让旧的页面树进入卸载流程。资料库不在模式切换时关闭：阅读页、
      // WebView 和平台插件可能仍有延迟回调，关闭旧 SQLite 会导致这些回调
      // 访问失效连接并使 Windows 进程退出。
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || revision != _switchRevision) return;

      // 内存和保存路径固定属于各自实例。旧页面晚到的回调仍保存旧实例，
      // 不需要清空旧状态；目标加载完成且代次有效后才一起提交全局作用域。
      await _tempProgress.persistNow();
      if (!mounted || revision != _switchRevision) return;
      final nextDatabase = usePrivateDatabase
          ? (_privateDatabase ??=
                widget.databaseFactoryForTesting?.call(true) ??
                AppDatabase.atPath(PathUtils.privateDbPath))
          : (_publicDatabase ??= AppDatabase());
      if (usePrivateDatabase) {
        // AppDatabase 走 LazyDatabase，构造时不碰磁盘；不在这里探一次，损坏或
        // 不可写的私密库会“切换成功”，直到书架第一次查询才静默失败。
        await nextDatabase.customSelect('SELECT 1').get();
      }
      if (!mounted || revision != _switchRevision) return;

      final nextProgress = _progressForScope(usePrivateDatabase);
      await CloseDiagnostics.observe(
        _progressReady ? 'scope_temp_load' : 'startup_temp_load',
        nextProgress.ensureLoaded(),
      );
      if (!mounted || revision != _switchRevision) return;

      PathUtils.usePrivateStorage(usePrivateDatabase);
      setState(() {
        _database = nextDatabase;
        _tempProgress = nextProgress;
        _progressReady = true;
        _usingPrivateDatabase = usePrivateDatabase;
        _isSwitchingDatabase = false;
      });
      _scheduleCacheCleanup(nextDatabase);
      LogHelper.info('隐私资料库已切换: ${usePrivateDatabase ? 'private' : 'public'}');
    } catch (error, stackTrace) {
      LogHelper.error('切换隐私资料库失败', error: error, stackTrace: stackTrace);
      if (!mounted || revision != _switchRevision) return;
      // 没有提交过目标作用域，无需回写路径或清空进度。已锁定时不得
      // 重新展示旧私密页面；启动读取失败也保持阻挡，明确提示重试。
      final mustBlock =
          !_progressReady ||
          (_usingPrivateDatabase && !widget.privacyMode.isPrivateMode);
      setState(() {
        _isSwitchingDatabase = mustBlock;
        _switchError = error;
      });
      if (usePrivateDatabase &&
          !_usingPrivateDatabase &&
          widget.privacyMode.isPrivateMode) {
        // 私密库没打开成功，provider 不能停在“已解锁”，否则界面会显示已开启
        // 隐私模式、书架上却是公共数据。
        widget.privacyMode.lock();
      }
      // 提示推到下一帧：此刻页面树刚脱离「切库中」，ScaffoldMessenger 才挂载。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _appScaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(content: Text('切换资料库失败，原进度已保留：${_describeError(error)}')),
        );
      });
    }
  }

  Future<void> _closeDatabaseSafely(AppDatabase database) async {
    final span = CloseDiagnostics.start(
      'database_close',
      fields: {
        'connectionId': identical(database, _publicDatabase)
            ? 'public'
            : 'private',
        'shutdownAwaited': false,
      },
    );
    try {
      await database.close();
      span.finish(result: 'success');
    } catch (error, stackTrace) {
      span.finish(
        result: 'failed',
        fields: {'errorType': error.runtimeType.toString()},
      );
      LogHelper.error('关闭资料库失败', error: error, stackTrace: stackTrace);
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
    final dao = CacheDao(database);
    CloseDiagnostics.observe(
      'startup_expired_cache_cleanup',
      dao.deleteExpiredCaches(),
    ).catchError((error) {
      LogHelper.warning('清理过期缓存失败', error: error);
    });
    // 临时书（未入架）缓存按保留天数自动清理；保留天数 0 = 永不清理。
    // 在架书籍的缓存不受影响（判定与删除在单条 DELETE 内原子完成）。
    unawaited(() async {
      final span = CloseDiagnostics.start('startup_unshelved_cache_cleanup');
      try {
        final prefs = await SharedPreferences.getInstance();
        final days =
            prefs.getInt(CacheDao.retentionDaysPrefKey) ??
            CacheDao.defaultUnshelvedRetentionDays;
        final deleted = await dao.deleteUnshelvedBookCaches(days);
        if (deleted > 0) {
          LogHelper.info('[Startup] 已清理未入架书籍缓存 $deleted 条');
        }
      } catch (error) {
        LogHelper.warning('清理未入架缓存失败', error: error);
        span.finish(
          result: 'failed',
          fields: {'errorType': error.runtimeType.toString()},
        );
      } finally {
        span.finish();
      }
    }());
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PrivacyModeProvider>.value(
      value: widget.privacyMode,
      child: ChangeNotifierProvider<TtsProvider>.value(
        value: _ttsProvider,
        child: _isSwitchingDatabase
            ? _DatabaseSwitchingApp(
                error: _switchError,
                onRetry: _handlePrivacyModeChanged,
              )
            : widget.dataScopeBuilderForTesting?.call(
                    _database,
                    _tempProgress,
                  ) ??
                  AppDataScope(
                    key: ValueKey('database-private-$_usingPrivateDatabase'),
                    database: _database,
                    tempProgress: _tempProgress,
                  ),
      ),
    );
  }
}

class _DatabaseSwitchingApp extends StatelessWidget {
  const _DatabaseSwitchingApp({this.error, this.onRetry});
  final Object? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    // 该等待页没有 ReadConfigProvider 作用域，用启动预载的外观快照渲染，
    // 避免切库/失败界面突然回到默认外观；未预载时回退静水书房。
    final profile =
        ReadConfigProvider.preloadedProfile ?? AppTheme.defaultProfile;
    return NativeWindowTheme(
      profile: profile,
      dark: ReadConfigProvider.preloadedIsAppDarkMode ?? false,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(profile: profile),
        darkTheme: AppTheme.dark(profile: profile),
        themeMode: (ReadConfigProvider.preloadedIsAppDarkMode ?? false)
            ? ThemeMode.dark
            : ThemeMode.light,
        builder: (context, child) => MoonWindowChrome(
          enabled: profile == AppVisualProfile.moonHiddenSea,
          child: child ?? const SizedBox.shrink(),
        ),
        home: Scaffold(
          body: Center(
            child: error == null
                ? const CircularProgressIndicator()
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('临时进度或资料库读取/保存失败，原进度已保留'),
                      TextButton(onPressed: onRetry, child: const Text('重试')),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class AppDataScope extends StatelessWidget {
  const AppDataScope({required this.database, this.tempProgress, super.key});

  final AppDatabase database;
  final TempProgressManager? tempProgress;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AppDatabase>.value(value: database),
        ChangeNotifierProvider(create: (_) => BookSourceProvider(database)),
        ChangeNotifierProvider(create: (_) => SearchProvider(database)),
        ChangeNotifierProvider(create: (_) => ChapterProvider(database)),
        ChangeNotifierProvider(create: (_) => BookDetailProvider(database)),
        ChangeNotifierProvider(
          create: (_) =>
              BookshelfProvider(database, tempProgress: tempProgress),
        ),
        ChangeNotifierProvider(create: (_) => ReplaceRuleProvider(database)),
        ChangeNotifierProvider(create: (_) => BookmarkProvider(database)),
        ChangeNotifierProvider(create: (_) => ReadingStatsProvider(database)),
        ChangeNotifierProvider(create: (_) => ReadConfigProvider()..load()),
        ChangeNotifierProvider(create: (_) => RuleSubProvider(database)),
        ChangeNotifierProvider(create: (_) => RssProvider(database)),
        ChangeNotifierProvider(create: (_) => SubscriptionProvider(database)),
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
  final _moonSearch = MoonShelfSearchState();
  bool _rootOnTop = true;
  bool _shelfSelected = true;
  late final _captionObserver = MoonCaptionRouteObserver((visible) {
    if (mounted && _rootOnTop != visible) setState(() => _rootOnTop = visible);
  });

  @override
  void dispose() {
    _moonSearch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ReadConfigProvider>(
      builder: (context, configProvider, _) {
        return NativeWindowTheme(
          profile: configProvider.appVisualProfile,
          dark: configProvider.isAppDarkMode,
          child: DesktopBookDrop(
            importFiles: context.read<BookshelfProvider>().batchImportFiles,
            isImporting: () => context.read<BookshelfProvider>().isImporting,
            onMessage: (message) => _appScaffoldMessengerKey.currentState
                ?.showSnackBar(SnackBar(content: Text(message))),
            child: MaterialApp(
              title: 'Legado 阅读',
              debugShowCheckedModeBanner: false,
              scaffoldMessengerKey: _appScaffoldMessengerKey,
              navigatorObservers: [_captionObserver],
              locale: const Locale('zh', 'CN'),
              supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
              ],
              theme: AppTheme.light(profile: configProvider.appVisualProfile),
              darkTheme: AppTheme.dark(
                profile: configProvider.appVisualProfile,
              ),
              themeMode: configProvider.isAppDarkMode
                  ? ThemeMode.dark
                  : ThemeMode.light,
              builder: (context, child) => MoonSceneScope(
                panelOpacity: configProvider.uiAppearance.panelOpacity,
                needsTextBacking:
                    configProvider.appBackground.userImagePath != null ||
                    configProvider.appBackground.dim < 0,
                child: MoonWindowChrome(
                  enabled:
                      configProvider.appVisualProfile ==
                      AppVisualProfile.moonHiddenSea,
                  shelfSearch: _moonSearch,
                  showShelfSearch: _rootOnTop && _shelfSelected,
                  backdropBuilder: (content) =>
                      AppThemeBackdrop(child: content),
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
              home: MainPage(
                onPageSelected: (index) {
                  if (_shelfSelected != (index == 0)) {
                    setState(() => _shelfSelected = index == 0);
                  }
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

class MainPage extends StatefulWidget {
  const MainPage({super.key, this.onPageSelected});
  final ValueChanged<int>? onPageSelected;

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  int _currentIndex = 0;
  final _indexedPagesKey = GlobalKey();
  final _bookshelfKey = GlobalKey();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _ownSearchController = TextEditingController();
  TextEditingController get _searchController =>
      MoonShelfSearchScope.maybeOf(context)?.search.controller ??
      _ownSearchController;

  late final List<Widget?> _pageCache = List<Widget?>.filled(4, null);

  /// 已经访问过的主页面下标。IndexedStack 只要继续为该下标产出真实页面，
  /// 对应的 Element 与 State 就不会被卸载，切回来时不必重新 initState、
  /// 重新查库、重新布局列表。书源页与订阅页每次构建都要带上随窗口宽度变化的
  /// showMainMenuButton，不能像书架页那样缓存 Widget 实例，所以用这里的访问
  /// 记录代替 _pageCache 判断存活。
  final Set<int> _visitedPages = <int>{0};

  bool? _cachedShowMainMenuButton;
  bool _moonMainMenuOpen = false;
  final _moonMainMenuFocus = FocusNode(debugLabel: 'moon-main-menu');

  @override
  void dispose() {
    _moonMainMenuFocus.dispose();
    _ownSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPrivateMode = context.watch<PrivacyModeProvider>().isPrivateMode;
    // Liquid 外观：外壳接入静态水雾背景，外壳底色让位为透明；
    // 其他外观保持原有不透明画布。
    final isLiquid = context.select<ReadConfigProvider, bool>(
      (config) => config.appVisualProfile == AppVisualProfile.liquid,
    );

    final isOptical = Theme.of(context).extension<LiquidStudyColors>() != null;
    final isMoon = MoonThemeTokens.maybeOf(context) != null;
    return LayoutBuilder(
      builder: (context, constraints) {
        final useNavigationRail =
            isMoon ||
            isOptical ||
            constraints.maxWidth >= AppTheme.navigationRailBreakpoint;
        final layout = AppTheme.layoutOf(context);
        final extendNavigationRail =
            constraints.maxWidth >= AppTheme.extendedNavigationRailBreakpoint &&
            !layout.dense;
        final pages = IndexedStack(
          key: _indexedPagesKey,
          index: _currentIndex,
          children: _buildIndexedPages(
            useNavigationRail: useNavigationRail,
            isPrivateMode: isPrivateMode,
          ),
        );
        final mainBody = isMoon
            ? CallbackShortcuts(
                bindings: _moonMainMenuOpen
                    ? <ShortcutActivator, VoidCallback>{
                        const SingleActivator(LogicalKeyboardKey.escape):
                            _closeMoonMainMenu,
                      }
                    : const <ShortcutActivator, VoidCallback>{},
                child: MoonFrame(
                  selectedIndex: _currentIndex,
                  onSelected: _selectMainPage,
                  onOpenMenu: _openMainMenu,
                  onSettings: _openMoonSettings,
                  onStats: () => Navigator.of(
                    context,
                  ).push(ReadingStatsPage.buildRoute(context)),
                  onImport: _showImportDialog,
                  privateMode: isPrivateMode,
                  mainMenu: _moonMainMenuOpen
                      ? TapRegion(
                          onTapOutside: (_) => _closeMoonMainMenu(),
                          child: Focus(
                            focusNode: _moonMainMenuFocus,
                            child: MoonMainMenu(
                              privateMode: isPrivateMode,
                              onAction: _handleMoonMainMenuAction,
                            ),
                          ),
                        )
                      : null,
                  child: pages,
                ),
              )
            : isOptical
            ? OpticalFrame(
                navigation: OpticalNavigation(
                  compact: constraints.maxWidth < 1100,
                  selectedIndex: _currentIndex,
                  onDestinationSelected: _selectMainPage,
                  onOpenMenu: _openMainMenu,
                  onImport: _showImportDialog,
                  footerLabel: isPrivateMode ? '主菜单 · 隐私模式' : '主菜单',
                ),
                child: pages,
              )
            : useNavigationRail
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
            : pages;
        return CustomPaint(
          painter: isOptical
              ? LiquidStudyBackdropPainter(LiquidStudyColors.of(context))
              : isLiquid
              ? LiquidBackdropPainter(Theme.of(context).brightness)
              : null,
          child: Scaffold(
            backgroundColor: isLiquid || isOptical || isMoon
                ? Colors.transparent
                : null,
            key: _scaffoldKey,
            body: mainBody,
            bottomNavigationBar: useNavigationRail
                ? null
                : NavigationBar(
                    selectedIndex: _currentIndex,
                    onDestinationSelected: _selectMainPage,
                    // 标签常驻显示，悬停不再叠加黑色 Tooltip 遮挡书架内容。
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(AppIcons.library),
                        label: '书架',
                        tooltip: '',
                      ),
                      NavigationDestination(
                        icon: Icon(AppIcons.discover),
                        label: '发现',
                        tooltip: '',
                      ),
                      NavigationDestination(
                        icon: Icon(AppIcons.sources),
                        label: '书源',
                        tooltip: '',
                      ),
                      NavigationDestination(
                        icon: Icon(AppIcons.subscriptions),
                        label: '订阅',
                        tooltip: '',
                      ),
                    ],
                  ),
            // 抽屉抽成独立 Widget：Scaffold 关着抽屉时不会挂载它的 Element，
            // 但只要 build 方法里现场拼装，那 20 多个 ListTile 的 Widget 对象
            // 每次 MainPage 重建（搜索框输入、隐私模式通知、切页）都要重新分配。
            drawer: isMoon
                ? null
                : _MainDrawer(
                    currentIndex: _currentIndex,
                    onSelectPage: _selectMainPage,
                    onShowAbout: _showAboutDialog,
                    onOpenPrivacyMode: _openPrivacyMode,
                  ),
          ),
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
    if (MoonThemeTokens.maybeOf(context) != null) return child;
    if (Theme.of(context).extension<LiquidStudyColors>() != null) return child;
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
    final theme = Theme.of(context);
    // Liquid 外观下搜索框为「水凹」玻璃井：冷色半透明底 + 顶内影 + 底受光唇；
    // 尺寸、位置与输入行为不变。其他外观走主题默认 InputDecoration。
    final liquid = theme.extension<AppLiquidTokens>();
    final wellRadius = BorderRadius.circular(layout.controlRadius);
    Widget field = TextField(
      controller: _searchController,
      decoration: InputDecoration(
        hintText: '搜索书架...',
        hintStyle: liquid == null
            ? null
            : theme.textTheme.bodyMedium?.copyWith(color: liquid.searchHint),
        prefixIcon: liquid == null
            ? const Icon(AppIcons.search)
            : Icon(AppIcons.search, color: theme.colorScheme.primary),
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
        filled: liquid == null ? null : true,
        fillColor: liquid?.searchWellFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(layout.controlRadius),
        ),
        enabledBorder: liquid == null
            ? null
            : OutlineInputBorder(
                borderRadius: wellRadius,
                borderSide: BorderSide(color: liquid.searchWellBorder),
              ),
        focusedBorder: liquid == null
            ? null
            : OutlineInputBorder(
                borderRadius: wellRadius,
                borderSide: BorderSide(
                  color: theme.colorScheme.primary,
                  width: 2,
                ),
              ),
      ),
      onChanged: (value) {
        context.read<BookshelfProvider>().setSearchKeyword(value.trim());
        setState(() {});
      },
    );
    if (liquid != null) {
      // 顶内影 + 底受光唇：按输入框圆角裁剪，避免方角渗色；不拦截指针。
      field = Stack(
        children: [
          field,
          Positioned.fill(
            child: IgnorePointer(
              child: ClipRRect(
                borderRadius: wellRadius,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0, .22],
                      colors: [
                        liquid.searchWellInnerShadow,
                        liquid.searchWellInnerShadow.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 1,
            left: 1,
            right: 1,
            child: IgnorePointer(
              child: ClipRRect(
                borderRadius: wellRadius,
                child: Container(height: 1, color: liquid.searchWellLip),
              ),
            ),
          ),
        ],
      );
    }
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: layout.pagePadding,
        vertical: 8,
      ),
      child: field,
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
    if (index == _currentIndex) return;
    widget.onPageSelected?.call(index);
    setState(() {
      _currentIndex = index;
      _visitedPages.add(index);
    });
  }

  void _openMoonSettings() {
    Navigator.of(context).push(
      buildMoonPageRoute<void>(
        context,
        builder: (routeContext) {
          const settings = SettingsPage();
          if (MoonThemeTokens.maybeOf(routeContext) == null) return settings;

          return MoonFrame(
            selectedIndex: _currentIndex,
            settingsSelected: true,
            onSelected: (index) {
              Navigator.of(routeContext).pop();
              _selectMainPage(index);
            },
            onOpenMenu: () {
              Navigator.of(routeContext).pop();
              _openMainMenu();
            },
            onSettings: _openMoonSettings,
            onStats: () => Navigator.of(
              routeContext,
            ).push(ReadingStatsPage.buildRoute(routeContext)),
            onImport: _showImportDialog,
            privateMode: routeContext
                .watch<PrivacyModeProvider>()
                .isPrivateMode,
            child: settings,
          );
        },
      ),
    );
  }

  void _openMainMenu() {
    if (MoonThemeTokens.maybeOf(context) != null) {
      if (!_moonMainMenuOpen) {
        setState(() => _moonMainMenuOpen = true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _moonMainMenuOpen) _moonMainMenuFocus.requestFocus();
        });
      }
      return;
    }
    _scaffoldKey.currentState?.openDrawer();
  }

  void _closeMoonMainMenu() {
    if (_moonMainMenuOpen && mounted) {
      setState(() => _moonMainMenuOpen = false);
    }
  }

  void _handleMoonMainMenuAction(MoonMainMenuAction action) {
    _closeMoonMainMenu();
    final Widget? page = switch (action) {
      MoonMainMenuAction.batchSourceChange => const BatchSourceChangePage(),
      MoonMainMenuAction.groupManagement => const GroupManagementPage(),
      MoonMainMenuAction.sourceSubscriptions => const RuleSubPage(),
      MoonMainMenuAction.replaceRules => const ReplaceRulePage(),
      MoonMainMenuAction.chapterRules => const TxtTocRuleSettingsPage(),
      MoonMainMenuAction.rssReader => const RssPage(),
      MoonMainMenuAction.ttsEngine => const TtsEnginePage(),
      MoonMainMenuAction.logs => const LogViewerPage(),
      MoonMainMenuAction.privacyMode || MoonMainMenuAction.about => null,
    };
    switch (action) {
      case MoonMainMenuAction.privacyMode:
        _openPrivacyMode();
        return;
      case MoonMainMenuAction.about:
        _showAboutDialog();
        return;
      default:
        Navigator.of(
          context,
        ).push(buildMoonPageRoute<void>(context, builder: (_) => page!));
    }
  }

  /// 从主菜单进入隐私模式。
  ///
  /// 抽屉是独立路由，关闭后 `_MainDrawer` 的 Element 会被卸载，它的
  /// BuildContext 随之失效。而解锁流程要在对话框里等用户输入密码之后才继续，
  /// 必须用页面级（State 的）context，否则密码校验与资料库切换都不会执行。
  void _openPrivacyMode() {
    if (MoonThemeTokens.maybeOf(context) != null) {
      _closeMoonMainMenu();
    } else {
      Navigator.pop(context);
    }
    PrivacyModeDialog.show(context);
  }

  List<Widget> _buildIndexedPages({
    required bool useNavigationRail,
    required bool isPrivateMode,
  }) {
    return List<Widget>.generate(4, (index) {
      final shouldBuild = _visitedPages.contains(index);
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
      return TickerMode(
        enabled: index == _currentIndex,
        child: index == 0 ? page : OpticalBusinessPage(child: page),
      );
    });
  }

  Widget _pageForIndex(int index, {required bool showMainMenuButton}) {
    // 缓存的是 Widget 实例本身，不只是为了省一次构造。IndexedStack 的孩子如果
    // 拿到与上一帧相同的实例，Flutter 会直接跳过整棵子树的重建；每次现场 new
    // 一个则会让书源页、订阅页在 MainPage 的任何一次 setState（搜索框输入、
    // 切页、隐私模式通知）里全量重建。
    // showMainMenuButton 只随窗口跨越导航断点变化。只有书源页和订阅页读它，
    // 所以换值时只丢这两个，书架页和发现页的 State 不受影响。
    if (showMainMenuButton != _cachedShowMainMenuButton) {
      _cachedShowMainMenuButton = showMainMenuButton;
      _pageCache[2] = null;
      _pageCache[3] = null;
    }

    final cached = _pageCache[index];
    if (cached != null) return cached;

    final page = switch (index) {
      1 => const SearchPage(),
      2 => BookSourcePage(
        key: const ValueKey('book-source-page'),
        onOpenMainMenu: _openMainMenu,
        showMainMenuButton: showMainMenuButton,
      ),
      3 => SubscriptionPage(
        key: const ValueKey('subscription-page'),
        onOpenMainMenu: _openMainMenu,
        showMainMenuButton: showMainMenuButton,
      ),
      _ => BookshelfPage(
        key: _bookshelfKey,
        searchController: _searchController,
      ),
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
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['txt', 'epub'],
        dialogTitle: '选择书籍文件（可多选）',
      );

      if (picked.isEmpty) return;

      final files = picked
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
      final directoryPath = await FilePicker.getDirectoryPath(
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

/// 主菜单抽屉。
///
/// 独立成类而不是 `_MainPageState` 的一个 build 方法，是为了让它的重建条件
/// 只有「当前页下标」和「隐私模式」，而不是 MainPage 的任何一次 setState。
class _MainDrawer extends StatelessWidget {
  const _MainDrawer({
    required this.currentIndex,
    required this.onSelectPage,
    required this.onShowAbout,
    required this.onOpenPrivacyMode,
  });

  final int currentIndex;
  final ValueChanged<int> onSelectPage;
  final VoidCallback onShowAbout;

  /// 隐私模式入口。不能在这里直接 `PrivacyModeDialog.show(context)`：抽屉关闭
  /// 后本 Widget 的 context 会失效，对话框返回时 `context.mounted` 已是 false，
  /// 解锁流程会被直接中断（见 `_openPrivacyMode`）。
  final VoidCallback onOpenPrivacyMode;

  @override
  Widget build(BuildContext context) {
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
          if (MoonThemeTokens.maybeOf(context) == null)
            _buildDrawerSection(
              icon: AppIcons.dashboard,
              title: '主要',
              initiallyExpanded: true,
              children: [
                _buildDrawerTabItem(context, AppIcons.library, '书架', 0),
                _buildDrawerTabItem(context, AppIcons.discover, '发现', 1),
                _buildDrawerTabItem(context, AppIcons.sources, '书源', 2),
                _buildDrawerTabItem(context, AppIcons.subscriptions, '订阅', 3),
              ],
            ),
          _buildDrawerSection(
            icon: AppIcons.tools,
            title: '书源与规则',
            children: [
              _buildDrawerPageItem(
                context,
                AppIcons.changeSource,
                '批量换源',
                const BatchSourceChangePage(),
              ),
              _buildDrawerPageItem(
                context,
                AppIcons.manageGroups,
                '分组管理',
                const GroupManagementPage(),
              ),
              _buildDrawerPageItem(
                context,
                AppIcons.subscriptions,
                '书源订阅',
                const RuleSubPage(),
              ),
              _buildDrawerPageItem(
                context,
                AppIcons.replaceRules,
                '替换规则',
                const ReplaceRulePage(),
              ),
              _buildDrawerPageItem(
                context,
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
                context,
                AppIcons.rssReader,
                'RSS 阅读',
                const RssPage(),
              ),
              if (MoonThemeTokens.maybeOf(context) == null)
                _buildDrawerPageItem(
                  context,
                  AppIcons.readingStats,
                  '阅读统计',
                  const ReadingStatsPage(),
                ),
              _buildDrawerPageItem(
                context,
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
                onTap: onOpenPrivacyMode,
              ),
              if (MoonThemeTokens.maybeOf(context) == null)
                _buildDrawerPageItem(
                  context,
                  AppIcons.settings,
                  '设置',
                  const SettingsPage(),
                ),
              _buildDrawerPageItem(
                context,
                AppIcons.logs,
                '日志查看',
                const LogViewerPage(),
              ),
              ListTile(
                leading: const Icon(AppIcons.info),
                title: const Text('关于'),
                onTap: () {
                  Navigator.pop(context);
                  onShowAbout();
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

  Widget _buildDrawerTabItem(
    BuildContext context,
    IconData icon,
    String title,
    int index,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final isSelected = currentIndex == index;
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
          Navigator.pop(context);
          onSelectPage(index);
        },
      ),
    );
  }

  Widget _buildDrawerPageItem(
    BuildContext context,
    IconData icon,
    String title,
    Widget page,
  ) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      onTap: () {
        Navigator.pop(context);
        Navigator.push(
          context,
          buildMoonPageRoute<void>(context, builder: (_) => page),
        );
      },
    );
  }
}
