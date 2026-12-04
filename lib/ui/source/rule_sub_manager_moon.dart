import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/entities/rule_sub.dart';
import '../../providers/rule_sub_provider.dart';
import '../theme/app_icons.dart';
import '../theme/moon_theme.dart';

/// 月隐山海下的书源配置订阅管理页。
///
/// 列表仍由 [RuleSubProvider] 驱动；本页只改变呈现和单项更新状态显示。
class MoonRuleSubManagerPage extends StatefulWidget {
  const MoonRuleSubManagerPage({super.key});

  @override
  State<MoonRuleSubManagerPage> createState() => _MoonRuleSubManagerPageState();
}

class _MoonRuleSubManagerPageState extends State<MoonRuleSubManagerPage> {
  @override
  Widget build(BuildContext context) {
    final colors = MoonRuleSubColors.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final narrow =
                constraints.maxWidth < MoonRuleSubLayout.narrowBreakpoint;
            return Padding(
              padding: EdgeInsets.fromLTRB(
                narrow ? 12 : 28,
                narrow ? 18 : 30,
                narrow ? 12 : 28,
                20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(colors, constraints.maxWidth),
                  SizedBox(height: narrow ? 16 : 24),
                  Expanded(
                    child: Consumer<RuleSubProvider>(
                      builder: (context, provider, _) =>
                          _buildSubscriptionPanel(
                            colors,
                            provider,
                            constraints.maxWidth,
                          ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(MoonRuleSubColors colors, double width) {
    final back = _GlassIconButton(
      icon: AppIcons.back,
      tooltip: '返回',
      colors: colors,
      onPressed: () => Navigator.of(context).maybePop(),
    );
    final title = Text(
      '书源订阅',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: colors.ink,
        fontSize: width < MoonRuleSubLayout.narrowBreakpoint ? 26 : 32,
        fontWeight: FontWeight.w600,
        height: 1.25,
      ),
    );
    final actions = Consumer<RuleSubProvider>(
      builder: (context, provider, _) => Wrap(
        spacing: 10,
        runSpacing: 8,
        children: [
          _GlassActionButton(
            icon: AppIcons.refresh,
            label: '更新全部订阅',
            colors: colors,
            onPressed: provider.isLoading ? null : () => _updateAll(provider),
            loading: provider.isLoading,
          ),
          _GlassActionButton(
            icon: AppIcons.add,
            label: '添加订阅',
            colors: colors,
            primary: true,
            onPressed: _addSubscription,
          ),
        ],
      ),
    );

    if (width < 560) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              back,
              const SizedBox(width: 12),
              Expanded(child: title),
            ],
          ),
          const SizedBox(height: 12),
          Align(alignment: Alignment.centerRight, child: actions),
        ],
      );
    }
    return Row(
      children: [
        back,
        const SizedBox(width: 14),
        Expanded(child: title),
        const SizedBox(width: 12),
        actions,
      ],
    );
  }

