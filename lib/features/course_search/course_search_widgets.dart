part of 'course_search_page.dart';

class _SearchForm extends StatelessWidget {
  const _SearchForm({
    required this.nameController,
    required this.teacherController,
    required this.lessons,
    required this.semesterLabel,
    required this.departmentLabel,
    required this.schoolSystemLabel,
    required this.commonCourseTypeLabel,
    required this.weekLabel,
    required this.lessonIds,
    required this.categories,
    required this.categoryIds,
    required this.onToggleCategory,
    required this.busy,
    required this.onPickSemester,
    required this.onPickDepartment,
    required this.onPickSchoolSystem,
    required this.onPickCommonCourseType,
    required this.onPickWeek,
    required this.onPickLessons,
    required this.onSearch,
  });

  final TextEditingController nameController;
  final TextEditingController teacherController;
  final List<SemesterOption> lessons;
  final String semesterLabel;
  final String departmentLabel;
  final String schoolSystemLabel;
  final String commonCourseTypeLabel;
  final String weekLabel;
  final List<String> lessonIds;
  final List<SemesterOption> categories;
  final Set<String> categoryIds;
  final void Function(String id, bool selected) onToggleCategory;
  final bool busy;
  final VoidCallback onPickSemester;
  final VoidCallback onPickDepartment;
  final VoidCallback onPickSchoolSystem;
  final VoidCallback onPickCommonCourseType;
  final VoidCallback onPickWeek;
  final VoidCallback onPickLessons;
  final VoidCallback onSearch;

  String get _lessonLabel {
    if (lessonIds.isEmpty) return '全部節次';
    final labels = <String>[];
    for (final id in lessonIds) {
      var label = id;
      for (final lesson in lessons) {
        if (lesson.value == id) {
          label = lesson.label;
          break;
        }
      }
      labels.add(label);
    }
    return '第 ${labels.join('、')} 節';
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: nameController,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(labelText: '科目名稱'),
            onSubmitted: (_) => onSearch(),
          ),
          const SizedBox(height: AppSpacing.m),
          TextField(
            controller: teacherController,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(labelText: '教師名稱'),
            onSubmitted: (_) => onSearch(),
          ),
          const SizedBox(height: AppSpacing.m),
          _FilterField(
            label: '學期',
            value: semesterLabel,
            onTap: onPickSemester,
          ),
          const SizedBox(height: AppSpacing.m),
          _FilterField(
            label: '系所',
            value: departmentLabel,
            onTap: onPickDepartment,
          ),
          const SizedBox(height: AppSpacing.m),
          _FilterField(
            label: '學制',
            value: schoolSystemLabel,
            onTap: onPickSchoolSystem,
          ),
          const SizedBox(height: AppSpacing.m),
          _FilterField(
            label: '共選課程',
            value: commonCourseTypeLabel,
            onTap: onPickCommonCourseType,
          ),
          const SizedBox(height: AppSpacing.m),
          _FilterField(label: '星期', value: weekLabel, onTap: onPickWeek),
          const SizedBox(height: AppSpacing.m),
          _FilterField(label: '節次', value: _lessonLabel, onTap: onPickLessons),
          if (categories.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.m),
            Text('課程類別', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.s,
              runSpacing: AppSpacing.xs,
              children: [
                for (final category in categories)
                  FilterChip(
                    label: Text(category.label),
                    selected: categoryIds.contains(category.value),
                    onSelected: busy
                        ? null
                        : (selected) =>
                              onToggleCategory(category.value, selected),
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.l),
          FilledButton.icon(
            onPressed: busy ? null : onSearch,
            icon: busy
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.search),
            label: Text(busy ? '查詢中…' : '查詢課程'),
          ),
        ],
      ),
    );
  }
}

class _CourseRow extends StatelessWidget {
  const _CourseRow({required this.item, required this.onTap});

