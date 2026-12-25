/// 首頁：以「今天要用到的資訊」為優先的資訊層級。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/student_data_providers.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/course_format.dart';
import '../../core/utils/period_format.dart';
import '../../core/widgets/app_surfaces.dart';
import '../layout/layout_catalog.dart';
import '../layout/layout_preferences.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key, this.now});

  /// 固定「今天」用；正式執行時為 null，代表取系統時間。
  /// 截圖測試需要固定日期，否則畫面會隨執行時間變動。
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = ref.watch(profileProvider);
    final now = this.now ?? DateTime.now();
    final weekday = now.weekday;
    final quickActions = [
      for (final id in ref.watch(quickActionsProvider))
        if (destinationById(id) != null) destinationById(id)!,
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('首頁'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: '個人資料',
            onPressed: () => context.go(kRouteProfile),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: '設定',
            onPressed: () => context.go(kRouteSettings),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(coursesProvider);
          ref.invalidate(announcementsProvider);
          ref.invalidate(profileProvider);
        },
        child: ListView(
          padding: AppDimensions.pageInsets,
          children: [
            // ---- 招呼與日期（純文字，不用卡片） ----
            Text(_greeting(now), style: theme.textTheme.bodySmall),
            const SizedBox(height: AppDimensions.tightGap),
            profile.maybeWhen(
              data: (student) => Text(
                student.name.isEmpty ? '同學' : student.name,
                style: theme.textTheme.headlineSmall,
              ),
              orElse: () => Text('同學', style: theme.textTheme.headlineSmall),
            ),
            const SizedBox(height: AppDimensions.tightGap),
            Text(_dateLabel(now), style: theme.textTheme.bodySmall),

            const SizedBox(height: AppDimensions.sectionGap),
            const AppSectionHeader(title: '今日課程'),
            _TodayCourses(weekday: weekday),

            const SizedBox(height: AppDimensions.sectionGap),
            AppSectionHeader(
              title: '最新公告',
              actionLabel: '查看全部',
              onAction: () => context.go(kRouteAnnouncements),
            ),
            const _LatestAnnouncement(),

            const SizedBox(height: AppDimensions.sectionGap),
            const AppSectionHeader(title: '常用功能'),
            _QuickActionsCard(items: quickActions),
          ],
        ),
      ),
    );
  }
}

/// 首頁「今日課程」卡片：只列出星期符合 [weekday] 的課，依節次排序。
class _TodayCourses extends ConsumerWidget {
  const _TodayCourses({required this.weekday});

  final int weekday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(coursesProvider)
        .when(
          loading: () => const AppCard(
            child: SizedBox(
              height: 64,
              child: AppLoadingView(message: '正在載入課程'),
            ),
          ),
          error: (_, _) => AppCard(
            child: _InlineMessage(
              text: '課程載入失敗，請下拉重新整理。',
              onRetry: () => ref.invalidate(coursesProvider),
            ),
          ),
          data: (items) {
            final today = items
                .where(
                  (course) => RegExp(r'\d+')
                      .allMatches(course['weekday'] ?? '')
                      .any(
                        (match) =>
                            int.tryParse(match.group(0) ?? '') == weekday,
                      ),
                )
                .toList();
            if (today.isEmpty) {
              return const AppCard(child: _InlineMessage(text: '今天沒有排定課程'));
            }
            today.sort(
              (a, b) => (a['period'] ?? '').compareTo(b['period'] ?? ''),
            );
            return AppCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Column(
                children: [
                  for (var index = 0; index < today.length; index++) ...[
                    if (index > 0) const Divider(height: 1),
                    _CourseRow(course: today[index]),
                  ],
                ],
              ),
            );
          },
        );
  }
}

/// 首頁「最新公告」卡片：只顯示第一則。
class _LatestAnnouncement extends ConsumerWidget {
  const _LatestAnnouncement();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return ref
        .watch(announcementsProvider)
        .when(
          loading: () => const AppCard(
            child: SizedBox(
              height: 64,
              child: AppLoadingView(message: '正在載入公告'),
            ),
          ),
          error: (_, _) => AppCard(
            child: _InlineMessage(
              text: '公告載入失敗。',
              onRetry: () => ref.invalidate(announcementsProvider),
            ),
          ),
          data: (items) => items.isEmpty
              ? const AppCard(child: _InlineMessage(text: '目前沒有公告'))
              : AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        items.first['title'] ?? '',
                        style: theme.textTheme.titleSmall,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: AppDimensions.tightGap),
                      Text(
                        [items.first['date'], items.first['unit']]
                            .whereType<String>()
                            .where((v) => v.isNotEmpty)
                            .join(' · '),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
        );
  }
}

/// 首頁「常用功能」格狀按鈕，每列 4 個。
class _QuickActionsCard extends StatelessWidget {
  const _QuickActionsCard({required this.items});

  final List<AppDestination> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return AppCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Text(
            '尚未選擇常用功能，可到「設定 → 導覽列與常用功能」加入。',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      );
    }
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        children: [
          for (final row in _chunk(items, 4))
            Row(
              children: [
                for (final item in row)
                  _QuickAction(
                    icon: item.icon,
                    label: item.tileLabel,
                    onTap: () => context.go(item.route),
                  ),
                for (var index = row.length; index < 4; index++) const Spacer(),
              ],
            ),
        ],
      ),
    );
  }
}

List<List<T>> _chunk<T>(List<T> items, int size) => [
  for (var start = 0; start < items.length; start += size)
    items.sublist(start, (start + size).clamp(0, items.length)),
];

String _greeting(DateTime now) {
  if (now.hour < 12) return '早安';
  if (now.hour < 18) return '午安';
  return '晚安';
}

String _dateLabel(DateTime now) {
  const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
  return '${now.month} 月 ${now.day} 日 · 星期${weekdays[now.weekday - 1]}';
}

class _CourseRow extends StatelessWidget {
  const _CourseRow({required this.course});

  final Map<String, String> course;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final period = (course['period'] ?? '').trim();
    final details = [
      course['room'],
      cleanTeacherName(course['teacher'] ?? ''),
    ].whereType<String>().where((value) => value.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.cardPadding,
        vertical: AppDimensions.rowVertical - 2,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 50,
            child: Text(
              formatPeriodRange(period),
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  course['name'] ?? '',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (details.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    details,
                    style: theme.textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

class _InlineMessage extends StatelessWidget {
  const _InlineMessage({required this.text, this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.m),
      child: Row(
        children: [
          Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('重試')),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.m),
          child: Column(
            children: [
              Icon(
                icon,
                size: AppDimensions.iconMedium,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                label,
                style: theme.textTheme.labelMedium,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