  Widget _buildSubscriptionPanel(
    MoonRuleSubColors colors,
    RuleSubProvider provider,
    double width,
  ) {
    final compact = width < 960;
    final narrow = width < MoonRuleSubLayout.narrowBreakpoint;
    return ClipRRect(
      borderRadius: BorderRadius.circular(MoonRuleSubLayout.tableRadius),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors.panel,
          ),
          border: Border.all(color: colors.edge),
          borderRadius: BorderRadius.circular(MoonRuleSubLayout.tableRadius),
        ),
        child: Column(
          children: [
            if (!narrow) _buildTableHeader(colors, compact),
            Expanded(
              child: provider.subs.isEmpty
                  ? _buildEmptyState(colors)
                  : narrow
                  ? _buildNarrowRows(colors, provider)
                  : _buildTableRows(colors, provider, compact),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTableHeader(
    MoonRuleSubColors colors,
    bool compact,
  ) => DecoratedBox(
    decoration: BoxDecoration(
      color: colors.header,
      border: Border(bottom: BorderSide(color: colors.line)),
    ),
    child: SizedBox(
      height: 45,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: compact
            ? Row(
                children: [
                  Expanded(child: _columnLabel('订阅名称', colors)),
                  SizedBox(width: 150, child: _columnLabel('最近更新时间', colors)),
                  SizedBox(width: 254, child: _columnLabel('状态与操作', colors)),
                ],
              )
            : Row(
                children: [
                  Expanded(flex: 3, child: _columnLabel('订阅名称', colors)),
                  Expanded(flex: 5, child: _columnLabel('订阅地址', colors)),
                  SizedBox(width: 176, child: _columnLabel('最近更新时间', colors)),
                  SizedBox(width: 284, child: _columnLabel('状态与操作', colors)),
                ],
              ),
      ),
    ),
  );

  Widget _columnLabel(String label, MoonRuleSubColors colors) => Text(
    label,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      color: colors.secondary,
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
  );

  Widget _buildTableRows(
    MoonRuleSubColors colors,
    RuleSubProvider provider,
    bool compact,
  ) => ListView.separated(
    itemCount: provider.subs.length,
    separatorBuilder: (_, _) => Divider(height: 1, color: colors.line),
    itemBuilder: (context, index) => compact
        ? _buildCompactRow(colors, provider, provider.subs[index])
        : _buildWideRow(colors, provider, provider.subs[index]),
  );

  Widget _buildWideRow(
    MoonRuleSubColors colors,
    RuleSubProvider provider,
    RuleSub sub,
  ) => SizedBox(
    height: 68,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(flex: 3, child: _sourceName(sub, colors, urlBelow: false)),
          Expanded(flex: 5, child: _url(sub, colors)),
          SizedBox(width: 176, child: _updateStatus(provider, sub, colors)),
          SizedBox(
            width: 284,
            child: _rowActions(provider, sub, colors, compact: false),
          ),
        ],
      ),
    ),
  );

  Widget _buildCompactRow(
    MoonRuleSubColors colors,
    RuleSubProvider provider,
    RuleSub sub,
  ) => SizedBox(
    height: 76,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(child: _sourceName(sub, colors, urlBelow: true)),
          SizedBox(width: 150, child: _updateStatus(provider, sub, colors)),
          SizedBox(
            width: 254,
            child: _rowActions(provider, sub, colors, compact: true),
          ),
        ],
      ),
    ),
  );

  Widget _buildNarrowRows(MoonRuleSubColors colors, RuleSubProvider provider) =>
      ListView.separated(
        padding: const EdgeInsets.all(10),
        itemCount: provider.subs.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final sub = provider.subs[index];
          return DecoratedBox(
            decoration: BoxDecoration(
              color: colors.idle.withValues(alpha: .35),
              border: Border.all(color: colors.line),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _sourceName(sub, colors, urlBelow: true),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Expanded(child: _updateStatus(provider, sub, colors)),
                      const SizedBox(width: 8),
                      _rowActions(provider, sub, colors, compact: true),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );

  Widget _sourceName(
    RuleSub sub,
    MoonRuleSubColors colors, {
    required bool urlBelow,
  }) => Padding(
    padding: EdgeInsets.only(right: urlBelow ? 8 : 12),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          sub.sourceName.isEmpty ? sub.sourceUrl : sub.sourceName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: colors.ink,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (urlBelow) ...[
          const SizedBox(height: 3),
          Text(
            sub.sourceUrl,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: colors.secondary, fontSize: 13),
          ),
        ],
      ],
    ),
  );

  Widget _url(RuleSub sub, MoonRuleSubColors colors) => Padding(
    padding: const EdgeInsets.only(right: 12),
    child: Text(
      sub.sourceUrl,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: colors.secondary, fontSize: 14),
    ),
  );

  Widget _updateStatus(
    RuleSubProvider provider,
    RuleSub sub,
    MoonRuleSubColors colors,
  ) {
    if (provider.isSourceUpdating(sub.sourceUrl)) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: colors.ink),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              '更新中…',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colors.ink, fontSize: 13),
            ),
          ),
        ],
      );
    }
    return Text(
      _formatLastUpdate(sub.lastUpdateTime),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: colors.secondary,
        fontSize: 14,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }

  Widget _rowActions(
    RuleSubProvider provider,
    RuleSub sub,
    MoonRuleSubColors colors, {
    required bool compact,
  }) {
    final updating = provider.isSourceUpdating(sub.sourceUrl);
    final switchWidth = compact ? 52.0 : 68.0;
    final updateWidth = compact ? 136.0 : 156.0;
    final iconSize = compact ? 36.0 : 40.0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: switchWidth,
          child: Semantics(
            label:
                '启用 ${sub.sourceName.isEmpty ? sub.sourceUrl : sub.sourceName}',
            child: Switch(
              key: ValueKey('rule-sub-toggle-${sub.sourceUrl}'),
              value: sub.enabled,
              onChanged: (enabled) => _toggleEnabled(sub, enabled),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              thumbColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.selected)
                    ? Colors.white
                    : colors.secondary,
              ),
              trackColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return const Color(0xFF436FC5);
                }
                return colors.field;
              }),
              trackOutlineColor: WidgetStatePropertyAll(colors.edge),
            ),
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: updateWidth,
          height: 36,
          child: _GlassActionButton(
            icon: AppIcons.refresh,
            label: updating ? '更新中…' : '更新此订阅',
            colors: colors,
            compact: true,
            onPressed: updating ? null : () => _updateOne(provider, sub),
            loading: updating,
          ),
        ),
        SizedBox(width: compact ? 4 : 6),
        SizedBox(
          width: iconSize,
          height: iconSize,
          child: _GlassIconButton(
            icon: AppIcons.delete,
            tooltip: '删除订阅',
            colors: colors,
            compact: true,
            onPressed: () => _confirmDelete(provider, sub),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(MoonRuleSubColors colors) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppIcons.subscriptions, size: 42, color: colors.secondary),
          const SizedBox(height: 14),
          Text(
            '暂无订阅源',
            style: TextStyle(
              color: colors.ink,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '添加书源订阅后，可从这里集中更新配置。',
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.secondary, fontSize: 14),
          ),
          const SizedBox(height: 18),
          _GlassActionButton(
            icon: AppIcons.add,
            label: '添加订阅',
            colors: colors,
            primary: true,
            onPressed: _addSubscription,
          ),
        ],
      ),
    ),
  );

  Future<void> _addSubscription() async {
    final colors = MoonRuleSubColors.of(context);
    final draft = await showDialog<_RuleSubDraft>(
      context: context,
      builder: (_) => _AddRuleSubDialog(colors: colors),
    );
    if (draft == null || !mounted) return;

    try {
      await context.read<RuleSubProvider>().addSub(
        draft.url,
        name: draft.name.isEmpty ? null : draft.name,
      );
      if (mounted) _showMessage('订阅已添加');
    } catch (error) {
      if (mounted) _showMessage('添加失败：$error');
    }
  }

  Future<void> _updateOne(RuleSubProvider provider, RuleSub sub) async {
    try {
      final count = await provider.updateFromSub(sub.sourceUrl);
      if (mounted) _showMessage('更新完成，导入 $count 个书源配置');
    } catch (error) {
      if (mounted) _showMessage('更新失败：$error');
    }
  }

  Future<void> _updateAll(RuleSubProvider provider) async {
    final enabledCount = provider.subs.where((sub) => sub.enabled).length;
    if (enabledCount == 0) {
      _showMessage('没有已启用的订阅');
      return;
    }
    final count = await provider.updateAllEnabled();
    if (mounted) _showMessage('全部更新结束，共导入 $count 个书源配置');
  }

  Future<void> _toggleEnabled(RuleSub sub, bool enabled) async {
    try {
      await context.read<RuleSubProvider>().toggleEnabled(
        sub.sourceUrl,
        enabled,
      );
    } catch (error) {
      if (mounted) _showMessage('切换状态失败：$error');
    }
  }

  Future<void> _confirmDelete(RuleSubProvider provider, RuleSub sub) async {
    final colors = MoonRuleSubColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteRuleSubDialog(sub: sub, colors: colors),
    );
    if (confirmed != true || !mounted) return;

    try {
      await provider.deleteSub(sub.sourceUrl);
      if (mounted) _showMessage('已删除订阅');
    } catch (error) {
      if (mounted) _showMessage('删除失败：$error');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

String _formatLastUpdate(int milliseconds) {
  if (milliseconds <= 0) return '从未更新';
  final date = DateTime.fromMillisecondsSinceEpoch(milliseconds);
  String two(int value) => value.toString().padLeft(2, '0');
  return '${date.year}-${two(date.month)}-${two(date.day)} '
      '${two(date.hour)}:${two(date.minute)}';
}

class _GlassActionButton extends StatelessWidget {
  const _GlassActionButton({
    required this.icon,
    required this.label,
    required this.colors,
    required this.onPressed,
    this.primary = false,
    this.loading = false,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final MoonRuleSubColors colors;
  final VoidCallback? onPressed;
  final bool primary;
  final bool loading;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final foreground = colors.ink;
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: loading
          ? SizedBox(
              width: compact ? 15 : 17,
              height: compact ? 15 : 17,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: foreground,
              ),
            )
          : Icon(icon, size: compact ? 16 : 18),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        foregroundColor: foreground,
        backgroundColor: primary ? colors.selected : colors.idle,
        disabledForegroundColor: foreground.withValues(alpha: .58),
        disabledBackgroundColor: (primary ? colors.selected : colors.idle)
            .withValues(alpha: .48),
        side: BorderSide(color: primary ? colors.selectedEdge : colors.edge),
        padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 14),
        minimumSize: Size(compact ? 0 : 0, compact ? 36 : 44),
        tapTargetSize: compact
            ? MaterialTapTargetSize.shrinkWrap
            : MaterialTapTargetSize.padded,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MoonRuleSubLayout.controlRadius),
        ),
        textStyle: TextStyle(
          fontSize: compact ? 13 : 14,
          fontWeight: FontWeight.w600,
        ),
        alignment: Alignment.center,
      ),
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    required this.icon,
    required this.tooltip,
    required this.colors,
    required this.onPressed,
    this.compact = false,
  });

  final IconData icon;
  final String tooltip;
  final MoonRuleSubColors colors;
  final VoidCallback? onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: compact ? 36 : 44,
    height: compact ? 36 : 44,
    child: IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: compact ? 18 : 20),
      style: IconButton.styleFrom(
        foregroundColor: colors.ink,
        backgroundColor: colors.idle,
        disabledForegroundColor: colors.secondary,
        side: BorderSide(color: colors.edge),
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MoonRuleSubLayout.controlRadius),
        ),
      ),
    ),
  );
}

