import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:webview_windows/webview_windows.dart';

import '../../data/dao/book_dao.dart';
import '../../data/dao/book_source_dao.dart';
import '../../data/dao/cache_dao.dart';
import '../../data/database/app_database.dart' hide Book, BookSource;
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/book_source.dart';
import '../../model/book_chapter_list.dart';
import '../../model/book_content.dart';
import '../../providers/book_source_provider.dart';
import '../../providers/bookshelf_provider.dart';
import '../../utils/logger.dart';
import '../../utils/source_url_utils.dart';
import '../../utils/source_type_utils.dart';
import '../../utils/source_variable_utils.dart';
import '../../utils/text_sanitizer.dart';

class VideoPlayerPage extends StatefulWidget {
  final Book book;
  final BookSource? source;
  final int initialChapterIndex;

  const VideoPlayerPage({
    super.key,
    required this.book,
    this.source,
    this.initialChapterIndex = 0,
  });

  @override
  State<VideoPlayerPage> createState() => _VideoPlayerPageState();
}

enum _VideoPlaybackMode { sitePage, directMedia }

class _VideoPlayerPageState extends State<VideoPlayerPage> {
  final WebviewController _controller = WebviewController();
  StreamSubscription<LoadingState>? _loadingSubscription;
  StreamSubscription<WebErrorStatus>? _loadErrorSubscription;
  Timer? _loadingOverlayTimer;

  CacheDao? _cacheDao;
  AppDatabase? _database;
  BookshelfProvider? _bookshelfProvider;
  BookSource? _source;
  List<BookChapter> _chapters = const [];
  int _currentChapterIndex = 0;
  bool _webViewInitialized = false;
  bool _isInitialized = false;
  bool _isLoading = true;
  bool _isLoadingPage = false;
  String? _errorMessage;
  String? _videoUrl;
  String? _pageUrl;
  _VideoPlaybackMode _playbackMode = _VideoPlaybackMode.directMedia;

  BookChapter? get _currentChapter =>
      _chapters.isEmpty ? null : _chapters[_currentChapterIndex];

