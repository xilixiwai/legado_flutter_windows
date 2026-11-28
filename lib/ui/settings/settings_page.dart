import 'package:flutter/material.dart';
import 'dart:io';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import '../../config/app_constants.dart';
import '../../config/app_version.dart';
import '../../providers/bookshelf_provider.dart';
import '../../providers/book_source_provider.dart';
import '../../providers/privacy_mode_provider.dart';
import '../../providers/read_config_provider.dart';
import '../../providers/replace_rule_provider.dart';
import '../../providers/rule_sub_provider.dart';
import '../../providers/rss_provider.dart';
import '../../providers/subscription_provider.dart';
import '../../providers/tts_provider.dart';
import '../../data/database/app_database.dart';
import '../../data/dao/cache_dao.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../model/backup_service.dart';
import '../../utils/path_utils.dart';
import '../../utils/logger.dart';
import '../../utils/close_diagnostics.dart';
import '../reader/page_entities/read_config.dart';
import '../reader/page_entities/page_flip_style.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../theme/moon_theme.dart';
import 'txt_toc_rule_settings_page.dart';
import 'app_background_settings.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  Future<bool> _saveAppAppearance(Future<void> Function() save) async {
    try {
      await save();
      return true;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('外观设置未能保存，请重试')));
      }
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPrivateMode = context.watch<PrivacyModeProvider>().isPrivateMode;
    final readConfig = context.watch<ReadConfigProvider>();
    final moonColors = MoonThemeTokens.maybeOf(context);
    return Scaffold(
      backgroundColor: moonColors?.surface,
      appBar: AppBar(
        title: const Text('设置'),
        leading: IconButton(
          icon: const Icon(AppIcons.back),
          tooltip: '返回',
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        children: [
          _buildSection(
            title: '界面与外观',
            children: [
              ListTile(
                leading: const Icon(AppIcons.appearance),
                title: const Text('应用外观'),
                subtitle: Text(
                  '当前：${readConfig.appVisualProfile.displayName}'
                  ' · ${readConfig.isAppDarkMode ? '深色' : '浅色'}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(AppIcons.forward),
                onTap: () => _showAppAppearancePicker(context),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.wallpaper_outlined),
                title: const Text('应用背景'),
                subtitle: const Text('月隐山海 · 背景图片、显示方式与明暗'),
                trailing: const Icon(AppIcons.forward),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AppBackgroundSettingsPage(),
                  ),
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(AppIcons.darkMode),
                title: const Text('深色模式'),
                subtitle: const Text('仅改变应用外壳；正文纸色和背景图独立设置'),
                value: readConfig.isAppDarkMode,
                onChanged: (value) =>
                    _saveAppAppearance(() => readConfig.setAppDarkMode(value)),
              ),
            ],
          ),
          _buildSection(
            title: '阅读设置',
            children: [
              ListTile(
                leading: const Icon(Icons.rule),
                title: const Text('章节识别规则'),
                subtitle: const Text('自定义章节正则匹配规则'),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const TxtTocRuleSettingsPage(),
                    ),
                  );
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(AppIcons.readingTools),
                title: const Text('正文阅读主题'),
                subtitle: const Text('只调整正文配色、字号、行距和边距'),
                onTap: () => _showReadThemePresetPicker(context),
              ),
              ListTile(
                leading: const Icon(Icons.font_download),
                title: const Text('字体大小'),
                subtitle: Text(
                  '${context.watch<ReadConfigProvider>().globalConfig.fontSize.toInt()}',
                ),
                onTap: () => _showFontSizeDialog(context),
              ),
              ListTile(
                leading: const Icon(Icons.format_line_spacing),
                title: const Text('行间距'),
                subtitle: Text(
                  context
                      .watch<ReadConfigProvider>()
                      .globalConfig
                      .lineHeight
                      .toStringAsFixed(1),
                ),
                onTap: () => _showLineHeightDialog(context),
              ),
              ListTile(
                leading: const Icon(Icons.space_bar),
                title: const Text('段落间距'),
                subtitle: Text(
                  context
                      .watch<ReadConfigProvider>()
                      .globalConfig
                      .paragraphSpacing
                      .toStringAsFixed(1),
                ),
                onTap: () => _showParagraphSpacingDialog(context),
              ),
              ListTile(
                leading: const Icon(Icons.text_fields),
                title: const Text('字间距'),
                subtitle: Text(
                  context
                      .watch<ReadConfigProvider>()
                      .globalConfig
                      .letterSpacing
                      .toStringAsFixed(1),
                ),
                onTap: () => _showLetterSpacingDialog(context),
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.format_align_justify),
                title: const Text('两端对齐'),
                subtitle: const Text('文字左右对齐'),
                value: context
                    .watch<ReadConfigProvider>()
                    .globalConfig
                    .enableJustify,
                onChanged: (value) async {
                  final config = context.read<ReadConfigProvider>();
                  await config.updateGlobalConfig(
                    config.globalConfig.copyWith(enableJustify: value),
                  );
                },
              ),
              SwitchListTile(
                secondary: const Icon(Icons.format_indent_increase),
                title: const Text('首行缩进'),
                subtitle: const Text('段落首行缩进两个字符'),
                value: context
                    .watch<ReadConfigProvider>()
                    .globalConfig
                    .enableIndent,
                onChanged: (value) async {
                  final config = context.read<ReadConfigProvider>();
                  await config.updateGlobalConfig(
                    config.globalConfig.copyWith(enableIndent: value),
                  );
                },
              ),
              SwitchListTile(
                secondary: const Icon(Icons.bookmark),
                title: const Text('记住阅读位置'),
                subtitle: const Text('下次打开自动跳转到上次位置'),
                value: context
                    .watch<ReadConfigProvider>()
                    .globalConfig
                    .rememberPosition,
                onChanged: (value) async {
                  final config = context.read<ReadConfigProvider>();
                  await config.updateGlobalConfig(
                    config.globalConfig.copyWith(rememberPosition: value),
                  );
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.color_lens),
                title: const Text('阅读背景'),
                subtitle: Text(
                  _getBackgroundColorName(
                    context
                        .watch<ReadConfigProvider>()
                        .globalConfig
                        .backgroundColor,
                  ),
                ),
                onTap: () => _showBackgroundPicker(context),
              ),
              ListTile(
                leading: const Icon(Icons.image),
                title: const Text('阅读背景图片'),
                subtitle: Text(
                  context
                              .watch<ReadConfigProvider>()
                              .globalConfig
                              .backgroundImagePath !=
                          null
                      ? '已设置'
                      : '无',
                ),
                onTap: () async {
                  final picked = await FilePicker.pickFile(
                    type: FileType.custom,
                    allowedExtensions: ['jpg', 'jpeg', 'png', 'bmp', 'webp'],
                  );
                  if (!context.mounted) return;
                  if (picked?.path != null) {
                    context.read<ReadConfigProvider>().setBackgroundImagePath(
                      picked!.path,
                    );
                  }
                },
                trailing:
                    context
                            .watch<ReadConfigProvider>()
                            .globalConfig
                            .backgroundImagePath !=
                        null
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          context
                              .read<ReadConfigProvider>()
                              .clearBackgroundImage();
                        },
                      )
                    : null,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.animation),
                title: const Text('翻页动画'),
                subtitle: Text(
                  _getFlipStyleName(
                    context.watch<ReadConfigProvider>().globalConfig.flipStyle,
                  ),
                ),
                onTap: () => _showFlipStylePicker(context),
              ),
              ListTile(
                leading: const Icon(Icons.percent),
                title: const Text('进度显示'),
                subtitle: Text(
                  _getProgressDisplayName(
                    context
                        .watch<ReadConfigProvider>()
                        .globalConfig
                        .progressDisplay,
                  ),
                ),
                onTap: () => _showProgressDisplayPicker(context),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.image_search),
                title: const Text('\u6f2b\u753b\u9884\u52a0\u8f7d'),
                subtitle: Text(
                  '${context.watch<ReadConfigProvider>().mangaPreloadCount} \u9875\u56fe\u7247',
                ),
                onTap: () => _showMangaPreloadDialog(context),
              ),
            ],
          ),
          _buildSection(
            title: '书架设置',
            children: [
              ListTile(
                leading: const Icon(Icons.view_module),
                title: const Text('书架布局'),
                subtitle: Text(
                  context.read<BookshelfProvider>().viewMode ==
                          BookshelfView.grid
                      ? '网格'
                      : '列表',
                ),
                onTap: () => _showLayoutPicker(context),
              ),
              ListTile(
                leading: const Icon(Icons.sort),
                title: const Text('排序方式'),
                subtitle: Text(
                  _getSortName(context.watch<BookshelfProvider>().sortBy),
                ),
                onTap: () => _showSortPicker(context),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.grid_on),
                title: const Text('网格列数'),
                subtitle: Text(
                  '${context.watch<BookshelfProvider>().gridColumnCount} 列',
                ),
                onTap: () => _showGridColumnDialog(context),
              ),
            ],
          ),
          _buildSection(
            title: '数据管理',
            children: [
              ListTile(
                leading: const Icon(Icons.backup),
                title: const Text('备份数据'),
                subtitle: Text(isPrivateMode ? '仅备份隐私资料库' : '仅备份公共资料库'),
                onTap: () async {
                  try {
                    final db = context.read<AppDatabase>();
                    final success = await BackupService.backupData(db);
                    if (success && context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(const SnackBar(content: Text('备份成功')));
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text('备份失败: $e')));
                    }
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.restore),
                title: const Text('恢复数据'),
                subtitle: Text(isPrivateMode ? '将覆盖当前隐私资料库' : '将覆盖当前公共资料库'),
                onTap: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('恢复数据'),
                      content: Text(
                        isPrivateMode
                            ? '恢复将覆盖当前隐私资料库中的书籍、分组、书源、书签、替换规则、阅读记录与设置等数据；章节目录与正文缓存不受影响，目录会在打开书籍时重新抓取。确定继续？'
                            : '恢复将覆盖当前公共资料库中的书籍、分组、书源、书签、替换规则、阅读记录与设置等数据；章节目录与正文缓存不受影响，目录会在打开书籍时重新抓取。确定继续？',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('取消'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text(
                            '确定',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                    ),
                  );
                  if (confirm != true) return;
                  if (!context.mounted) return;

                  try {
                    final db = context.read<AppDatabase>();
                    final result = await BackupService.restoreData(db);
                    if (context.mounted) {
                      if (result == 'ok') {
                        // 刷新所有受恢复影响的界面状态。
                        // 在 await 前同步捕获各 Provider，避免跨异步间隙使用 context。
                        final bookshelfProvider = context
                            .read<BookshelfProvider>();
                        final bookSourceProvider = context
                            .read<BookSourceProvider>();
                        final replaceRuleProvider = context
                            .read<ReplaceRuleProvider>();
                        final ruleSubProvider = context.read<RuleSubProvider>();
                        final ttsProvider = context.read<TtsProvider>();
                        final rssProvider = context.read<RssProvider>();
                        final subscriptionProvider = context
                            .read<SubscriptionProvider>();
                        final readConfigProvider = context
                            .read<ReadConfigProvider>();
                        await bookshelfProvider.refreshBooks();
                        await Future.wait([
                          bookSourceProvider.loadSources(),
                          replaceRuleProvider.loadRules(),
                          ruleSubProvider.loadSubs(),
                          ttsProvider.loadVoices(),
                          rssProvider.loadSources(),
                          subscriptionProvider.loadSources(),
                        ]);
                        await readConfigProvider.load();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('数据恢复成功')),
                          );
                        }
                      } else if (result != '已取消') {
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: Text(result)));
                      }
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text('恢复失败: $e')));
                    }
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_forever, color: Colors.red),
                title: const Text('清空数据', style: TextStyle(color: Colors.red)),
                onTap: () => _showClearDataDialog(context),
              ),
            ],
          ),
          _buildSection(
            title: '缓存管理',
            children: [
              ListTile(
                leading: const Icon(Icons.storage),
                title: const Text('缓存统计'),
                subtitle: FutureBuilder<int>(
                  future: CacheDao(
                    context.read<AppDatabase>(),
                  ).getCachesCount(),
                  builder: (context, snapshot) {
                    final count = snapshot.data ?? 0;
                    return Text('$count 条缓存记录');
                  },
                ),
              ),
              ListTile(
                leading: const Icon(Icons.cleaning_services),
                title: const Text('清理临时书与过期缓存'),
                subtitle: const Text('按保留天数清理未加入书架书籍的正文/目录缓存'),
                onTap: () async {
                  final db = context.read<AppDatabase>();
                  final dao = CacheDao(db);
                  await dao.deleteExpiredCaches();
                  final prefs = await SharedPreferences.getInstance();
                  final days =
                      prefs.getInt(CacheDao.retentionDaysPrefKey) ??
                      CacheDao.defaultUnshelvedRetentionDays;
                  final deleted = await dao.deleteUnshelvedBookCaches(days);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          days <= 0
                              ? '临时书保留天数为"永不"，仅清理了带期限的过期缓存'
                              : '已清理 $deleted 条临时书缓存（保留 $days 天）',
                        ),
                      ),
                    );
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.schedule),
                title: const Text('临时书缓存保留天数'),
                subtitle: const Text(
                  '未加入书架的书籍：正文/目录缓存超过保留天数后自动清理；'
                  '在书架上的书籍不受影响',
                ),
                onTap: () => _showRetentionDaysDialog(context),
              ),
              ListTile(
                leading: const Icon(Icons.delete_sweep, color: Colors.orange),
                title: const Text(
                  '清除全部缓存',
                  style: TextStyle(color: Colors.orange),
                ),
                onTap: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('清除缓存'),
                      content: const Text('确定清除所有缓存？包括数据库缓存和文件缓存，下次阅读需要重新下载。'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('取消'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('确定'),
                        ),
                      ],
                    ),
                  );
                  if (confirm == true) {
                    if (!context.mounted) return;
                    final db = context.read<AppDatabase>();
                    await CacheDao(db).deleteAllCaches();
                    // 清理文件缓存
                    await _clearFileCache();
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(const SnackBar(content: Text('全部缓存已清除')));
                    }
                  }
                },
              ),
            ],
          ),
          _buildSection(
            title: '开发者选项',
            children: [
              SwitchListTile(
                secondary: const Icon(AppIcons.logs),
                title: const Text('关闭流程诊断'),
                subtitle: Text(
                  CloseDiagnostics.enabled
                      ? '已开启，独立于 DEBUG。建议重启后测试空闲关闭。\n${CloseDiagnostics.writerError == null ? CloseDiagnostics.filePath ?? '正在初始化诊断文件' : '诊断写入异常：${CloseDiagnostics.writerError}'}'
                      : '默认关闭；仅记录阶段、耗时和任务状态，不记录正文或认证信息。',
                ),
                value: CloseDiagnostics.enabled,
                onChanged: (value) async {
                  await CloseDiagnostics.setEnabled(value);
                  if (!context.mounted) return;
                  setState(() {});
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        value
                            ? (CloseDiagnostics.writerError == null
                                  ? '关闭流程诊断已开启；当前会话立即生效，重启可完整采集启动阶段'
                                  : '诊断通道异常：${CloseDiagnostics.writerError}')
                            : '关闭流程诊断已关闭',
                      ),
                    ),
                  );
                },
              ),
              SwitchListTile(
                secondary: const Icon(Icons.bug_report),
                title: const Text('调试模式'),
                subtitle: const Text('开启后按下方细分开关输出 debug 日志'),
                value: LogConfig.isDebugMode,
                onChanged: (value) async {
                  await LogConfig.setDebugMode(value);
                  if (!context.mounted) return;
                  setState(() {});
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(value ? '调试模式已开启' : '调试模式已关闭')),
                  );
                },
              ),
              if (LogConfig.isDebugMode) ...[
                const Divider(height: 1),
                ExpansionTile(
                  leading: const Icon(Icons.tune),
                  title: const Text('细分调试开关'),
                  subtitle: Text(
                    '已开启 ${DebugFlags.values().values.where((v) => v).length}/${DebugFlags.options.length} 项，按场景开启登录、网页 HTML、目录、正文、翻页等调试信息',
                  ),
                  initiallyExpanded: false,
                  childrenPadding: const EdgeInsets.only(bottom: 8),
                  children: [
                    ..._buildDebugFlagTiles(),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.restart_alt),
                      title: const Text('恢复默认调试开关'),
                      subtitle: const Text('保留搜索和阅读器基础日志，关闭高噪声 HTML/网络/JS 开关'),
                      onTap: () async {
                        await LogConfig.resetDebugFlags();
                        if (!context.mounted) return;
                        setState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('调试开关已恢复默认')),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ],
          ),
          _buildSection(
            title: '关于',
            children: [
              ListTile(
                leading: const Icon(Icons.info),
                title: const Text('版本'),
                subtitle: const Text(AppVersion.displayVersion),
              ),
              ListTile(
                leading: const Icon(Icons.code),
                title: const Text('技术栈'),
                subtitle: const Text('Flutter + Drift'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required List<Widget> children,
  }) {
    final moonColors = MoonThemeTokens.maybeOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: moonColors?.muted ?? Colors.grey[600],
            ),
          ),
        ),
        ...children,
        const Divider(),
      ],
    );
  }

  void _showAppAppearancePicker(BuildContext context) {
    final provider = context.read<ReadConfigProvider>();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('应用外观'),
        content: SizedBox(
          width: 480,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: AppVisualProfile.values.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, index) {
              final profile = AppVisualProfile.values[index];
              final isSelected = provider.appVisualProfile == profile;
              final profileColor = AppTheme.profileSeedColor(profile);
              return ListTile(
                selected: isSelected,
                selectedTileColor: Theme.of(ctx).colorScheme.secondaryContainer,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    AppTheme.layoutOf(ctx).controlRadius,
                  ),
                ),
                leading: Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: profileColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected
                          ? profileColor
                          : Theme.of(ctx).colorScheme.outlineVariant,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Icon(AppIcons.appearance, color: profileColor),
                ),
                title: Text(profile.displayName),
                subtitle: Text(
                  profile.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: isSelected
                    ? Icon(
                        AppIcons.selected,
                        color: Theme.of(ctx).colorScheme.primary,
                      )
                    : null,
                onTap: () async {
                  final saved = await _saveAppAppearance(
                    () => provider.setAppVisualProfile(profile),
                  );
                  if (saved && ctx.mounted) Navigator.pop(ctx);
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
        ],
      ),
    );
  }

  // 字体大小设置对话框
  void _showReadThemePresetPicker(BuildContext context) {
    final provider = context.read<ReadConfigProvider>();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('正文阅读主题'),
        content: SizedBox(
          width: 460,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: ReadThemePreset.presets.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, index) {
              final preset = ReadThemePreset.presets[index];
              final isSelected =
                  provider.globalConfig.backgroundColor ==
                      preset.backgroundColor &&
                  provider.globalConfig.textColor == preset.textColor;
              return ListTile(
                selected: isSelected,
                selectedTileColor: Colors.blue[50],
                leading: Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: preset.backgroundColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected
                          ? Theme.of(ctx).colorScheme.primary
                          : Colors.grey.shade300,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Text(
                    '\u6587',
                    style: TextStyle(
                      color: preset.textColor,
                      fontWeight: preset.fontBold
                          ? FontWeight.bold
                          : FontWeight.w500,
                    ),
                  ),
                ),
                title: Text(
                  preset.name,
                  style: TextStyle(
                    color: isSelected
                        ? Theme.of(ctx).colorScheme.primary
                        : null,
                    fontWeight: isSelected ? FontWeight.w600 : null,
                  ),
                ),
                subtitle: Text(
                  preset.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: isSelected
                    ? Icon(
                        AppIcons.selected,
                        color: Theme.of(ctx).colorScheme.primary,
                      )
                    : null,
                onTap: () async {
                  await provider.applyGlobalThemePreset(preset);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('\u53d6\u6d88'),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildDebugFlagTiles() {
    final tiles = <Widget>[];
    String? currentCategory;
    for (final option in DebugFlags.options) {
      if (currentCategory != option.category) {
        currentCategory = option.category;
        tiles.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              currentCategory,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color:
                    MoonThemeTokens.maybeOf(context)?.muted ?? Colors.grey[700],
              ),
            ),
          ),
        );
      }
      tiles.add(
        SwitchListTile(
          dense: true,
          secondary: Tooltip(
            message: option.tip,
            child: Icon(_debugFlagIcon(option.key), size: 20),
          ),
          title: Text(option.title),
          subtitle: Text(option.tip),
          value: DebugFlags.valueOf(option.key),
          onChanged: (value) async {
            await LogConfig.setDebugFlag(option.key, value);
            if (mounted) setState(() {});
          },
        ),
      );
    }
    return tiles;
  }

  IconData _debugFlagIcon(String key) {
    return switch (key) {
      DebugFlags.searchKey => Icons.search,
      DebugFlags.bookInfoKey => Icons.menu_book,
      DebugFlags.tocKey => Icons.list_alt,
      DebugFlags.networkKey => Icons.public,
      DebugFlags.webHtmlKey => Icons.html,
      DebugFlags.parserKey => Icons.article,
      DebugFlags.contentHtmlKey => Icons.description,
      DebugFlags.rawHtmlKey => Icons.storage,
      DebugFlags.ruleKey => Icons.rule,
      DebugFlags.jsKey => Icons.code,
      DebugFlags.webViewKey => Icons.web_asset,
      DebugFlags.loginKey => Icons.login,
      DebugFlags.readerKey => Icons.chrome_reader_mode,
      DebugFlags.pageFlipKey => Icons.swipe,
      DebugFlags.preloadKey => Icons.download_for_offline,
      DebugFlags.ttsKey => Icons.record_voice_over,
      DebugFlags.cacheKey => Icons.cached,
      _ => Icons.tune,
    };
  }

  void _showFontSizeDialog(BuildContext context) {
    final provider = context.read<ReadConfigProvider>();
    double size = provider.globalConfig.fontSize;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('字体大小'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${size.toInt()}'),
              Slider(
                value: size,
                min: AppFontSize.readerMin,
                max: AppFontSize.readerMax,
                divisions: 20,
                onChanged: (v) => setDialogState(() => size = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () {
                provider.updateGlobalConfig(
                  provider.globalConfig.copyWith(fontSize: size),
                );
                Navigator.pop(ctx);
              },
              child: const Text('确定'),
            ),
          ],
        ),
      ),
    );
  }

  // 行间距设置对话框
  void _showLineHeightDialog(BuildContext context) {
    final provider = context.read<ReadConfigProvider>();
    double height = provider.globalConfig.lineHeight;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('行间距'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(height.toStringAsFixed(1)),
              Slider(
                value: height,
                min: 1.0,
                max: 3.0,
                divisions: 20,
                onChanged: (v) => setDialogState(() => height = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () {
                provider.updateGlobalConfig(
                  provider.globalConfig.copyWith(lineHeight: height),
                );
                Navigator.pop(ctx);
              },
              child: const Text('确定'),
            ),
          ],
        ),
      ),
    );
  }

  // 段落间距设置对话框
  void _showParagraphSpacingDialog(BuildContext context) {
    final provider = context.read<ReadConfigProvider>();
    double spacing = provider.globalConfig.paragraphSpacing;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('段落间距'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(spacing.toStringAsFixed(1)),
              Slider(
                value: spacing,
                min: 0.0,
                max: 2.0,
                divisions: 20,
                onChanged: (v) => setDialogState(() => spacing = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () {
                provider.updateGlobalConfig(
                  provider.globalConfig.copyWith(paragraphSpacing: spacing),
                );
                Navigator.pop(ctx);
              },
              child: const Text('确定'),
            ),
          ],
        ),
      ),
    );
  }

  // 字间距设置对话框
  void _showLetterSpacingDialog(BuildContext context) {
    final provider = context.read<ReadConfigProvider>();
    double spacing = provider.globalConfig.letterSpacing;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('字间距'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(spacing.toStringAsFixed(1)),
              Slider(
                value: spacing,
                min: -1.0,
                max: 3.0,
                divisions: 40,
                onChanged: (v) => setDialogState(() => spacing = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () {
                provider.updateGlobalConfig(
                  provider.globalConfig.copyWith(letterSpacing: spacing),
                );
                Navigator.pop(ctx);
              },
              child: const Text('确定'),
            ),
          ],
        ),
      ),
    );
  }

  // 阅读背景预设选择
  void _showBackgroundPicker(BuildContext context) {
    final provider = context.read<ReadConfigProvider>();
    final presets = [
      ReaderColors.beige,
      ReaderColors.white,
      ReaderColors.lightGreen,
      ReaderColors.lightBlue,
      ReaderColors.lightOrange,
      ReaderColors.lightPurple,
    ];
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('阅读背景'),
        content: Wrap(
          spacing: 12,
          runSpacing: 12,
          children: presets.map((color) {
            final isSelected = provider.globalConfig.backgroundColor == color;
            return GestureDetector(
              onTap: () {
                provider.updateGlobalConfig(
                  provider.globalConfig.copyWith(backgroundColor: color),
                );
                Navigator.pop(ctx);
              },
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                  border: isSelected
                      ? Border.all(color: Colors.blue, width: 3)
                      : Border.all(color: Colors.grey.shade300),
                ),
              ),
            );
          }).toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
        ],
      ),
    );
  }

  // 翻页动画选择
  void _showFlipStylePicker(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('翻页动画'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children:
              const [
                PageFlipStyle.cover,
                PageFlipStyle.slide,
                PageFlipStyle.simulation,
                PageFlipStyle.scroll,
                PageFlipStyle.none,
              ].map((style) {
                return ListTile(
                  title: Text(_getFlipStyleName(style)),
                  onTap: () {
                    final config = context.read<ReadConfigProvider>();
                    config.updateGlobalConfig(
                      config.globalConfig.copyWith(flipStyle: style),
                    );
                    Navigator.pop(ctx);
                  },
                );
              }).toList(),
        ),
      ),
    );
  }

  // 进度显示方式选择
  void _showProgressDisplayPicker(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('进度显示'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: ProgressDisplay.values.map((display) {
            return ListTile(
              title: Text(_getProgressDisplayName(display)),
              onTap: () {
                final config = context.read<ReadConfigProvider>();
                config.updateGlobalConfig(
                  config.globalConfig.copyWith(progressDisplay: display),
                );
                Navigator.pop(ctx);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showMangaPreloadDialog(BuildContext context) {
    final provider = context.read<ReadConfigProvider>();
    var count = provider.mangaPreloadCount.clamp(0, 20).toInt();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('\u6f2b\u753b\u9884\u52a0\u8f7d'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                count == 0
                    ? '\u5173\u95ed\u9875\u5185\u9884\u52a0\u8f7d'
                    : '\u5f53\u524d\u9875\u524d\u540e\u5404 $count \u9875\u56fe\u7247',
              ),
              Slider(
                value: count.toDouble(),
                min: 0,
                max: 20,
                divisions: 20,
                label: '$count',
                onChanged: (value) {
                  setDialogState(() => count = value.round());
                },
              ),
              const Text(
                '\u8be5\u8bbe\u7f6e\u4ec5\u5f71\u54cd\u6f2b\u753b\u56fe\u7247\uff0c\u4e0d\u4f1a\u6539\u53d8\u5c0f\u8bf4\u6216\u89c6\u9891\u9884\u52a0\u8f7d\u3002',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('\u53d6\u6d88'),
            ),
            TextButton(
              onPressed: () async {
                await provider.setMangaPreloadCount(count);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('\u786e\u5b9a'),
            ),
          ],
        ),
      ),
    );
  }

  // 书架布局选择
  void _showLayoutPicker(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('书架布局'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.view_list),
              title: const Text('列表'),
              onTap: () {
                context.read<BookshelfProvider>().setViewMode(
                  BookshelfView.list,
                );
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.grid_view),
              title: const Text('网格'),
              onTap: () {
                context.read<BookshelfProvider>().setViewMode(
                  BookshelfView.grid,
                );
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  // 排序方式选择
  void _showSortPicker(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('排序方式'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('最近阅读'),
              onTap: () {
                context.read<BookshelfProvider>().setSortBy(
                  BookshelfSort.lastRead,
                );
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              title: const Text('书名'),
              onTap: () {
                context.read<BookshelfProvider>().setSortBy(BookshelfSort.name);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              title: const Text('添加时间'),
              onTap: () {
                context.read<BookshelfProvider>().setSortBy(
                  BookshelfSort.lastAdded,
                );
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              title: const Text('手动排序'),
              onTap: () {
                context.read<BookshelfProvider>().setSortBy(
                  BookshelfSort.manual,
                );
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  String _getBackgroundColorName(Color color) {
    return ReaderColors.getName(color) ?? '自定义';
  }

  String _getSortName(BookshelfSort sort) {
    switch (sort) {
      case BookshelfSort.lastRead:
        return '最近阅读';
      case BookshelfSort.name:
        return '书名';
      case BookshelfSort.lastAdded:
        return '添加时间';
      case BookshelfSort.manual:
        return '手动排序';
    }
  }

  String _getFlipStyleName(PageFlipStyle style) {
    switch (style) {
      case PageFlipStyle.none:
        return '无动画';
      case PageFlipStyle.slide:
        return '平移';
      case PageFlipStyle.scroll:
        return '滚动';
      case PageFlipStyle.cover:
        return '覆盖';
      case PageFlipStyle.simulation:
        return '仿真翻页';
    }
  }

  String _getProgressDisplayName(ProgressDisplay display) {
    switch (display) {
      case ProgressDisplay.pageNumber:
        return '页码';
      case ProgressDisplay.percentage:
        return '百分比';
    }
  }

  void _showGridColumnDialog(BuildContext context) {
    final provider = context.read<BookshelfProvider>();
    int columns = provider.gridColumnCount;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('网格列数'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$columns 列'),
              Slider(
                value: columns.toDouble(),
                min: 3,
                max: 10,
                divisions: 7,
                label: '$columns',
                onChanged: (v) => setDialogState(() => columns = v.round()),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () {
                provider.setGridColumnCount(columns);
                Navigator.pop(ctx);
              },
              child: const Text('确定'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showRetentionDaysDialog(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    final current =
        prefs.getInt(CacheDao.retentionDaysPrefKey) ??
        CacheDao.defaultUnshelvedRetentionDays;
    const options = <int, String>{
      0: '永不清理',
      1: '1 天',
      3: '3 天',
      7: '7 天',
      14: '14 天',
      30: '30 天',
    };
    if (!context.mounted) return;
    final selected = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('临时书缓存保留天数'),
        children: [
          for (final entry in options.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, entry.key),
              child: Row(
                children: [
                  Icon(
                    entry.key == current
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Text(entry.value),
                ],
              ),
            ),
        ],
      ),
    );
    if (selected == null || selected == current) return;
    await prefs.setInt(CacheDao.retentionDaysPrefKey, selected);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            selected <= 0 ? '临时书缓存将不再自动清理' : '临时书缓存将保留 ${options[selected]}',
          ),
        ),
      );
    }
  }

  void _showClearDataDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清空数据'),
        content: const Text('确定要清空所有数据吗？此操作不可恢复！'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () async {
              final db = context.read<AppDatabase>();
              Navigator.pop(context);
              try {
                await BackupService.clearAllData(db);
                // 刷新书架和分组
                if (context.mounted) {
                  await context.read<BookshelfProvider>().refreshBooks();
                }
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('所有数据已清空')));
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text('清空失败: $e')));
                }
              }
            },
            child: const Text('确定', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  /// 清理文件缓存目录（book_cache/）
  Future<void> _clearFileCache() async {
    try {
      final dir = Directory(PathUtils.cacheDir);
      if (await dir.exists()) {
        await for (final entity in dir.list()) {
          if (entity is File) {
            await entity.delete();
          }
        }
      }
    } catch (e) {
      // 忽略文件删除错误
    }
  }
}