class _RuleSubDraft {
  const _RuleSubDraft({required this.name, required this.url});
  final String name;
  final String url;
}

class _AddRuleSubDialog extends StatefulWidget {
  const _AddRuleSubDialog({required this.colors});
  final MoonRuleSubColors colors;

  @override
  State<_AddRuleSubDialog> createState() => _AddRuleSubDialogState();
}

class _AddRuleSubDialogState extends State<_AddRuleSubDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _urlController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _GlassDialogFrame(
    colors: widget.colors,
    maxWidth: 560,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final inline = constraints.maxWidth >= 460;
        return Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(AppIcons.add, color: widget.colors.ink),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '添加订阅',
                      style: TextStyle(
                        color: widget.colors.ink,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  _GlassIconButton(
                    icon: AppIcons.close,
                    tooltip: '关闭',
                    colors: widget.colors,
                    compact: true,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _formRow(
                label: '订阅名称',
                inline: inline,
                child: TextFormField(
                  controller: _nameController,
                  textInputAction: TextInputAction.next,
                  decoration: _fieldDecoration(
                    widget.colors,
                    hint: '可留空，自动使用网址域名',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _formRow(
                label: '订阅地址',
                inline: inline,
                child: TextFormField(
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.done,
                  maxLines: 1,
                  decoration: _fieldDecoration(
                    widget.colors,
                    hint: '请输入以 http 或 https 开头的订阅地址',
                  ),
                  validator: _validateUrl,
                  onFieldSubmitted: (_) => _submit(),
                ),
              ),
              const SizedBox(height: 22),
              OverflowBar(
                alignment: MainAxisAlignment.end,
                spacing: 10,
                overflowSpacing: 8,
                children: [
                  _dialogButton(
                    label: '取消',
                    colors: widget.colors,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  _dialogButton(
                    label: '确定',
                    colors: widget.colors,
                    primary: true,
                    onPressed: _submit,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    ),
  );

  Widget _formRow({
    required String label,
    required bool inline,
    required Widget child,
  }) {
    final labelWidget = Text(
      label,
      style: TextStyle(color: widget.colors.ink, fontWeight: FontWeight.w600),
    );
    if (!inline) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [labelWidget, const SizedBox(height: 6), child],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(width: 84, child: labelWidget),
        const SizedBox(width: 12),
        Expanded(child: child),
      ],
    );
  }

  String? _validateUrl(String? value) {
    final input = value?.trim() ?? '';
    if (input.isEmpty) return '请输入订阅地址';
    final uri = Uri.tryParse(input);
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      return '请输入有效的 HTTP 或 HTTPS 地址';
    }
    return null;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      _RuleSubDraft(
        name: _nameController.text.trim(),
        url: _urlController.text.trim(),
      ),
    );
  }
}

class _DeleteRuleSubDialog extends StatelessWidget {
  const _DeleteRuleSubDialog({required this.sub, required this.colors});
  final RuleSub sub;
  final MoonRuleSubColors colors;

  @override
  Widget build(BuildContext context) => _GlassDialogFrame(
    colors: colors,
    maxWidth: 360,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(AppIcons.warning, color: colors.warning),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '确认删除',
                style: TextStyle(
                  color: colors.ink,
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          '确定要删除“${sub.sourceName}”吗？已导入的书源不会被删除。',
          style: TextStyle(color: colors.secondary, fontSize: 15, height: 1.5),
        ),
        const SizedBox(height: 22),
        OverflowBar(
          alignment: MainAxisAlignment.end,
          spacing: 10,
          overflowSpacing: 8,
          children: [
            _dialogButton(
              label: '取消',
              colors: colors,
              onPressed: () => Navigator.of(context).pop(false),
            ),
            _dialogButton(
              label: '删除',
              colors: colors,
              primary: true,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ],
    ),
  );
}

class _GlassDialogFrame extends StatelessWidget {
  const _GlassDialogFrame({
    required this.colors,
    required this.maxWidth,
    required this.child,
  });
  final MoonRuleSubColors colors;
  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors.dialog,
          ),
          border: Border.all(color: colors.dialogEdge),
          borderRadius: BorderRadius.circular(MoonRuleSubLayout.dialogRadius),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(MoonRuleSubLayout.dialogRadius),
          clipBehavior: Clip.antiAlias,
          child: Padding(padding: const EdgeInsets.all(22), child: child),
        ),
      ),
    ),
  );
}

