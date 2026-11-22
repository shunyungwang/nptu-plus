/// 個人紀錄（個人獎懲、學習預警）共用的列表頁。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_picker.dart';
import '../../core/widgets/app_surfaces.dart';
import '../../data/datasources/rwd_record_api.dart';
import '../../domain/entities/semester_table.dart';

class RecordListPage extends ConsumerStatefulWidget {
  const RecordListPage({
    super.key,
    required this.title,
    required this.emptyTitle,
    required this.provider,
  });

  final String title;
  final String emptyTitle;
  final FutureProvider<StudentRecordData> Function(String?) provider;

  @override
  ConsumerState<RecordListPage> createState() => _RecordListPageState();
}

class _RecordListPageState extends ConsumerState<RecordListPage> {
  String? _semester;

  void _reload() => ref.invalidate(widget.provider(_semester));

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(widget.provider(_semester));
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        // 這兩頁是底部導覽的分支，從「更多」進來時需要手動提供返回鍵。
        leading: IconButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(kRouteMore),
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
        ),
        title: Text(widget.title),
        actions: [
          IconButton(
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
            tooltip: '重新載入',
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: data.when(
        loading: () => AppLoadingView(message: '正在載入${widget.title}'),
        error: (error, _) => AppErrorView(message: '$error', onRetry: _reload),
        data: (result) => ListView(
          padding: AppDimensions.pageInsets,
          children: [
            if (result.semesters.isNotEmpty)
              _SemesterSelector(
                semesters: result.semesters,
                value: _semester ?? result.selected,
                onChanged: (value) => setState(() => _semester = value),
              ),
            if (result.semesters.isNotEmpty)
              const SizedBox(height: AppDimensions.sectionGap),
            AppSectionHeader(
              title: '紀錄',
              caption: result.entries.isEmpty
                  ? null
                  : '${result.entries.length} 筆',
            ),
            if (result.entries.isEmpty)
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                child: AppEmptyView(
                  icon: Icons.inbox_outlined,
                  title: widget.emptyTitle,
                ),
              )
            else
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Column(
                  // 每列撐滿卡片寬度，文字才會靠左（否則整列被置中）。
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (
                      var index = 0;
                      index < result.entries.length;
                      index++
                    ) ...[
                      if (index > 0) const Divider(height: 1),
                      _RecordRow(entry: result.entries[index]),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: AppDimensions.sectionGap),
            Center(
              child: Text(
                '${widget.title}資料以校務系統公告為準',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SemesterSelector extends StatelessWidget {
  const _SemesterSelector({
    required this.semesters,
    required this.value,
    required this.onChanged,
  });

  final List<SemesterOption> semesters;
  final String value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      // 輸入框下方自帶約 6dp 空白，底部內距減掉這段讓上下對稱。
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.cardPadding,
        AppDimensions.cardPadding,
        AppDimensions.cardPadding,
        AppDimensions.cardPadding - 6,
      ),
      child: AppPickerField<String>(
        label: '學期',
        options: [
          for (final option in semesters)
            AppPickerOption(option.value, option.label),
        ],
        value: value,
        onChanged: onChanged,
      ),
    );
  }
}

/// 一筆紀錄：日期在上、內容在下（保留校方原始的換行）。
class _RecordRow extends StatelessWidget {
  const _RecordRow({required this.entry});

  final StudentRecordEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.cardPadding,
        vertical: AppDimensions.rowVertical,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (entry.time.isNotEmpty)
            Text(
              entry.time,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          if (entry.time.isNotEmpty) const SizedBox(height: 2),
          SelectableText(
            entry.content.isEmpty ? '—' : entry.content,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
