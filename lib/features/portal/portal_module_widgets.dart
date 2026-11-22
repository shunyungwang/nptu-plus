part of 'portal_module_page.dart';

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.text, required this.color});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: AppDimensions.iconSmall, color: color),
          const SizedBox(width: AppSpacing.s),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// 一筆資料：第一欄當標題，其餘以「欄位／值」列出，列自己的動作放在卡片內。
class _RecordCard extends StatelessWidget {
  const _RecordCard({
    required this.table,
    required this.values,
    required this.actions,
    required this.onAction,
  });

  final ModuleTable table;
  final List<String> values;
  final List<ModuleAction> actions;
  final ValueChanged<ModuleAction> onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final headers = table.headers;
    String valueAt(int index) => index < values.length ? values[index] : '';

    var titleIndex = 0;
    for (var index = 0; index < values.length; index++) {
      if (values[index].isNotEmpty) {
        titleIndex = index;
        break;
      }
    }
    final title = valueAt(titleIndex);
    final details = <(String, String)>[];
    for (var index = 0; index < values.length; index++) {
      if (index == titleIndex) continue;
      final value = values[index];
      if (value.isEmpty) continue;
      final label = index < headers.length && headers[index].isNotEmpty
          ? headers[index]
          : '欄位 ${index + 1}';
      details.add((label, value));
    }

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.cardPadding,
        vertical: AppSpacing.m,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title.isEmpty ? '—' : title, style: theme.textTheme.titleSmall),
          if (details.isNotEmpty) const SizedBox(height: AppSpacing.xs),
          for (final detail in details)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 76,
                    child: Text(
                      detail.$1,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    child: SelectableText(
                      detail.$2,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          if (actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Wrap(
                spacing: AppSpacing.xs,
                children: [
                  for (final action in actions)
                    TextButton(
                      onPressed: () => onAction(action),
                      child: Text(action.label),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 節次 × 星期的課表格（不是一筆一筆的紀錄，用表格呈現才看得懂）。
class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({required this.table});

  final ModuleTable table;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall;
    return AppCard(
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 36,
          dataRowMinHeight: 32,
          dataRowMaxHeight: 40,
          horizontalMargin: AppDimensions.cardPadding,
          columnSpacing: AppSpacing.m,
          columns: [
            for (final header in table.headers)
              DataColumn(
                label: Text(
                  header,
                  style: style?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
          ],
          rows: [
            for (final row in table.rows)
              DataRow(
                cells: [
                  for (var index = 0; index < table.headers.length; index++)
                    DataCell(
                      Text(index < row.length ? row[index] : '', style: style),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.actions,
    required this.busy,
    required this.onTap,
  });

  final List<ModuleAction> actions;
  final bool busy;
  final ValueChanged<ModuleAction> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.pagePadding,
            vertical: AppSpacing.s,
          ),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: AppSpacing.s,
                  runSpacing: AppSpacing.s,
                  children: [
                    for (final action in actions)
                      _primaryAction(action.label)
                          ? FilledButton(
                              onPressed: busy ? null : () => onTap(action),
                              child: Text(action.label),
                            )
                          : OutlinedButton(
                              onPressed: busy ? null : () => onTap(action),
                              child: Text(action.label),
                            ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