Widget _dialogButton({
  required String label,
  required MoonRuleSubColors colors,
  required VoidCallback onPressed,
  bool primary = false,
}) => OutlinedButton(
  onPressed: onPressed,
  style: OutlinedButton.styleFrom(
    foregroundColor: colors.ink,
    backgroundColor: primary ? colors.selected : colors.idle,
    side: BorderSide(color: primary ? colors.selectedEdge : colors.edge),
    minimumSize: const Size(96, 42),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(MoonRuleSubLayout.controlRadius),
    ),
  ),
  child: Text(label),
);

InputDecoration _fieldDecoration(
  MoonRuleSubColors colors, {
  required String hint,
}) {
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(MoonRuleSubLayout.controlRadius),
    borderSide: BorderSide(color: colors.edge),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: colors.secondary),
    filled: true,
    fillColor: colors.field,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    enabledBorder: border,
    border: border,
    focusedBorder: border.copyWith(
      borderSide: BorderSide(color: colors.focus, width: 2),
    ),
    errorBorder: border.copyWith(
      borderSide: const BorderSide(color: Color(0xFFFFB4AB)),
    ),
    focusedErrorBorder: border.copyWith(
      borderSide: const BorderSide(color: Color(0xFFFFB4AB), width: 2),
    ),
  );
}