  final CourseSearchItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final people = [
      item.teacher,
      item.className,
    ].where((value) => value.isNotEmpty).join(' · ');
    final tags = <(IconData, String)>[
      if (item.time.isNotEmpty) (Icons.schedule_outlined, item.time),
      if (item.room.isNotEmpty) (Icons.place_outlined, item.room),
      if (item.credits.isNotEmpty) (Icons.star_outline, '${item.credits} 學分'),
      if (item.enrolled.isNotEmpty)
        (Icons.group_outlined, '已選/限額 ${item.enrolled}'),
    ];
    return InkWell(
      onTap: onTap,
      child: Padding(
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
                    item.title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (item.code.isNotEmpty) item.code,
                      if (people.isNotEmpty) people,
                    ].join(' · '),
                    style: theme.textTheme.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (tags.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.s),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final tag in tags)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.s,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  tag.$1,
                                  size: 14,
                                  color: scheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  tag.$2,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: AppDimensions.iconSmall),
          ],
        ),
      ),
    );
  }
}

/// 篩選欄位：點一下開啟底部彈窗。
class _FilterField extends StatelessWidget {
  const _FilterField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: Row(
          children: [
            Expanded(
              child: Text(
                value ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium,
              ),
            ),
            Icon(
              Icons.expand_more,
              size: AppDimensions.iconSmall,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

/// 單選彈窗：標題、選項清單（第一項可為「全部」）。
class _OptionSheet extends StatelessWidget {
  const _OptionSheet({
    required this.title,
    required this.options,
    required this.value,
    required this.allLabel,
  });

  final String title;
  final List<SemesterOption> options;
  final String? value;
  final String? allLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.cardPadding,
              0,
              AppDimensions.cardPadding,
              AppSpacing.s,
            ),
            child: Text(title, style: theme.textTheme.titleSmall),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: [
                if (allLabel != null)
                  _OptionTile(
                    label: allLabel!,
                    selected: value == null,
                    onTap: () => Navigator.pop(context, (value: null)),
                  ),
                for (final option in options)
                  _OptionTile(
                    label: option.label.trim(),
                    selected: option.value == value,
                    onTap: () => Navigator.pop(context, (value: option.value)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      dense: true,
      selected: selected,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.cardPadding,
      ),
      title: Text(
        label,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: selected ? theme.colorScheme.primary : null,
          fontWeight: selected ? FontWeight.w600 : null,
        ),
      ),
      trailing: selected
          ? Icon(Icons.check, size: AppDimensions.iconSmall)
          : null,
      onTap: onTap,
    );
  }
}

/// 節次多選彈窗：短版（最多 55% 螢幕高），節次以標籤呈現。
class _LessonSheet extends StatefulWidget {
  const _LessonSheet({required this.lessons, required this.selected});

  final List<SemesterOption> lessons;
  final Set<String> selected;

  @override
  State<_LessonSheet> createState() => _LessonSheetState();
}

class _LessonSheetState extends State<_LessonSheet> {
  late final Set<String> _selected = {...widget.selected};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.cardPadding,
          0,
          AppDimensions.cardPadding,
          AppSpacing.s,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('選擇節次', style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            Text('可多選；不選表示全部節次。', style: theme.textTheme.bodySmall),
            const SizedBox(height: AppSpacing.m),
            Flexible(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: AppSpacing.s,
                  runSpacing: AppSpacing.s,
                  children: [
                    for (final lesson in widget.lessons)
                      FilterChip(
                        label: Text(lesson.label),
                        selected: _selected.contains(lesson.value),
                        onSelected: (checked) => setState(() {
                          if (checked) {
                            _selected.add(lesson.value);
                          } else {
                            _selected.remove(lesson.value);
                          }
                        }),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.m),
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(_selected.clear),
                  child: const Text('清除'),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('取消'),
                ),
                const SizedBox(width: AppSpacing.xs),
                FilledButton(
                  onPressed: () => Navigator.pop(context, _selected),
                  child: const Text('確定'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
