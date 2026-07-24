import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Lucide 图标语义映射。页面通过业务名称引用，便于分模块迁移。
abstract final class AppIcons {
  static const IconData menu = LucideIcons.menu;
  static const IconData search = LucideIcons.search;
  static const IconData close = LucideIcons.x;
  static const IconData add = LucideIcons.plus;
  static const IconData more = LucideIcons.ellipsisVertical;

  static const IconData library = LucideIcons.library;
  static const IconData discover = LucideIcons.compass;
  static const IconData sources = LucideIcons.database;
  static const IconData subscriptions = LucideIcons.rss;

  static const IconData lock = LucideIcons.lock;
  static const IconData unlock = LucideIcons.lockOpen;
  static const IconData fileImport = LucideIcons.fileText;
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
  static const IconData tts = LucideIcons.volume2;
  static const IconData settings = LucideIcons.settings;
  static const IconData logs = LucideIcons.bug;
  static const IconData info = LucideIcons.info;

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
  static const IconData multiSelect = LucideIcons.listChecks;
}
