import 'dart:ffi';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:desktop_multi_window/desktop_multi_window.dart';

import 'config/app_constants.dart';
import 'data/database/app_database.dart';
import 'data/dao/cache_dao.dart';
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
import 'ui/bookshelf/bookshelf_page.dart';
import 'ui/bookshelf/batch_source_change_page.dart';
import 'ui/bookshelf/group_management_page.dart';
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
import 'utils/logger.dart';
import 'utils/window_utils.dart';
import 'utils/path_utils.dart';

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

  final database = AppDatabase();

  runApp(
    MultiProvider(
      providers: [
        Provider<AppDatabase>.value(value: database),
        ChangeNotifierProvider(create: (_) => BookSourceProvider(database)),
        ChangeNotifierProvider(create: (_) => SearchProvider(database)),
        ChangeNotifierProvider(create: (_) => ChapterProvider(database)),
        ChangeNotifierProvider(create: (_) => BookDetailProvider(database)),
        ChangeNotifierProvider(create: (_) => BookshelfProvider(database)),
        ChangeNotifierProvider(create: (_) => ReplaceRuleProvider(database)),
        ChangeNotifierProvider(create: (_) => BookmarkProvider(database)),
        ChangeNotifierProvider(create: (_) => ReadingStatsProvider(database)),
        ChangeNotifierProvider(create: (_) => TtsProvider(database)),
        ChangeNotifierProvider(create: (_) => ReadConfigProvider()..load()),
        ChangeNotifierProvider(create: (_) => RuleSubProvider(database)),
        ChangeNotifierProvider(create: (_) => RssProvider(database)),
        ChangeNotifierProvider(create: (_) => SubscriptionProvider(database)),
      ],
      child: const LegadoApp(),
    ),
  );

  WidgetsBinding.instance.addPostFrameCallback((_) {
    LogHelper.info(
      '[Startup] firstFrameMs=${startupWatch.elapsedMilliseconds}',
    );
    CacheDao(database).deleteExpiredCaches().catchError((e) {
      LogHelper.warning('清理过期缓存失败', error: e);
    });
  });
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
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.blue,
              brightness: Brightness.light,
            ),
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.blue,
              brightness: Brightness.dark,
            ),
            useMaterial3: true,
          ),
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
  final TextEditingController _searchController = TextEditingController();

  late final List<Widget?> _pageCache = List<Widget?>.filled(4, null);

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 书源页有自己的 Scaffold+AppBar，需要隐藏 MainPage 的 AppBar
    final bool showMainAppBar = _currentIndex != 2;

    return Scaffold(
      appBar: showMainAppBar
          ? AppBar(
              centerTitle: true,
              leading: Builder(
                builder: (context) => IconButton(
                  icon: const Icon(Icons.menu),
                  tooltip: '菜单',
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              ),
              title: _currentIndex == 0
                  ? ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: SizedBox(
                        height: 36,
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: '搜索书架...',
                            prefixIcon: const Icon(Icons.search, size: 18),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear, size: 16),
                                    onPressed: () {
                                      _searchController.clear();
                                      context
                                          .read<BookshelfProvider>()
                                          .setSearchKeyword('');
                                      setState(() {});
                                    },
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                  )
                                : null,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 0,
                            ),
                            isDense: true,
                            filled: true,
                            fillColor: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest
                                .withValues(alpha: 0.5),
                          ),
                          onChanged: (value) {
                            context.read<BookshelfProvider>().setSearchKeyword(
                              value.trim(),
                            );
                            setState(() {});
                          },
                        ),
                      ),
                    )
                  : Text(_getPageTitle()),
              actions: _buildAppBarActions(),
            )
          : null,
      body: IndexedStack(index: _currentIndex, children: _buildIndexedPages()),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.library_books),
            selectedIcon: Icon(Icons.library_books),
            label: '书架',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore),
            selectedIcon: Icon(Icons.explore),
            label: '发现',
          ),
          NavigationDestination(
            icon: Icon(Icons.source),
            selectedIcon: Icon(Icons.source),
            label: '书源',
          ),
          NavigationDestination(
            icon: Icon(Icons.rss_feed),
            selectedIcon: Icon(Icons.rss_feed),
            label: '订阅',
          ),
        ],
      ),
      drawer: _buildDrawer(),
    );
  }

  List<Widget> _buildIndexedPages() {
    return List<Widget>.generate(4, (index) {
      final shouldBuild = index == _currentIndex || _pageCache[index] != null;
      final page = shouldBuild ? _pageForIndex(index) : const SizedBox.shrink();
      return TickerMode(enabled: index == _currentIndex, child: page);
    });
  }

  Widget _pageForIndex(int index) {
    final cached = _pageCache[index];
    if (cached != null) return cached;

    final page = switch (index) {
      0 => const BookshelfPage(),
      1 => const SearchPage(),
      2 => const BookSourcePage(),
      3 => const SubscriptionPage(),
      _ => const BookshelfPage(),
    };
    _pageCache[index] = page;
    return page;
  }

  String _getPageTitle() {
    switch (_currentIndex) {
      case 0:
        return '书架';
      case 1:
        return '发现';
      case 2:
        return '书源';
      case 3:
        return '订阅';
      default:
        return 'Legado 阅读';
    }
  }

  List<Widget> _buildAppBarActions() {
    switch (_currentIndex) {
      case 0: // 书架
        return [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showImportDialog(),
            tooltip: '导入书籍',
          ),
        ];
      case 1: // 搜索
        return [];
      case 2: // 书源
        return [];
      default:
        return [];
    }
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
              leading: const Icon(Icons.insert_drive_file),
              title: const Text('导入文件（多选）'),
              subtitle: const Text('支持 TXT、EPUB 格式'),
              onTap: () {
                Navigator.pop(context);
                _importFiles();
              },
            ),
            ListTile(
              leading: const Icon(Icons.folder),
              title: const Text('导入文件夹'),
              subtitle: const Text('扫描文件夹内所有书籍文件'),
              onTap: () {
                Navigator.pop(context);
                _importFolder();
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
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          const DrawerHeader(
            decoration: BoxDecoration(color: Colors.blue),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  'Legado 阅读',
                  style: TextStyle(color: Colors.white, fontSize: 24),
                ),
                SizedBox(height: 8),
                Text(
                  'Windows 桌面版',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.library_books),
            title: const Text('书架'),
            onTap: () {
              setState(() => _currentIndex = 0);
              Navigator.pop(context);
            },
          ),
          ListTile(
            leading: const Icon(Icons.explore),
            title: const Text('发现'),
            onTap: () {
              setState(() => _currentIndex = 1);
              Navigator.pop(context);
            },
          ),
          ListTile(
            leading: const Icon(Icons.source),
            title: const Text('书源管理'),
            onTap: () {
              setState(() => _currentIndex = 2);
              Navigator.pop(context);
            },
          ),
          ListTile(
            leading: const Icon(Icons.swap_horiz),
            title: const Text('批量换源'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const BatchSourceChangePage(),
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.folder_special),
            title: const Text('分组管理'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const GroupManagementPage()),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.rss_feed),
            title: const Text('书源订阅'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const RuleSubPage()),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.podcasts),
            title: const Text('RSS 阅读'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const RssPage()),
              );
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.find_replace),
            title: const Text('替换规则'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ReplaceRulePage()),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.rule),
            title: const Text('章节规则'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const TxtTocRuleSettingsPage(),
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.bar_chart),
            title: const Text('阅读统计'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ReadingStatsPage()),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.volume_up),
            title: const Text('TTS 书源'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const TtsEnginePage()),
              );
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.settings),
            title: const Text('设置'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsPage()),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.bug_report),
            title: const Text('日志查看'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LogViewerPage()),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.info),
            title: const Text('关于'),
            onTap: () {
              Navigator.pop(context);
              _showAboutDialog();
            },
          ),
        ],
      ),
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
            Text('版本: 1.0.0'),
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