  @override
  void initState() {
    super.initState();
    _currentChapterIndex = widget.initialChapterIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_init());
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _database ??= context.read<AppDatabase>();
    _bookshelfProvider ??= context.read<BookshelfProvider>();
  }

  Future<void> _init() async {
    final source = await _resolveSource();
    if (source == null) {
      _setError('缺少书源，无法解析视频地址');
      return;
    }

    _source = source;
    if (!mounted) return;

    try {
      final db = _database ?? context.read<AppDatabase>();
      _cacheDao = CacheDao(db);

      await _controller.initialize();
      _webViewInitialized = true;
      await _controller.setPopupWindowPolicy(WebviewPopupWindowPolicy.deny);
      final userAgent = _sourceUserAgent(source);
      if (userAgent != null && userAgent.isNotEmpty) {
        await _controller.setUserAgent(userAgent);
      }
      _loadingSubscription = _controller.loadingState.listen((state) {
        if (!mounted) return;
        LogHelper.debug('[Video] WebView loadingState=${state.name}');
        if (state == LoadingState.loading) {
          _scheduleLoadingOverlayFallback();
        } else {
          _loadingOverlayTimer?.cancel();
        }
        setState(() => _isLoadingPage = state == LoadingState.loading);
      });
      _loadErrorSubscription = _controller.onLoadError.listen((status) {
        LogHelper.warning('[Video] WebView load error: ${status.name}');
      });

      final chapters = await BookChapterListService.getChapterList(
        source: source,
        book: widget.book,
        cacheDao: _cacheDao,
        onSourceVariablesStored: _persistSourceVariables,
      );
      final validChapters = chapters
          .where((chapter) => !chapter.isVolume && chapter.url.isNotEmpty)
          .toList();
      if (validChapters.isEmpty) {
        _setError('没有可播放的目录');
        return;
      }

      _currentChapterIndex = _resolveInitialChapterIndex(validChapters);
      if (!mounted) return;
      setState(() {
        _chapters = validChapters;
        _isInitialized = true;
      });

      await _loadCurrentChapter();
    } catch (e, stackTrace) {
      LogHelper.error('[Video] 初始化播放器失败', error: e, stackTrace: stackTrace);
      _setError('播放器初始化失败：$e');
    }
  }

  Future<void> _persistSourceVariables(Map<String, String> variables) async {
    if (variables.isEmpty) return;
    final source = _source ?? widget.source;
    final database = _database;
    if (source == null || database == null) return;
    try {
      final dao = BookSourceDao(database);
      final latest = await dao.getBookSourceByUrl(source.bookSourceUrl);
      final merged = SourceVariableUtils.merge(
        latest?.variable ?? source.variable,
        variables,
      );
      await dao.updateBookSourceVariable(source.bookSourceUrl, merged);
      _source = source.copyWith(variable: merged);
      LogHelper.debug(
        '[Video] 已持久化书源变量: ${source.bookSourceName}, keys=${variables.keys.toList()}',
      );
    } catch (e) {
      LogHelper.warning('[Video] 持久化书源变量失败: ${source.bookSourceUrl}', error: e);
    }
  }

  Future<BookSource?> _resolveSource() async {
    if (widget.source != null) return widget.source;
    if (!mounted) return null;

    try {
      final provider = context.read<BookSourceProvider>();
      BookSource? source = SourceUrlUtils.findByOrigin(
        provider.sources,
        widget.book.origin,
        (s) => s.bookSourceUrl,
      );
      if (source != null) return source;

      await provider.loadSources();
      if (!mounted) return null;
      return SourceUrlUtils.findByOrigin(
        provider.sources,
        widget.book.origin,
        (s) => s.bookSourceUrl,
      );
    } catch (e) {
      LogHelper.warning(
        '[Video] find source failed: ${widget.book.origin}',
        error: e,
      );
      return null;
    }
  }

  Future<void> _loadCurrentChapter({bool forceRefresh = false}) async {
    final source = _source ?? widget.source;
    final chapter = _currentChapter;
    if (source == null || chapter == null) return;

    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _videoUrl = null;
      _pageUrl = null;
    });

    try {
      final content = await BookContentService.getContent(
        source: source,
        book: widget.book,
        chapter: chapter,
        cacheDao: _cacheDao,
        forceRefresh: forceRefresh,
        onSourceVariablesStored: _persistSourceVariables,
      );
      final urls = BookContentService.extractVideoUrls(content);
      final fallback = SourceTypeUtils.looksLikeVideoUrl(chapter.url)
          ? chapter.url
          : null;
      final url = urls.isNotEmpty ? urls.first : fallback;

      if (url == null || url.isEmpty) {
        _setError('没有解析到视频地址');
        return;
      }

      final chapterUrl = chapter.url.trim();
      final canUseSitePage = !_isDirectMediaUrl(chapterUrl);
      final playPageUrl =
          canUseSitePage && _playbackMode == _VideoPlaybackMode.sitePage
          ? chapterUrl
          : null;
      if (playPageUrl != null && playPageUrl.isNotEmpty) {
        LogHelper.info('[Video] 使用站点页面播放: page=$playPageUrl, media=$url');
        await _loadSitePlayer(playPageUrl);
      } else {
        LogHelper.info('[Video] 使用直链播放器: media=$url');
        await _loadPlayerHtml(url, chapter.title);
      }
      await _saveProgress();

      if (!mounted) return;
      setState(() {
        _videoUrl = url;
        _pageUrl = playPageUrl;
        _isLoading = false;
      });
    } catch (e, stackTrace) {
      LogHelper.error('[Video] 加载视频失败', error: e, stackTrace: stackTrace);
      _setError('加载视频失败：$e');
    }
  }

  Future<void> _loadSitePlayer(String pageUrl) async {
    await _controller.loadUrl(pageUrl);
  }

  int _resolveInitialChapterIndex(List<BookChapter> validChapters) {
    if (validChapters.isEmpty) return 0;
    final savedIndex = widget.initialChapterIndex;
    return savedIndex.clamp(0, validChapters.length - 1);
  }

  void _scheduleLoadingOverlayFallback() {
    _loadingOverlayTimer?.cancel();
    _loadingOverlayTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted || !_isLoadingPage) return;
      LogHelper.debug('[Video] WebView loading overlay hidden by timeout');
      setState(() => _isLoadingPage = false);
    });
  }

  Future<void> _togglePlaybackMode() async {
    if (_isLoading) return;
    setState(() {
      _playbackMode = _playbackMode == _VideoPlaybackMode.sitePage
          ? _VideoPlaybackMode.directMedia
          : _VideoPlaybackMode.sitePage;
    });
    await _loadCurrentChapter();
  }

  String get _playbackModeLabel => _pageUrl == null ? '直链播放' : '站点播放';

  bool _isDirectMediaUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('.m3u8') ||
        lower.contains('.mp4') ||
        lower.contains('.flv') ||
        lower.contains('.webm') ||
        lower.contains('.mkv') ||
        lower.contains('.avi');
  }

  String? _sourceUserAgent(BookSource source) {
    final header = source.header?.trim();
    if (header == null || header.isEmpty) return null;

    final jsonMatch = RegExp(
      r'"User-Agent"\s*:\s*"([^"]+)"',
      caseSensitive: false,
    ).firstMatch(header);
    if (jsonMatch != null) return jsonMatch.group(1);

    for (final line in header.split('\n')) {
      final index = line.indexOf(':');
      if (index <= 0) continue;
      final key = line.substring(0, index).trim().toLowerCase();
      if (key == 'user-agent') {
        return line.substring(index + 1).trim();
      }
    }
    return null;
  }

  Future<void> _loadPlayerHtml(String videoUrl, String title) async {
    final html = _buildPlayerHtml(
      videoUrl,
      title,
      pageUrl: _currentChapter?.url,
    );
    try {
      await (_controller as dynamic).loadStringContent(html);
    } catch (_) {
      final dataUrl = Uri.dataFromString(
        html,
        mimeType: 'text/html',
        encoding: utf8,
      ).toString();
      await _controller.loadUrl(dataUrl);
    }
  }

  Future<void> _saveProgress() async {
    final chapter = _currentChapter;
    if (chapter == null) return;
    final progressIndex = _currentChapterIndex;
    try {
      _bookshelfProvider?.updateBookProgressSync(
        widget.book.bookUrl,
        progressIndex,
        0,
        chapter.title,
      );
      final db = _database;
      if (db == null) return;
      await BookDao(db).updateBookProgress(
        widget.book.bookUrl,
        progressIndex,
        0,
        chapter.title,
      );
    } catch (e) {
      LogHelper.warning('[Video] 保存播放进度失败', error: e);
    }
  }

  Future<void> _previousChapter() async {
    if (_currentChapterIndex <= 0 || _isLoading) return;
    setState(() => _currentChapterIndex--);
    await _loadCurrentChapter();
  }

  Future<void> _nextChapter() async {
    if (_currentChapterIndex >= _chapters.length - 1 || _isLoading) return;
    setState(() => _currentChapterIndex++);
    await _loadCurrentChapter();
  }

  Future<void> _showChapterPicker() async {
    if (_chapters.isEmpty || _isLoading) return;

    final selected = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      constraints: const BoxConstraints(maxWidth: 640),
      showDragHandle: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final primary = theme.colorScheme.primary;
        final onSurface = theme.colorScheme.onSurface;
        final controller = ScrollController(
          initialScrollOffset: (_currentChapterIndex * 52.0).clamp(
            0.0,
            (_chapters.length - 1) * 52.0,
          ),
        );
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.72,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                  child: Row(
                    children: [
                      Icon(Icons.playlist_play, color: primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '\u9009\u96c6',
                          style: TextStyle(
                            color: onSurface,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: '\u5173\u95ed',
                        icon: Icon(Icons.close, color: onSurface),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ScrollbarTheme(
                    data: ScrollbarThemeData(
                      thumbColor: WidgetStatePropertyAll(primary),
                      trackColor: WidgetStatePropertyAll(Colors.grey.shade200),
                      trackBorderColor: WidgetStatePropertyAll(
                        Colors.grey.shade300,
                      ),
                    ),
                    child: Scrollbar(
                      controller: controller,
                      thumbVisibility: true,
                      trackVisibility: true,
                      interactive: true,
                      thickness: 8,
                      radius: const Radius.circular(8),
                      child: ListView.builder(
                        controller: controller,
                        itemExtent: 52,
                        itemCount: _chapters.length,
                        padding: const EdgeInsets.only(right: 12, bottom: 8),
                        itemBuilder: (_, index) {
                          final chapter = _chapters[index];
                          final isSelected = index == _currentChapterIndex;
                          return ListTile(
                            dense: true,
                            selected: isSelected,
                            selectedTileColor: Colors.blue[50],
                            leading: Text(
                              '${index + 1}',
                              style: TextStyle(
                                color: isSelected ? primary : Colors.grey[600],
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                            ),
                            title: Text(
                              TextSanitizer.displayText(chapter.title),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isSelected ? primary : onSurface,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                            ),
                            trailing: isSelected
                                ? Icon(Icons.check, color: primary, size: 18)
                                : null,
                            onTap: () => Navigator.pop(ctx, index),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (selected == null || selected == _currentChapterIndex || !mounted) {
      return;
    }
    setState(() => _currentChapterIndex = selected);
    await _loadCurrentChapter();
  }

  void _setError(String message) {
    if (!mounted) return;
    setState(() {
      _errorMessage = message;
      _isLoading = false;
      _isLoadingPage = false;
    });
  }

  @override
  void dispose() {
    unawaited(_saveProgress());
    _loadingOverlayTimer?.cancel();
    _loadingSubscription?.cancel();
    _loadErrorSubscription?.cancel();
    if (_webViewInitialized) {
      unawaited(_controller.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chapter = _currentChapter;
    final title = chapter == null
        ? TextSanitizer.displayText(widget.book.name)
        : TextSanitizer.displayText(chapter.title);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: '刷新',
            icon: const Icon(Icons.refresh),
            onPressed: _isInitialized && !_isLoading
                ? () => _loadCurrentChapter(forceRefresh: true)
                : null,
          ),
          IconButton(
            tooltip: '复制视频地址',
            icon: const Icon(Icons.link),
            onPressed: _videoUrl == null
                ? null
                : () async {
                    await Clipboard.setData(ClipboardData(text: _videoUrl!));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(const SnackBar(content: Text('已复制视频地址')));
                  },
          ),
          IconButton(
            tooltip: _playbackMode == _VideoPlaybackMode.sitePage
                ? '当前$_playbackModeLabel，切换到直链播放'
                : '当前$_playbackModeLabel，切换到站点播放',
            icon: Icon(
              _playbackMode == _VideoPlaybackMode.sitePage
                  ? Icons.play_circle_outline
                  : Icons.web_asset,
            ),
            onPressed: _isInitialized && !_isLoading
                ? _togglePlaybackMode
                : null,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: _buildPlayerArea()),
          _buildBottomBar(),
        ],
      ),
    );
  }

  Widget _buildPlayerArea() {
    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.white70, size: 48),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _loadCurrentChapter(forceRefresh: true),
                icon: const Icon(Icons.refresh),
                label: const Text('重试'),
              ),
            ],
          ),
        ),
      );
    }

    if (!_isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }

    return Stack(
      children: [
        Webview(_controller),
        if (_isLoading || _isLoadingPage)
          IgnorePointer(
            child: Container(
              color: Colors.black54,
              child: const Center(child: CircularProgressIndicator()),
            ),
          ),
      ],
    );
  }

  Widget _buildBottomBar() {
    final chapter = _currentChapter;
    return Container(
      color: Colors.grey.shade900,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          IconButton(
            tooltip: '\u4e0a\u4e00\u96c6',
            icon: const Icon(Icons.skip_previous),
            color: Colors.white,
            onPressed: _currentChapterIndex > 0 && !_isLoading
                ? _previousChapter
                : null,
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  chapter == null
                      ? ''
                      : TextSanitizer.displayText(chapter.title),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white),
                ),
                const SizedBox(height: 2),
                Text(
                  _chapters.isEmpty
                      ? ''
                      : '${_currentChapterIndex + 1}/${_chapters.length}'
                            ' - $_playbackModeLabel',
                  style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '\u9009\u96c6',
            icon: const Icon(Icons.playlist_play),
            color: Colors.white,
            onPressed: _chapters.isNotEmpty && !_isLoading
                ? _showChapterPicker
                : null,
          ),
          IconButton(
            tooltip: '\u4e0b\u4e00\u96c6',
            icon: const Icon(Icons.skip_next),
            color: Colors.white,
            onPressed:
                _currentChapterIndex < _chapters.length - 1 && !_isLoading
                ? _nextChapter
                : null,
          ),
        ],
      ),
    );
  }

  String _buildPlayerHtml(String videoUrl, String title, {String? pageUrl}) {
    final encodedUrl = jsonEncode(videoUrl);
    final encodedTitle = jsonEncode(TextSanitizer.displayText(title));
    final encodedPageUrl = jsonEncode(pageUrl ?? '');
    return '''
<!doctype html>
<html lang="zh-CN">
<head>
  <meta charset="utf-8">
  <meta name="referrer" content="no-referrer">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <style>
    html, body {
      margin: 0;
      width: 100%;
      height: 100%;
      background: #000;
      color: #eee;
      font-family: system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;
      overflow: hidden;
    }
    #wrap {
      width: 100%;
      height: 100%;
      display: grid;
      place-items: center;
      background: #000;
    }
    video {
      width: 100%;
      height: 100%;
      background: #000;
      outline: none;
      object-fit: contain;
    }
    #message {
      position: fixed;
      left: 16px;
      right: 16px;
      bottom: 16px;
      padding: 12px 14px;
      border-radius: 8px;
      background: rgba(20, 20, 20, .86);
      color: #f5f5f5;
      font-size: 13px;
      line-height: 1.5;
      word-break: break-all;
      display: none;
    }
    #message.visible { display: block; }
  </style>
</head>
<body>
  <div id="wrap">
    <video id="video" controls autoplay playsinline></video>
  </div>
  <div id="message"></div>
  <script>
    const videoUrl = $encodedUrl;
    const title = $encodedTitle;
    const pageUrl = $encodedPageUrl;
    document.title = title || 'Video';
    const video = document.getElementById('video');
    const message = document.getElementById('message');
    const hlsScriptUrls = [
      'https://cdn.jsdelivr.net/npm/hls.js@latest',
      'https://unpkg.com/hls.js@latest',
      'https://cdnjs.cloudflare.com/ajax/libs/hls.js/1.5.18/hls.min.js'
    ];

    function showMessage(text) {
      message.textContent = text;
      message.classList.add('visible');
    }

    function playDirect() {
      video.src = videoUrl;
      video.play().catch(() => {});
    }

    function loadScript(url) {
      return new Promise((resolve, reject) => {
        const script = document.createElement('script');
        script.src = url;
        script.async = true;
        script.onload = resolve;
        script.onerror = reject;
        document.head.appendChild(script);
      });
    }

    async function ensureHls() {
      if (window.Hls) return true;
      for (const url of hlsScriptUrls) {
        try {
          await loadScript(url);
          if (window.Hls) return true;
        } catch (_) {}
      }
      return false;
    }

    async function boot() {
      if (videoUrl.toLowerCase().includes('.m3u8')) {
        if (video.canPlayType('application/vnd.apple.mpegurl')) {
          playDirect();
        } else if (await ensureHls() && Hls.isSupported()) {
          const hls = new Hls({
            enableWorker: true,
            lowLatencyMode: true,
            backBufferLength: 90,
            manifestLoadingMaxRetry: 3,
            levelLoadingMaxRetry: 3,
            fragLoadingMaxRetry: 3
          });
          hls.loadSource(videoUrl);
          hls.attachMedia(video);
          hls.on(Hls.Events.MANIFEST_PARSED, () => {
            video.play().catch(() => {});
          });
          hls.on(Hls.Events.ERROR, (_, data) => {
            if (data && data.fatal) {
              const fallback = pageUrl ? '。可切换到站点播放兜底。' : '。';
              showMessage('直链播放失败，可能是跨域、防盗链或分片地址限制' + fallback + '视频地址：' + videoUrl);
            }
          });
        } else {
          const fallback = pageUrl ? '，可切换到站点播放兜底' : '';
          showMessage('当前 WebView 无法加载 HLS 播放器' + fallback + '。视频地址：' + videoUrl);
          playDirect();
        }
      } else {
        playDirect();
      }
    }

    boot().catch((error) => {
      showMessage('播放器初始化失败：' + error + '。视频地址：' + videoUrl);
    });
  </script>
</body>
</html>
''';
  }
}
