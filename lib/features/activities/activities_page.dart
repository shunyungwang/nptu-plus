/// 活動報名：以公告頁的呈現方式列出校內活動。
///
/// 資料爬取自校方公開的活動報名系統，不需要校務帳密；點一筆活動會用
/// 系統瀏覽器開啟校方詳情頁，報名程序仍由校方頁面處理。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_surfaces.dart';
import '../../data/datasources/nptu_activity_api.dart';
import '../student_data_providers.dart';

class ActivitiesPage extends ConsumerStatefulWidget {
  const ActivitiesPage({super.key});

  @override
  ConsumerState<ActivitiesPage> createState() => _ActivitiesPageState();
}

class _ActivitiesPageState extends ConsumerState<ActivitiesPage> {
  List<NptuActivity>? _items;
  String? _error;
  bool _loading = false;
  _ActivityFilter _filter = _ActivityFilter.all;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('活動報名'),
        actions: [
          IconButton(
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
            tooltip: '重新載入',
          ),
          IconButton(
            onPressed: () => _open(
              context,
              AppConstants.activitySiteUrl,
              fallback: '已複製活動報名網址',
            ),
            icon: const Icon(Icons.open_in_new),
            tooltip: '開啟活動報名網站',
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    final items = _items;
    if (items == null) {
      return Column(
        children: [
          _FilterBar(filter: _filter, onPick: _pickFilter),
          Expanded(
            child: _error == null
                ? const AppLoadingView(message: '正在載入活動')
                : AppErrorView(message: _error!, onRetry: _load),
          ),
        ],
      );
    }

    final visible = _visible(items);
    return Column(
      children: [
        _FilterBar(filter: _filter, onPick: _pickFilter),
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: AppDimensions.pageInsets,
              children: [
                if (_error != null) ...[
                  AppCard(
                    child: Text(
                      _error!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s),
                ],
                if (visible.isEmpty)
                  const AppCard(
                    child: AppEmptyView(
                      icon: Icons.how_to_reg_outlined,
                      title: '目前沒有符合條件的活動',
                      message: '可切換其他狀態，或下拉重新整理。',
                    ),
                  )
                else
                  ..._activityCards(context, visible),
                const SizedBox(height: AppDimensions.sectionGap),
                Center(
                  child: Text(
                    '資料來自校內活動報名系統，以校方公告為準',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _activityCards(BuildContext context, List<NptuActivity> items) =>
      [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: AppDimensions.itemGap),
            child: _ActivityCard(
              item: item,
              onOpenDetail: item.detailUrl.isEmpty
                  ? null
                  : () => _open(context, item.detailUrl),
              onSignup: item.canRegister
                  ? () => _open(context, item.signupUrl)
                  : null,
            ),
          ),
      ];

  void _pickFilter(_ActivityFilter filter) {
    if (filter == _filter) return;
    setState(() => _filter = filter);
  }

  List<NptuActivity> _visible(List<NptuActivity> items) => switch (_filter) {
    _ActivityFilter.all => items,
    _ActivityFilter.open =>
      items.where((item) => item.canRegister).toList(growable: false),
    _ActivityFilter.closed =>
      items.where((item) => !item.canRegister).toList(growable: false),
  };

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await ref.read(activityApiProvider).fetch();
      if (!mounted) return;
      setState(() => _items = items);
    } on Failure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (_) {
      if (mounted) setState(() => _error = '活動資料載入失敗，請稍後再試。');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(
    BuildContext context,
    String url, {
    String fallback = '無法開啟連結，已複製網址',
  }) async {
    final uri = Uri.tryParse(url);
    var opened = false;
    if (uri != null) {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        opened = false;
      }
    }
    if (opened || !context.mounted) return;
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$fallback：$url')));
  }
}

enum _ActivityFilter { all, open, closed }

extension on _ActivityFilter {
  String get label => switch (this) {
    _ActivityFilter.all => '全部',
    _ActivityFilter.open => '報名中',
    _ActivityFilter.closed => '已截止',
  };
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.filter, required this.onPick});

  final _ActivityFilter filter;
  final ValueChanged<_ActivityFilter> onPick;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.l),
        children: [
          for (final item in _ActivityFilter.values)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: Center(
                child: ChoiceChip(
                  label: Text(item.label),
                  selected: item == filter,
                  showCheckmark: false,
                  onSelected: (_) => onPick(item),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({required this.item, this.onOpenDetail, this.onSignup});

  final NptuActivity item;
  final VoidCallback? onOpenDetail;
  final VoidCallback? onSignup;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  item.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              _StatusPill(item: item),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          _DetailRow(label: '報名對象', value: item.target),
          _DetailRow(label: '主辦單位', value: item.organizer),
          _DetailRow(
            label: '錄(備)取人數',
            value: '${item.admittedLabel}\n${item.waitingLabel}',
          ),
          _DetailRow(label: '活動起迄日期', value: item.activityRange),
          _DetailRow(label: '報名起迄日期', value: item.registrationRange),
          if (onOpenDetail != null || onSignup != null) ...[
            const SizedBox(height: AppSpacing.s),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (onOpenDetail != null)
                  TextButton(
                    onPressed: onOpenDetail,
                    child: const Text('活動詳情'),
                  ),
                if (onOpenDetail != null && onSignup != null)
                  const SizedBox(width: AppSpacing.xs),
                if (onSignup != null)
                  FilledButton(onPressed: onSignup, child: const Text('我要報名')),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.item});

  final NptuActivity item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (background, foreground) = item.canRegister
        ? (scheme.primaryContainer, scheme.onPrimaryContainer)
        : item.status == '已額滿'
        ? (scheme.errorContainer, scheme.onErrorContainer)
        : (scheme.surfaceContainerHighest, scheme.onSurfaceVariant);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        item.canRegister ? '報名中' : item.status,
        style: theme.textTheme.labelSmall?.copyWith(color: foreground),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.s),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}
