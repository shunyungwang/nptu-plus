/// 介面配置：自訂底部導覽項目與首頁「常用功能」。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_surfaces.dart';
import 'layout_catalog.dart';
import 'layout_preferences.dart';

class LayoutSettingsPage extends ConsumerWidget {
  const LayoutSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final navIds = ref.watch(navItemsProvider);
    final navItems = [
      for (final id in navIds)
        if (destinationById(id) != null) destinationById(id)!,
    ];
    final navAvailable = kDestinations
        .where((item) => !navIds.contains(item.id))
        .toList();
    final navFull = navItems.length >= kMaxNavItems;

    final quickIds = ref.watch(quickActionsProvider);
    final quickItems = [
      for (final id in quickIds)
        if (destinationById(id) != null) destinationById(id)!,
    ];
    final quickAvailable = kDestinations
        .where((item) => !quickIds.contains(item.id))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('導覽列與常用功能'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
          // 用 go() 會把路由疊成只剩設定頁，設定頁就沒有返回鍵了。
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(kRouteSettings),
        ),
      ),
      body: ListView(
        padding: AppDimensions.pageInsets,
        children: [
          AppSectionHeader(
            title: '底部導覽',
            actionLabel: '重設',
            onAction: () => ref.read(navItemsProvider.notifier).reset(),
          ),
          _SelectedList(
            keyPrefix: 'nav',
            items: navItems,
            removeTooltip: '從導覽列移除',
            canRemove: navItems.length > 1,
            onReorder: (oldIndex, newIndex) {
              final next = [...navIds];
              next.insert(newIndex, next.removeAt(oldIndex));
              ref.read(navItemsProvider.notifier).save(next);
            },
            onRemove: (id) => ref.read(navItemsProvider.notifier).remove(id),
          ),
          const SizedBox(height: AppSpacing.xs),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '最多 $kMaxNavItems 個，長按右側把手可調整順序；要換項目時先移除一個再加入。',
              style: theme.textTheme.bodySmall,
            ),
          ),

          const SizedBox(height: AppDimensions.sectionGap),
          const AppSectionHeader(title: '可加入導覽列'),
          _AvailableList(
            items: navAvailable,
            emptyText: '所有項目都已加入導覽列。',
            notice: navFull ? '導覽列已滿（$kMaxNavItems 個），請先移除一個項目再加入。' : null,
            canAdd: !navFull,
            onAdd: (id) => ref.read(navItemsProvider.notifier).add(id),
          ),

          const SizedBox(height: AppDimensions.sectionGap),
          AppSectionHeader(
            title: '常用功能',
            actionLabel: '重設',
            onAction: () => ref.read(quickActionsProvider.notifier).reset(),
          ),
          _SelectedList(
            keyPrefix: 'quick',
            items: quickItems,
            removeTooltip: '移除',
            canRemove: true,
            emptyText: '目前沒有常用功能，從下方清單加入。',
            onReorder: (oldIndex, newIndex) {
              final next = [...quickIds];
              next.insert(newIndex, next.removeAt(oldIndex));
              ref.read(quickActionsProvider.notifier).save(next);
            },
            onRemove: (id) => ref
                .read(quickActionsProvider.notifier)
                .save(quickIds.where((e) => e != id).toList()),
          ),

          const SizedBox(height: AppDimensions.sectionGap),
          const AppSectionHeader(title: '可加入常用功能'),
          _AvailableList(
            items: quickAvailable,
            emptyText: '所有項目都已加入。',
            canAdd: true,
            onAdd: (id) =>
                ref.read(quickActionsProvider.notifier).save([...quickIds, id]),
          ),
        ],
      ),
    );
  }
}

/// 已選項目清單：可拖曳排序與移除。[emptyText] 為 null 時不顯示空狀態。
class _SelectedList extends StatelessWidget {
  const _SelectedList({
    required this.keyPrefix,
    required this.items,
    required this.removeTooltip,
    required this.canRemove,
    required this.onReorder,
    required this.onRemove,
    this.emptyText,
  });

  final String keyPrefix;
  final List<AppDestination> items;
  final String removeTooltip;
  final bool canRemove;
  final String? emptyText;
  final void Function(int oldIndex, int newIndex) onReorder;
  final void Function(String id) onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final empty = emptyText;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: items.isEmpty && empty != null
          ? _EmptyHint(empty)
          : ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: items.length,
              onReorderItem: onReorder,
              itemBuilder: (context, index) {
                final item = items[index];
                return ListTile(
                  key: ValueKey('$keyPrefix-${item.id}'),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.cardPadding,
                  ),
                  leading: Icon(item.icon, size: AppDimensions.iconMedium),
                  title: Text(item.label, style: theme.textTheme.bodyMedium),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: canRemove ? () => onRemove(item.id) : null,
                        icon: Icon(
                          Icons.remove_circle_outline,
                          size: AppDimensions.iconMedium,
                          color: theme.colorScheme.error,
                        ),
                        tooltip: removeTooltip,
                      ),
                      ReorderableDragStartListener(
                        index: index,
                        child: const Icon(Icons.drag_handle),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

/// 尚未加入的項目清單，每列附「加入」按鈕；[notice] 不為 null 時顯示在最上方。
class _AvailableList extends StatelessWidget {
  const _AvailableList({
    required this.items,
    required this.emptyText,
    required this.canAdd,
    required this.onAdd,
    this.notice,
  });

  final List<AppDestination> items;
  final String emptyText;
  final String? notice;
  final bool canAdd;
  final void Function(String id) onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noticeText = notice;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        children: [
          if (noticeText != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppDimensions.cardPadding,
                AppSpacing.s,
                AppDimensions.cardPadding,
                AppSpacing.xs,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: AppDimensions.iconSmall,
                    color: theme.colorScheme.error,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      noticeText,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (items.isEmpty)
            _EmptyHint(emptyText)
          else
            for (var index = 0; index < items.length; index++) ...[
              if (index > 0) const Divider(height: 1),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppDimensions.cardPadding,
                ),
                leading: Icon(
                  items[index].icon,
                  size: AppDimensions.iconMedium,
                ),
                title: Text(
                  items[index].label,
                  style: theme.textTheme.bodyMedium,
                ),
                trailing: TextButton(
                  onPressed: canAdd ? () => onAdd(items[index].id) : null,
                  child: const Text('加入'),
                ),
              ),
            ],
        ],
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.cardPadding,
        vertical: AppSpacing.m,
      ),
      child: Text(text, style: Theme.of(context).textTheme.bodySmall),
    );
  }
}
