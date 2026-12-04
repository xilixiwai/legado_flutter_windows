import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Lucide 图标语义映射。页面通过业务名称引用，便于分模块迁移。
abstract final class AppIcons {
  static const IconData menu = LucideIcons.menu;
  static const IconData collapseSidebar = LucideIcons.chevronLeft;
  static const IconData expandSidebar = LucideIcons.chevronRight;
  static const IconData search = LucideIcons.search;
  static const IconData close = LucideIcons.x;
  static const IconData add = LucideIcons.plus;
  static const IconData back = LucideIcons.arrowLeft;
  static const IconData more = LucideIcons.ellipsisVertical;
  // 阅读工具栏按模块迁移，不替换其他页面既有映射。
  static const IconData readerMore = LucideIcons.ellipsis;
  static const IconData readerPrevious = LucideIcons.chevronLeft;
  static const IconData readerExpand = LucideIcons.chevronDown;
  static const IconData readerStop = LucideIcons.square;
  static const IconData readerOverlay = LucideIcons.panelsTopLeft;
  static const IconData readerSkipPrevious = LucideIcons.skipBack;
  static const IconData readerSkipNext = LucideIcons.skipForward;
  static const IconData readerPause = LucideIcons.pause;
  static const IconData readerPreparing = LucideIcons.hourglass;
  static const IconData readerHideTts = LucideIcons.chevronUp;
  static const IconData ttsRate = LucideIcons.gauge;
  static const IconData ttsPitch = LucideIcons.music2;
  static const IconData ttsVoice = LucideIcons.audioLines;
  static const IconData ttsCheck = LucideIcons.check;
  static const IconData moveToTop = LucideIcons.arrowUpToLine;
  static const IconData refresh = LucideIcons.refreshCw;
  static const IconData chapters = LucideIcons.list;
  static const IconData play = LucideIcons.play;
  static const IconData sort = LucideIcons.arrowDownWideNarrow;
  static const IconData listView = LucideIcons.list;
  static const IconData gridView = LucideIcons.grid2x2;
  static const IconData imageAdd = LucideIcons.imagePlus;
  static const IconData readerNoBackground = LucideIcons.ban;
  static const IconData readerBackgroundColor = LucideIcons.droplet;
  static const IconData readerImageFailure = LucideIcons.imageOff;
  static const IconData reset = LucideIcons.rotateCcw;
  static const IconData minimizeWindow = LucideIcons.minus;
  static const IconData maximizeWindow = LucideIcons.square;
  static const IconData restoreWindow = LucideIcons.copy;

  static const IconData library = LucideIcons.library;
  static const IconData discover = LucideIcons.compass;
  static const IconData sources = LucideIcons.database;
  static const IconData subscriptions = LucideIcons.rss;
  static const IconData editSource = LucideIcons.pencil;
  static const IconData toggleSource = LucideIcons.toggleLeft;

  static const IconData lock = LucideIcons.lock;
  static const IconData unlock = LucideIcons.lockOpen;
  static const IconData fileImport = LucideIcons.fileText;
  static const IconData download = LucideIcons.download;
  static const IconData folderImport = LucideIcons.folderOpen;
  static const IconData webService = LucideIcons.hardDrive;

  static const IconData dashboard = LucideIcons.layoutDashboard;
  static const IconData tools = LucideIcons.slidersHorizontal;
  static const IconData changeSource = LucideIcons.arrowLeftRight;
  static const IconData manageGroups = LucideIcons.folderCog;
  static const IconData replaceRules = LucideIcons.replaceAll;
  static const IconData chapterRules = LucideIcons.listTree;
  static const IconData readingTools = LucideIcons.bookOpen;
  static const IconData rssReader = LucideIcons.podcast;
  static const IconData readingStats = LucideIcons.chartNoAxesColumn;
  static const IconData statsCalendar = LucideIcons.calendarDays;
  static const IconData statsSpeed = LucideIcons.zap;
  static const IconData statsManage = LucideIcons.history;
  static const IconData statsClearTime = LucideIcons.timerOff;
  static const IconData statsPurge = LucideIcons.brushCleaning;
  static const IconData tts = LucideIcons.volume2;
  static const IconData settings = LucideIcons.settings;
  static const IconData logs = LucideIcons.bug;
  static const IconData info = LucideIcons.info;
  static const IconData appearance = LucideIcons.palette;
  static const IconData darkMode = LucideIcons.moon;
  static const IconData forward = LucideIcons.chevronRight;

  static const IconData book = LucideIcons.book;
  static const IconData category = LucideIcons.tags;
  static const IconData wordCount = LucideIcons.type;
  static const IconData storage = LucideIcons.hardDrive;
  static const IconData calculation = LucideIcons.sigma;
  static const IconData waiting = LucideIcons.clock;
  static const IconData file = LucideIcons.fileText;
  static const IconData latest = LucideIcons.bellRing;
  static const IconData bookmark = LucideIcons.bookmark;
  static const IconData bookmarked = LucideIcons.bookmarkCheck;

  static const IconData localBook = LucideIcons.monitor;
  static const IconData audioBook = LucideIcons.headphones;
  static const IconData onlineBook = LucideIcons.cloud;
  static const IconData missingFolder = LucideIcons.folderX;
  static const IconData warning = LucideIcons.circleAlert;
  static const IconData folder = LucideIcons.folder;
  static const IconData imageBook = LucideIcons.image;
  static const IconData selected = LucideIcons.circleCheck;
  static const IconData unselected = LucideIcons.circle;
  static const IconData selectAll = LucideIcons.squareCheck;
  static const IconData selectNone = LucideIcons.square;
  static const IconData delete = LucideIcons.trash2;
  static const IconData removeFromGroup = LucideIcons.circleMinus;
  static const IconData read = LucideIcons.bookOpen;
  static const IconData volume = LucideIcons.layers;
  static const IconData multiSelect = LucideIcons.listChecks;
}
