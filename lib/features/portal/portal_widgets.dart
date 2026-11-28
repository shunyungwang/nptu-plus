/// 校務資訊系統入口頁的原生元件：功能分類方塊與功能按鈕。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_surfaces.dart';
import '../../data/datasources/webforms_portal_api.dart';
import 'portal_quick_access.dart';

/// 依分類名稱挑一個意義相近的圖示。
IconData iconForGroup(String title) {
  const rules = <(String, IconData)>[
    ('健康', Icons.health_and_safety_outlined),
    ('傳染', Icons.health_and_safety_outlined),
    ('個人資料', Icons.badge_outlined),
    ('學務', Icons.edit_note_outlined),
    ('選課', Icons.how_to_reg_outlined),
    ('畢業', Icons.school_outlined),
    ('查詢', Icons.manage_search_outlined),
    ('申請', Icons.assignment_outlined),
    ('教學評量', Icons.rate_review_outlined),
    ('場地', Icons.meeting_room_outlined),
    ('電腦', Icons.computer_outlined),
    ('宿舍', Icons.apartment_outlined),
    ('社團', Icons.groups_outlined),
    ('服務學習', Icons.volunteer_activism_outlined),
    ('獎助', Icons.savings_outlined),
    ('賃居', Icons.home_work_outlined),
    ('車', Icons.directions_car_outlined),
    ('證照', Icons.workspace_premium_outlined),
    ('勞僱', Icons.work_history_outlined),
    ('學習履歷', Icons.folder_special_outlined),
    ('課程地圖', Icons.radar_outlined),
    ('實習', Icons.business_center_outlined),
    ('問卷', Icons.poll_outlined),
    ('應用系統', Icons.apps_outlined),
    ('離校', Icons.logout_outlined),
    ('意見', Icons.chat_bubble_outline),
    ('投票', Icons.how_to_vote_outlined),
    ('報修', Icons.build_outlined),
  ];
  for (final rule in rules) {
    if (title.contains(rule.$1)) return rule.$2;
  }
  return Icons.widgets_outlined;
}

/// 功能分類方塊：兩欄格狀，點一個方塊展開該類的所有功能。
class PortalMenuGrid extends StatelessWidget {
  const PortalMenuGrid({
    super.key,
    required this.groups,
    required this.onOpenGroup,
  });

  final List<PortalMenuGroup> groups;
  final ValueChanged<PortalMenuGroup> onOpenGroup;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = AppDimensions.itemGap;
        final width = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final group in groups)
              SizedBox(
                width: width,
                child: AppCard(
                  padding: EdgeInsets.zero,
                  child: InkWell(
                    onTap: () => onOpenGroup(group),
                    child: Padding(
                      padding: const EdgeInsets.all(AppDimensions.cardPadding),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              borderRadius: BorderRadius.circular(AppRadius.md),
                            ),
                            child: Icon(
                              iconForGroup(group.title),
                              size: AppDimensions.iconMedium,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.m),
                          Text(
                            group.title,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${group.entries.length} 項功能',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 一個分類裡的所有功能（底部面板）。
Future<void> showMenuGroupSheet(
  BuildContext context,
  PortalMenuGroup group,
  ValueChanged<PortalMenuEntry> onOpen,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      final scheme = theme.colorScheme;
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        builder: (context, controller) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppDimensions.pagePadding,
                0,
                AppDimensions.pagePadding,
                AppSpacing.m,
              ),
              child: Row(
                children: [
                  Icon(iconForGroup(group.title), color: scheme.primary),
                  const SizedBox(width: AppSpacing.s),
                  Expanded(
                    child: Text(
                      group.title,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  Text(
                    '${group.entries.length} 項',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.pagePadding,
                  0,
                  AppDimensions.pagePadding,
                  AppDimensions.pageBottomPadding,
                ),
                itemCount: group.entries.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppDimensions.itemGap),
                itemBuilder: (context, index) => PortalModuleTile(
                  entry: group.entries[index],
                  trailing: PortalPinButton(entry: group.entries[index]),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    onOpen(group.entries[index]);
                  },
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// 單一功能按鈕：代碼標籤 + 名稱。
class PortalModuleTile extends StatelessWidget {
  const PortalModuleTile({
    super.key,
    required this.entry,
    required this.onTap,
    this.subtitle,
    this.trailing,
  });

  final PortalMenuEntry entry;
  final VoidCallback onTap;
  final String? subtitle;

  /// 右側元件，預設是箭頭；功能清單會換成快速存取的星號。
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.cardPadding,
            vertical: AppSpacing.m,
          ),
          child: Row(
            children: [
              if (entry.code.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(
                    entry.code,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.m),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.title, style: theme.textTheme.bodyMedium),
                    if (subtitle != null)
                      Text(subtitle!, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              trailing ??
                  Icon(
                    Icons.chevron_right,
                    size: AppDimensions.iconSmall,
                    color: scheme.outline,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 功能右側的星號：加入或移除快速存取。
class PortalPinButton extends ConsumerWidget {
  const PortalPinButton({super.key, required this.entry});

  final PortalMenuEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pinned = ref.watch(
      portalQuickAccessProvider.select(
        (items) => items.any((item) => samePortalEntry(item, entry)),
      ),
    );
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      onPressed: () =>
          ref.read(portalQuickAccessProvider.notifier).toggle(entry),
      icon: Icon(
        pinned ? Icons.star : Icons.star_border,
        size: AppDimensions.iconMedium,
        color: pinned ? scheme.primary : scheme.outline,
      ),
      tooltip: pinned ? '從快速存取移除' : '加入快速存取',
      visualDensity: VisualDensity.compact,
    );
  }
}
