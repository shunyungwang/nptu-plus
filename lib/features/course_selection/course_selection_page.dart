/// 選課查詢：同一門課的多個上課節次合併為一筆，以層級化文字呈現。
///
/// 可切換學期與選課階段（獎勵預選課程／第 1 次／第 2 次／選課完成）。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/student_data_providers.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/course_format.dart';
import '../../core/utils/period_format.dart';
import '../../core/widgets/app_picker.dart';
import '../../core/widgets/app_surfaces.dart';
import '../../domain/entities/course_selection.dart';
import '../../domain/entities/semester_table.dart';
import '../shell/app_back_button.dart';

class CourseSelectionPage extends ConsumerStatefulWidget {
  const CourseSelectionPage({super.key});

  @override
  ConsumerState<CourseSelectionPage> createState() =>
      _CourseSelectionPageState();
}

class _CourseSelectionPageState extends ConsumerState<CourseSelectionPage> {
  String? _semester;
  int? _phase;

  ({String? semester, int? phase}) get _query =>
      (semester: _semester, phase: _phase);

  void _reload() => ref.invalidate(courseSelectionProvider(_query));

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(courseSelectionProvider(_query));
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('選課查詢'),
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
        loading: () => const AppLoadingView(message: '正在載入課程'),
        error: (error, _) => AppErrorView(message: '$error', onRetry: _reload),
        data: (result) {
          final semester = _semester ?? result.selected;
          final phase = _phase ?? result.phase;
          final courses = _groupCourses(result.rows);
          return ListView(
            padding: AppDimensions.pageInsets,
            children: [
              if (result.semesters.isNotEmpty)
                _SelectorCard(
                  semesters: result.semesters,
                  semester: semester,
                  phase: phase,
                  onSemesterChanged: (value) {
                    // 換學期時保留階段；若該學期沒有這個階段，API 會回預設階段。
                    setState(() => _semester = value);
                  },
                  onPhaseChanged: (value) => setState(() => _phase = value),
                ),
              if (result.semesters.isNotEmpty)
                const SizedBox(height: AppDimensions.sectionGap),
              AppSectionHeader(
                title: '已選課程',
                caption: courses.isEmpty ? null : '${courses.length} 門',
              ),
              if (courses.isEmpty)
                const AppCard(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                  child: AppEmptyView(
                    icon: Icons.class_outlined,
                    title: '此學期與階段沒有已選課程',
                  ),
                )
              else
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  child: Column(
                    children: [
                      for (var index = 0; index < courses.length; index++) ...[
                        if (index > 0) const Divider(height: 1),
                        _CourseEntry(course: courses[index]),
                      ],
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// 學期與選課階段兩個選單（與課程查詢相同樣式）。
class _SelectorCard extends StatelessWidget {
  const _SelectorCard({
    required this.semesters,
    required this.semester,
    required this.phase,
    required this.onSemesterChanged,
    required this.onPhaseChanged,
  });

  final List<SemesterOption> semesters;
  final String semester;
  final int phase;
  final ValueChanged<String?> onSemesterChanged;
  final ValueChanged<int?> onPhaseChanged;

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppPickerField<String>(
            label: '學期',
            options: [
              for (final option in semesters)
                AppPickerOption(option.value, option.label),
            ],
            value: semester,
            onChanged: onSemesterChanged,
          ),
          const SizedBox(height: AppSpacing.m),
          AppPickerField<int>(
            label: '選課階段',
            options: [
              for (final item in kCourseSelectionPhases)
                AppPickerOption(item.value, item.label),
            ],
            value: phase,
            onChanged: onPhaseChanged,
          ),
        ],
      ),
    );
  }
}

/// 一門課（可能有多個上課時段）。
class _CourseGroup {
  _CourseGroup({
    required this.name,
    required this.teacher,
    required this.room,
    required this.className,
    required this.credits,
  });

  final String name;
  final String teacher;
  final String room;
  final String className;
  final String credits;

  /// 星期 → 節次代碼（`05`）。
  final Map<int, Set<String>> periodsByWeekday = {};

  String get schedule {
    final parts = <String>[];
    final weekdays = periodsByWeekday.keys.toList()..sort();
    for (final weekday in weekdays) {
      final periods = periodsByWeekday[weekday]!.toList()..sort();
      if (periods.isEmpty) continue;
      parts.add(
        '週${_weekdayLabel(weekday)} ${formatPeriodRange(periods.join(','))}',
      );
    }
    return parts.join('、');
  }
}

/// `/user/timetable` 每個上課節次一列，這裡依開課號碼（沒有時用科目＋教師）
/// 合併，避免 3 學分的課在清單出現 3 筆。
List<_CourseGroup> _groupCourses(List<Map<String, String>> rows) {
  final groups = <String, _CourseGroup>{};
  for (final course in rows) {
    final name = (course['name'] ?? '').trim();
    if (name.isEmpty) continue;
    final courseNo = (course['courseNo'] ?? '').trim();
    final teacher = (course['teacher'] ?? '').trim();
    final key = courseNo.isNotEmpty
        ? courseNo
        : '$name|$teacher|${course['class'] ?? ''}';
    final group = groups.putIfAbsent(
      key,
      () => _CourseGroup(
        name: name,
        teacher: teacher,
        room: (course['room'] ?? '').trim(),
        className: (course['class'] ?? '').trim(),
        credits: (course['credits'] ?? '').trim(),
      ),
    );
    final weekdays = _parseWeekdays(course['weekday'] ?? '');
    final period = (course['period'] ?? '').trim();
    if (period.isEmpty) continue;
    for (final weekday in weekdays) {
      (group.periodsByWeekday[weekday] ??= <String>{}).add(period);
    }
  }
  return groups.values.toList();
}

class _CourseEntry extends StatelessWidget {
  const _CourseEntry({required this.course});

  final _CourseGroup course;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final meta = [
      course.schedule,
      course.room,
      cleanTeacherName(course.teacher),
    ].where((value) => value.isNotEmpty).join(' · ');
    final credits = formatCredits(course.credits);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.cardPadding,
        vertical: AppDimensions.rowVertical,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  course.name,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(meta, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          if (credits.isNotEmpty) ...[
            const SizedBox(width: AppSpacing.m),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(credits, style: theme.textTheme.titleMedium),
                Text('學分', style: theme.textTheme.bodySmall),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

Set<int> _parseWeekdays(String value) =>
    RegExp(r'\d+')
        .allMatches(value)
        .map((match) => int.tryParse(match.group(0) ?? ''))
        .whereType<int>()
        .where((day) => day >= 1 && day <= 7)
        .toSet();

String _weekdayLabel(int day) {
  if (day < 1 || day > 7) return '';
  return const ['一', '二', '三', '四', '五', '六', '日'][day - 1];
}
