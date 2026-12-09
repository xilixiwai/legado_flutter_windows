import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../data/entities/book_chapter.dart';

/// Android progress uses a chapter's UTF-16 character offset, never a page.
/// [chapterIndex] is the Android chapter entity's original index, including
/// gaps left by invalid entries or volume headings in the displayed TOC.
class WebServiceBookProgress {
  const WebServiceBookProgress({
    required this.chapterIndex,
    required this.charPos,
    required this.durChapterTime,
    this.chapterTitle = '',
  }) : assert(chapterIndex >= 0),
       assert(charPos >= 0),
       assert(durChapterTime >= 0);

  final int chapterIndex;
  final int charPos;
  final int durChapterTime;
  final String chapterTitle;

  bool get isValid => chapterIndex >= 0 && charPos >= 0 && durChapterTime >= 0;

  Map<String, dynamic> toRemoteJson() => {
    'durChapterIndex': chapterIndex,
    'durChapterPos': charPos,
    'durChapterTime': durChapterTime,
    'durChapterTitle': chapterTitle,
  };

  static WebServiceBookProgress? fromRemoteJson(Map<String, dynamic> value) {
    final index = _nonNegativeInt(value['durChapterIndex']);
    final position = _nonNegativeInt(value['durChapterPos']);
    final time = _nonNegativeInt(value['durChapterTime']);
    if (index == null || position == null || time == null) return null;
    return WebServiceBookProgress(
      chapterIndex: index,
      charPos: position,
      durChapterTime: time,
      chapterTitle: value['durChapterTitle']?.toString() ?? '',
    );
  }

  static int? _nonNegativeInt(dynamic value) {
    final int? parsed;
    if (value is int) {
      parsed = value;
    } else if (value is String) {
      parsed = int.tryParse(value);
    } else {
      return null;
    }
    return parsed != null && parsed >= 0 ? parsed : null;
  }

  @override
  bool operator ==(Object other) =>
      other is WebServiceBookProgress &&
      chapterIndex == other.chapterIndex &&
      charPos == other.charPos &&
      durChapterTime == other.durChapterTime &&
      chapterTitle == other.chapterTitle;

  @override
  int get hashCode =>
      Object.hash(chapterIndex, charPos, durChapterTime, chapterTitle);
}

/// Cache-table metadata keyed by the *desktop* book URL. Android identity must
/// survive source/domain merges that keep an existing desktop URL.
class WebServiceBookBinding {
  const WebServiceBookBinding({
    required this.serverUrl,
    required this.remoteBookUrl,
    this.name = '',
    this.author = '',
    this.remoteOrigin = '',
    this.pendingRemoteProgress,
    this.isLegacy = false,
  });

  static const localOrigin = 'web_service';

  final String serverUrl;
  final String remoteBookUrl;
  final String name;
  final String author;
  final String remoteOrigin;
  final WebServiceBookProgress? pendingRemoteProgress;

  /// Old bindings contained only a server string. Their original unscoped TOC
  /// can be read until the next import upgrades the binding.
  final bool isLegacy;

  int? get pendingRemoteCharPos => pendingRemoteProgress?.charPos;
  int? get pendingRemoteChapterIndex => pendingRemoteProgress?.chapterIndex;
  int? get pendingRemoteDurChapterTime => pendingRemoteProgress?.durChapterTime;

  /// A non-file desktop identity prevents an Android /storage/content URI (and
  /// the .epub suffix) from reaching Windows' local TXT/EPUB code paths.
  /// This reserved host is an identifier; requests go to [serverUrl] using
  /// [remoteBookUrl], never to this host.
  static String localBookUrl(String serverUrl, String remoteBookUrl) {
    final server = serverUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    final digest = md5.convert(
      utf8.encode(jsonEncode([server, remoteBookUrl])),
    );
    return 'https://web-service.invalid/books/$digest';
  }

  WebServiceBookBinding copyWith({
    WebServiceBookProgress? pendingRemoteProgress,
    bool clearPendingRemoteProgress = false,
  }) => WebServiceBookBinding(
    serverUrl: serverUrl,
    remoteBookUrl: remoteBookUrl,
    name: name,
    author: author,
    remoteOrigin: remoteOrigin,
    pendingRemoteProgress: clearPendingRemoteProgress
        ? null
        : pendingRemoteProgress ?? this.pendingRemoteProgress,
  );

  Map<String, dynamic> toJson() => {
    'version': 1,
    'serverUrl': serverUrl,
    'remoteBookUrl': remoteBookUrl,
    'name': name,
    'author': author,
    'remoteOrigin': remoteOrigin,
    if (pendingRemoteProgress case final progress?) ...{
      'pendingRemoteCharPos': progress.charPos,
      'pendingRemoteChapterIndex': progress.chapterIndex,
      'pendingRemoteDurChapterTime': progress.durChapterTime,
      'pendingRemoteChapterTitle': progress.chapterTitle,
    },
  };

  factory WebServiceBookBinding.fromJson(Map<String, dynamic> value) {
    final server = value['serverUrl'];
    final remote = value['remoteBookUrl'];
    if (server is! String || remote is! String || remote.isEmpty) {
      throw const FormatException('Invalid Web Service binding identity');
    }
    final pending = WebServiceBookProgress.fromRemoteJson({
      'durChapterIndex': value['pendingRemoteChapterIndex'],
      'durChapterPos': value['pendingRemoteCharPos'],
      'durChapterTime': value['pendingRemoteDurChapterTime'],
      'durChapterTitle': value['pendingRemoteChapterTitle'],
    });
    return WebServiceBookBinding(
      serverUrl: server,
      remoteBookUrl: remote,
      name: value['name']?.toString() ?? '',
      author: value['author']?.toString() ?? '',
      remoteOrigin: value['remoteOrigin']?.toString() ?? '',
      pendingRemoteProgress: pending,
    );
  }
}

extension WebServiceRemoteChapterIndex on BookChapter {
  /// Web Service TOCs keep Android's index in the existing serialized `index`
  /// field. Never replace it with an index into a filtered desktop list.
  int get remoteChapterIndex => index;
}
