/// 成績：科目／學分／分數三層對齊的清單，避免卡匣式列表。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/student_data_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_picker.dart';
import '../../core/widgets/app_surfaces.dart';
import '../../domain/entities/semester_table.dart';

class GradesPage extends ConsumerStatefulWidget {
  const GradesPage({super.key});

  @override
  ConsumerState<GradesPage> createState() => _GradesPageState();
}

class _GradesPageState extends ConsumerState<GradesPage> {
  String? _semester;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(gradesProvider(_semester));
    return Scaffold(
      appBar: AppBar(
        title: const Text('成績'),
        actions: [
          IconButton(
            onPressed: () => ref.invalidate(gradesProvider(_semester)),
            icon: const Icon(Icons.refresh),
            tooltip: '重新載入',
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: data.when(
        loading: () => const AppLoadingView(message: '正在載入成績'),
        error: (error, _) => AppErrorView(
          message: '$error',
          onRetry: () => ref.invalidate(gradesProvider(_semester)),
        ),
        data: (result) => _GradesBody(
          result: result,
          semester: _semester ?? result.selected,
          onSemesterChanged: (value) => setState(() => _semester = value),
        ),
      ),
    );
  }
}

class _GradesBody extends StatelessWidget {
  const _GradesBody({
    required this.result,
    required this.semester,
    required this.onSemesterChanged,
  });

  final SemesterTable result;
  final String semester;
  final ValueChanged<String?> onSemesterChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final columns = _gradeColumns(result.headers);
    final summaryEntries = _summaryEntries(result.summary);
    return ListView(
      padding: AppDimensions.pageInsets,
      children: [
        if (result.semesters.isNotEmpty)
          _SemesterSelector(
            semesters: result.semesters,
            value: semester,
            onChanged: onSemesterChanged,
          ),
        if (result.semesters.isNotEmpty)
          const SizedBox(height: AppDimensions.sectionGap),
        if (summaryEntries.isNotEmpty) ...[
          _GradeSummaryCard(entries: summaryEntries),
          const SizedBox(height: AppDimensions.sectionGap),
        ],
        AppSectionHeader(
          title: '科目成績',
          caption: result.rows.isEmpty ? null : '${result.rows.length} 筆',
        ),
        if (result.rows.isEmpty)
          const AppCard(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
            child: AppEmptyView(icon: Icons.grade_outlined, title: '此學期尚無確定成績'),
          )
        else
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Column(
              children: [
                for (var index = 0; index < result.rows.length; index++) ...[
                  if (index > 0) const Divider(height: 1),
                  _GradeRow(
                    cells: result.rows[index],
                    columns: columns,
                    passingScore: index < result.passingScores.length
                        ? result.passingScores[index]
                        : 60,
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: AppDimensions.sectionGap),
        Center(child: Text('成績以校務系統公告為準', style: theme.textTheme.bodySmall)),
      ],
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

/// 一筆成績：科目名稱（主）、學分（次）、分數（右，強調）。
class _GradeRow extends StatelessWidget {
  const _GradeRow({
    required this.cells,
    required this.columns,
    required this.passingScore,
  });

  final List<String> cells;
  final ({int name, int category, int must, int credit, int score}) columns;
  final int passingScore;

  String _cell(int index) {
    if (index < 0 || index >= cells.length) return '';
    return cells[index].trim();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = _cell(columns.name).isNotEmpty
        ? _cell(columns.name)
        : (cells.isNotEmpty ? cells.first.trim() : '');
    final category = _cell(columns.category);
    final must = _cell(columns.must);
    final credit = _cell(columns.credit);
    final score = _cell(columns.score);
    final scoreColor = _scoreColor(theme, score, passingScore);
    final meta = [
      if (category.isNotEmpty) category,
      if (must.isNotEmpty) must,
      if (credit.isNotEmpty) '$credit 學分',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.cardPadding,
        vertical: AppDimensions.rowVertical,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(meta, style: theme.textTheme.bodySmall),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.m),
          Text(
            score.isEmpty ? '—' : score,
            style: theme.textTheme.titleMedium?.copyWith(
              color: scoreColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// 成績顏色：低於及格分數（大學部 60、碩士班 70）紅色，及格以上藍色；
/// 非數字（例如「通過」）用預設文字色。
Color? _scoreColor(ThemeData theme, String score, int passingScore) {
  final value = double.tryParse(score);
  if (value == null) return null;
  if (value < passingScore) return theme.colorScheme.error;
  return AppSemanticColors.pass(theme.brightness);
}

/// 成績摘要卡：學業平均、已取得累計學分、操行成績。
class _GradeSummaryCard extends StatelessWidget {
  const _GradeSummaryCard({required this.entries});

  final List<(String, String)> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.bodySmall;
    final valueStyle = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.cardPadding,
        vertical: AppSpacing.m,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (var index = 0; index < entries.length; index++) ...[
            if (index > 0) const SizedBox(width: AppSpacing.s),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // 標籤較長（例如「已取得累計學分」）時縮小字級，不截斷。
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      entries[index].$1,
                      style: labelStyle,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entries[index].$2,
                    style: valueStyle,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 拆解 API 的摘要文字（`學業平均：0.00  已取得累計學分：0    操行成績：0`）。
///
/// 各項目以空白分隔，項目內含全形冒號；無法拆解時整段略過。
List<(String, String)> _summaryEntries(String summary) {
  final entries = <(String, String)>[];
  for (final part in summary.split(RegExp(r'\s+(?=[^\s：]+：)'))) {
    final text = part.trim();
    final index = text.indexOf('：');
    if (text.isEmpty || index <= 0) continue;
    entries.add((
      text.substring(0, index).trim(),
      text.substring(index + 1).trim(),
    ));
  }
  return entries;
}

/// 依表頭找出科目、課程類別、必選修、學分、成績欄位；找不到時退回第一個欄位。
({int name, int category, int must, int credit, int score}) _gradeColumns(
  List<String> headers,
) {
  int find(List<String> keys) =>
      headers.indexWhere((header) => keys.any((key) => header.contains(key)));
  return (
    name: find(['科目', '名稱']),
    category: find(['課程名稱', '課程', '類別']),
    must: find(['必選修', '選修別']),
    credit: find(['學分']),
    score: find(['成績', '等第', '分數']),
  );
}
