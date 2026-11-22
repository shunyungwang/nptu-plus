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
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: navItems.length,
              onReorderItem: (oldIndex, newIndex) {
                final next = [...navIds];
                next.insert(newIndex, next.removeAt(oldIndex));
                ref.read(navItemsProvider.notifier).save(next);
              },
              itemBuilder: (context, index) {
                final item = navItems[index];
                return ListTile(
                  key: ValueKey('nav-${item.id}'),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.cardPadding,
                  ),
                  leading: Icon(item.icon, size: AppDimensions.iconMedium),
                  title: Text(item.label, style: theme.textTheme.bodyMedium),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: navItems.length <= 1
                            ? null
                            : () => ref
                                  .read(navItemsProvider.notifier)
                                  .remove(item.id),
                        icon: Icon(
                          Icons.remove_circle_outline,
                          size: AppDimensions.iconMedium,
                          color: theme.colorScheme.error,
                        ),
                        tooltip: '從導覽列移除',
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
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Column(
              children: [
                if (navFull)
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
                            '導覽列已滿（$kMaxNavItems 個），請先移除一個項目再加入。',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (navAvailable.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDimensions.cardPadding,
                      vertical: AppSpacing.m,
                    ),
                    child: Text(
                      '所有項目都已加入導覽列。',
                      style: theme.textTheme.bodySmall,
                    ),
                  )
                else
                  for (var index = 0; index < navAvailable.length; index++) ...[
                    if (index > 0) const Divider(height: 1),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppDimensions.cardPadding,
                      ),
                      leading: Icon(
                        navAvailable[index].icon,
                        size: AppDimensions.iconMedium,
                      ),
                      title: Text(
                        navAvailable[index].label,
                        style: theme.textTheme.bodyMedium,
                      ),
                      trailing: TextButton(
                        onPressed: navFull
                            ? null
                            : () => ref
                                  .read(navItemsProvider.notifier)
                                  .add(navAvailable[index].id),
                        child: const Text('加入'),
                      ),
                    ),
                  ],
              ],
            ),
          ),

          const SizedBox(height: AppDimensions.sectionGap),
          AppSectionHeader(
            title: '常用功能',
            actionLabel: '重設',
            onAction: () => ref.read(quickActionsProvider.notifier).reset(),
          ),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: quickItems.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDimensions.cardPadding,
                      vertical: AppSpacing.m,
                    ),
                    child: Text(
                      '目前沒有常用功能，從下方清單加入。',
                      style: theme.textTheme.bodySmall,
                    ),
                  )
                : ReorderableListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    itemCount: quickItems.length,
                    onReorderItem: (oldIndex, newIndex) {
                      final next = [...quickIds];
                      next.insert(newIndex, next.removeAt(oldIndex));
                      ref.read(quickActionsProvider.notifier).save(next);
                    },
                    itemBuilder: (context, index) {
                      final item = quickItems[index];
                      return ListTile(
                        key: ValueKey('quick-${item.id}'),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppDimensions.cardPadding,
                        ),
                        leading: Icon(
                          item.icon,
                          size: AppDimensions.iconMedium,
                        ),
                        title: Text(
                          item.label,
                          style: theme.textTheme.bodyMedium,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: () => ref
                                  .read(quickActionsProvider.notifier)
                                  .save(
                                    quickIds
                                        .where((id) => id != item.id)
                                        .toList(),
                                  ),
                              icon: Icon(
                                Icons.remove_circle_outline,
                                size: AppDimensions.iconMedium,
                                color: theme.colorScheme.error,
                              ),
                              tooltip: '移除',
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
          ),

          const SizedBox(height: AppDimensions.sectionGap),
          const AppSectionHeader(title: '可加入常用功能'),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: quickAvailable.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDimensions.cardPadding,
                      vertical: AppSpacing.m,
                    ),
                    child: Text('所有項目都已加入。', style: theme.textTheme.bodySmall),
                  )
                : Column(
                    children: [
                      for (
                        var index = 0;
                        index < quickAvailable.length;
                        index++
                      ) ...[
                        if (index > 0) const Divider(height: 1),
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppDimensions.cardPadding,
                          ),
                          leading: Icon(
                            quickAvailable[index].icon,
                            size: AppDimensions.iconMedium,
                          ),
                          title: Text(
                            quickAvailable[index].label,
                            style: theme.textTheme.bodyMedium,
                          ),
                          trailing: TextButton(
                            onPressed: () => ref
                                .read(quickActionsProvider.notifier)
                                .save([...quickIds, quickAvailable[index].id]),
                            child: const Text('加入'),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
