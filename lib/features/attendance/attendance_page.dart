/// 出缺勤：對齊校方 WebApp（`/stu/absence`）。
///
/// 上方學期選單，下面兩個頁籤：
/// - 曠課請假紀錄：可依核定狀態篩選，顯示日期、節次、課程、教師、登錄者、原因
/// - 課程缺曠統計：科目總時數 / 缺曠 / 請假與扣考
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/student_data_providers.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_picker.dart';
import '../../core/widgets/app_surfaces.dart';
import '../../domain/entities/attendance_overview.dart';
import '../../domain/entities/semester_table.dart';
import '../shell/app_back_button.dart';

/// 核定狀態篩選（鍵值對應校方 `CHECK_M`；`all` 表示全部、`null` 表示未核定）。
const List<(String, String)> _statusFilters = [
  ('all', '全部'),
  ('null', '未核定'),
  ('0', '導師已審'),
  ('1', '已核定'),
  ('3', '導師未審'),
  ('4', '不通過'),
  ('5', '導師三日未審'),
  ('6', '生輔組長已審'),
  ('7', '團體公假'),
];

class AttendancePage extends ConsumerStatefulWidget {
  const AttendancePage({super.key});

  @override
  ConsumerState<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends ConsumerState<AttendancePage> {
  String? _semester;
  int _tab = 0;
  String _status = 'all';

  void _reload() => ref.invalidate(attendanceProvider(_semester));

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(attendanceProvider(_semester));
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('出缺勤'),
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
        loading: () => const AppLoadingView(message: '正在載入出缺勤'),
        error: (error, _) => AppErrorView(message: '$error', onRetry: _reload),
        data: (overview) => _buildBody(context, overview),
      ),
    );
  }

  Widget _buildBody(BuildContext context, AttendanceOverview overview) {
    final theme = Theme.of(context);
    final semester = _semester ?? overview.selected;
    final records = _status == 'all'
        ? overview.records
        : overview.records.where((record) => record.statusKey == _status);

    return ListView(
      padding: AppDimensions.pageInsets,
      children: [
        if (overview.semesters.isNotEmpty)
          _SemesterSelector(
            semesters: overview.semesters,
            value: semester,
            onChanged: (value) {
              setState(() {
                _semester = value;
                _status = 'all';
              });
            },
          ),
        if (overview.semesters.isNotEmpty) const SizedBox(height: AppSpacing.m),
        _TabSelector(
          value: _tab,
          onChanged: (value) => setState(() => _tab = value),
        ),
        const SizedBox(height: AppSpacing.m),
        if (_tab == 0)
          ..._buildRecords(context, records)
        else
          ..._buildStats(context, overview),
        const SizedBox(height: AppDimensions.sectionGap),
        Center(child: Text('紀錄以校務系統公告為準', style: theme.textTheme.bodySmall)),
      ],
    );
  }

  List<Widget> _buildRecords(
    BuildContext context,
    Iterable<AbsenceRecord> records,
  ) {
    final list = records.toList();
    return [
      Wrap(
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        children: [
          for (final (key, label) in _statusFilters)
            ChoiceChip(
              label: Text(label),
              selected: _status == key,
              onSelected: (_) => setState(() => _status = key),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.m),
      AppSectionHeader(
        title: '曠課請假紀錄',
        caption: list.isEmpty ? null : '${list.length} 筆',
      ),
      if (list.isEmpty)
        const AppCard(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
          child: AppEmptyView(
            icon: Icons.event_available_outlined,
            title: '此學期沒有符合條件的紀錄',
          ),
        )
      else
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Column(
            children: [
              for (var index = 0; index < list.length; index++) ...[
                if (index > 0) const Divider(height: 1),
                _RecordRow(record: list[index]),
              ],
            ],
          ),
        ),
    ];
  }

  List<Widget> _buildStats(BuildContext context, AttendanceOverview overview) {
    final stats = overview.stats;
    final absent = stats.fold<double>(0, (sum, s) => sum + s.absentValue);
    final leave = stats.fold<double>(0, (sum, s) => sum + s.leaveValue);
    return [
      Row(
        children: [
          Expanded(
            child: _SummaryTile(
              label: '缺曠時數',
              value: _hours(absent),
              icon: Icons.person_off_outlined,
            ),
          ),
          const SizedBox(width: AppSpacing.s),
          Expanded(
            child: _SummaryTile(
              label: '請假時數',
              value: _hours(leave),
              icon: Icons.event_busy_outlined,
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.m),
      AppSectionHeader(
        title: '課程缺曠統計',
        caption: stats.isEmpty ? null : '${stats.length} 門',
      ),
      if (stats.isEmpty)
        const AppCard(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
          child: AppEmptyView(
            icon: Icons.event_note_outlined,
            title: '此學期沒有缺曠統計',
          ),
        )
      else
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Column(
            children: [
              for (var index = 0; index < stats.length; index++) ...[
                if (index > 0) const Divider(height: 1),
                _StatRow(stat: stats[index]),
              ],
            ],
          ),
        ),
    ];
  }

  String _hours(double value) =>
      value == value.roundToDouble() ? '${value.toInt()}' : '$value';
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

class _TabSelector extends StatelessWidget {
  const _TabSelector({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<int>(
      segments: const [
        ButtonSegment(value: 0, label: Text('曠課請假紀錄')),
        ButtonSegment(value: 1, label: Text('課程缺曠統計')),
      ],
      selected: {value},
      showSelectedIcon: false,
      onSelectionChanged: (selection) => onChanged(selection.first),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.cardPadding,
        vertical: AppSpacing.m,
      ),
      child: Row(
        children: [
          Icon(icon, size: AppDimensions.iconMedium),
          const SizedBox(width: AppSpacing.s),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.bodySmall),
                Text(
                  '$value 小時',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 一筆曠課或請假紀錄。
class _RecordRow extends StatelessWidget {
  const _RecordRow({required this.record});

  final AbsenceRecord record;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lessons = record.lessons
        .split(',')
        .map((token) => token.trim())
        .where((token) => token.isNotEmpty)
        .toList();
    final meta = [
      if (record.teacher.isNotEmpty) record.teacher,
      if (record.submitter.isNotEmpty) '登錄者 ${record.submitter}',
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.cardPadding,
        vertical: AppSpacing.m,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  record.date.isEmpty ? '—' : record.date,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              _StatusBadge(record: record),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              if (record.isAbsence)
                _Tag(
                  label: record.absenceLabel.isEmpty
                      ? '曠課'
                      : record.absenceLabel,
                  color: theme.colorScheme.errorContainer,
                  textColor: theme.colorScheme.onErrorContainer,
                )
              else if (record.type.isNotEmpty)
                _Tag(
                  label: record.type,
                  color: theme.colorScheme.secondaryContainer,
                  textColor: theme.colorScheme.onSecondaryContainer,
                ),
              if (lessons.isNotEmpty) ...[
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    '第 ${lessons.join('、')} 節',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ],
          ),
          if (record.subject.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              record.subject,
              style: theme.textTheme.bodyMedium,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (record.reason.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              record.reason,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(meta, style: theme.textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.record});

  final AbsenceRecord record;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (background, foreground) = switch (record.statusKey) {
      '1' || '0' => (
        theme.colorScheme.primaryContainer,
        theme.colorScheme.onPrimaryContainer,
      ),
      '4' => (
        theme.colorScheme.errorContainer,
        theme.colorScheme.onErrorContainer,
      ),
      _ => (
        theme.colorScheme.tertiaryContainer,
        theme.colorScheme.onTertiaryContainer,
      ),
    };
    final label = record.status.isEmpty ? '未核定' : record.status;
    return _Tag(label: label, color: background, textColor: foreground);
  }
}

class _Tag extends StatelessWidget {
  const _Tag({
    required this.label,
    required this.color,
    required this.textColor,
  });

  final String label;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(color: textColor),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.stat});

  final CourseAbsenceStat stat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.cardPadding,
        vertical: AppSpacing.m,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stat.subject,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  '總時數 ${stat.totalHours} · 缺曠 ${stat.absentHours} · '
                  '請假 ${stat.leaveHours}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (stat.deduct.isNotEmpty) ...[
            const SizedBox(width: AppSpacing.s),
            _Tag(
              label: stat.deduct,
              color: theme.colorScheme.errorContainer,
              textColor: theme.colorScheme.onErrorContainer,
            ),
          ],
        ],
      ),
    );
  }
}
