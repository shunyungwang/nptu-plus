/// 課程查詢：對應校務行政系統「公開資訊 → A0428S 各種課表查詢」。
///
/// 條件與校方頁面相同（學期、系所、學制、共選課程、科目、教師、星期、節次、
/// 課程類別），結果可再點進課程大綱。不需登入。
///
/// 校方規定：除暑期外，至少要有【系所】【共選課程】【科目名稱】【教師姓名】其中之一。
///
/// 資料來源：`/Web/A04/A0428S3Page.aspx`（WebFormsCourseSearchApi）。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/errors/failures.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_surfaces.dart';
import '../../data/datasources/rwd_course_search_api.dart';
import '../../domain/entities/semester_table.dart';
import '../student_data_providers.dart';

class CourseSearchPage extends ConsumerStatefulWidget {
  const CourseSearchPage({super.key});

  @override
  ConsumerState<CourseSearchPage> createState() => _CourseSearchPageState();
}

class _CourseSearchPageState extends ConsumerState<CourseSearchPage> {
  final _nameController = TextEditingController();
  final _teacherController = TextEditingController();

  CourseSearchOptions? _options;
  List<SemesterOption> _departments = const [];
  String? _optionsError;
  bool _loadingOptions = true;
  bool _loadingDepartments = false;

  String? _semester;
  String? _department;
  String? _schoolSystem;
  String? _commonCourseType;
  String? _week;
  final List<String> _lessonIds = [];
  final Set<String> _categoryIds = {};

  List<CourseSearchItem> _items = const [];
  String? _error;
  bool _loading = false;
  bool _loadingMore = false;
  bool _searched = false;
  int _pageIndex = 0;
  int _pageCount = 0;

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _teacherController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('課程查詢'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
          onPressed: () => context.go(kRouteMore),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loadingOptions) {
      return const AppLoadingView(message: '正在載入查詢選項');
    }
    final options = _options;
    if (options == null) {
      return AppErrorView(
        message: '查詢選項載入失敗：${_optionsError ?? '未知錯誤'}',
        onRetry: _loadOptions,
      );
    }
    return ListView(
      padding: AppDimensions.pageInsets,
      children: [
        _SearchForm(
          nameController: _nameController,
          teacherController: _teacherController,
          lessons: options.lessons,
          semesterLabel: _labelFor(options.semesters, _semester),
          departmentLabel: _department == null
              ? '全部系所'
              : _labelFor(_departments, _department),
          schoolSystemLabel: _schoolSystem == null
              ? '全部學制'
              : _labelFor(options.schoolSystems, _schoolSystem),
          commonCourseTypeLabel: _commonCourseType == null
              ? '全部共選課程'
              : _labelFor(options.commonCourseTypes, _commonCourseType),
          weekLabel: _week == null ? '全部星期' : _labelFor(options.weeks, _week),
          lessonIds: _lessonIds,
          categories: options.categories,
          categoryIds: _categoryIds,
          onToggleCategory: (id, selected) => setState(() {
            if (selected) {
              _categoryIds.add(id);
            } else {
              _categoryIds.remove(id);
            }
          }),
          busy: _loading,
          onPickSemester: _pickSemester,
          onPickDepartment: _pickDepartment,
          onPickSchoolSystem: _pickSchoolSystem,
          onPickCommonCourseType: _pickCommonCourseType,
          onPickWeek: _pickWeek,
          onPickLessons: _pickLessons,
          onSearch: () => _search(),
        ),
        const SizedBox(height: AppDimensions.sectionGap),
        ..._buildResults(context),
      ],
    );
  }

  List<Widget> _buildResults(BuildContext context) {
    if (_error != null) {
      return [
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.l),
          child: Column(
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.s),
              TextButton(onPressed: () => _search(), child: const Text('重試')),
            ],
          ),
        ),
      ];
    }
    if (!_searched) {
      return const [
        AppEmptyView(
          icon: Icons.search_outlined,
          title: '搜尋全校開課資料',
          message: '輸入科目、教師，或選擇系所、共選課程後按「查詢課程」。',
        ),
      ];
    }
    if (_items.isEmpty) {
      return const [
        AppEmptyView(icon: Icons.search_off_outlined, title: '查無符合的課程'),
      ];
    }
    return [
      AppSectionHeader(
        title: '查詢結果',
        caption: _pageCount > 1
            ? '${_items.length} 筆 · 第 ${_pageIndex + 1}/$_pageCount 頁'
            : '${_items.length} 筆',
      ),
      AppCard(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Column(
          children: [
            for (var index = 0; index < _items.length; index++) ...[
              if (index > 0) const Divider(height: 1),
              _CourseRow(
                item: _items[index],
                onTap: () => _openDetail(_items[index]),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.m),
      if (_pageIndex + 1 < _pageCount)
        Center(
          child: OutlinedButton.icon(
            onPressed: _loadingMore ? null : () => _search(loadMore: true),
            icon: _loadingMore
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.expand_more),
            label: Text(_loadingMore ? '載入中…' : '載入更多'),
          ),
        ),
    ];
  }

  String _labelFor(List<SemesterOption> options, String? value) {
    if (value == null) return '';
    for (final option in options) {
      if (option.value == value) return option.label.trim();
    }
    return value;
  }

  Future<void> _loadOptions() async {
    setState(() {
      _loadingOptions = true;
      _optionsError = null;
    });
    try {
      final options = await ref.read(courseSearchApiProvider).options();
      if (!mounted) return;
      setState(() {
        _options = options;
        _semester = options.selected;
      });
      await _loadDepartments(options.selected);
    } catch (error) {
      if (!mounted) return;
      setState(() => _optionsError = _message(error));
    } finally {
      if (mounted) setState(() => _loadingOptions = false);
    }
  }

  Future<void> _loadDepartments(String semester) async {
    if (semester.isEmpty) return;
    setState(() => _loadingDepartments = true);
    try {
      final departments = await ref
          .read(courseSearchApiProvider)
          .departments(semester);
      if (!mounted) return;
      setState(() => _departments = departments);
    } catch (_) {
      if (mounted) setState(() => _departments = const []);
    } finally {
      if (mounted) setState(() => _loadingDepartments = false);
    }
  }

  Future<void> _pickSemester() async {
    final semesters = _options?.semesters ?? const <SemesterOption>[];
    if (semesters.isEmpty) return;
    final picked = await _showOptionSheet(
      title: '學期',
      options: semesters,
      value: _semester,
    );
    if (picked == null || !mounted) return;
    final value = picked.value;
    if (value == null || value == _semester) return;
    setState(() {
      _semester = value;
      _department = null;
      _departments = const [];
    });
    _loadDepartments(value);
  }

  Future<void> _pickDepartment() async {
    if (_departments.isEmpty) {
      if (_loadingDepartments) return;
      _snack('此學期沒有系所清單');
      return;
    }
    final picked = await _showOptionSheet(
      title: '系所',
      options: _departments,
      value: _department,
      allLabel: '全部系所',
    );
    if (picked == null || !mounted) return;
    setState(() => _department = picked.value);
  }

  Future<void> _pickSchoolSystem() async {
    final options = _options?.schoolSystems ?? const <SemesterOption>[];
    final picked = await _showOptionSheet(
      title: '學制',
      options: options,
      value: _schoolSystem,
      allLabel: '全部學制',
    );
    if (picked == null || !mounted) return;
    setState(() => _schoolSystem = picked.value);
  }

  Future<void> _pickCommonCourseType() async {
    final options = _options?.commonCourseTypes ?? const <SemesterOption>[];
    final picked = await _showOptionSheet(
      title: '共選課程',
      options: options,
      value: _commonCourseType,
      allLabel: '全部共選課程',
    );
    if (picked == null || !mounted) return;
    setState(() => _commonCourseType = picked.value);
  }

  Future<void> _pickWeek() async {
    final options = _options?.weeks ?? const <SemesterOption>[];
    final picked = await _showOptionSheet(
      title: '星期',
      options: options,
      value: _week,
      allLabel: '全部星期',
    );
    if (picked == null || !mounted) return;
    setState(() => _week = picked.value);
  }

  Future<void> _pickLessons() async {
    final lessons = _options?.lessons ?? const <SemesterOption>[];
    if (lessons.isEmpty) return;
    final selected = await showModalBottomSheet<Set<String>>(
      context: context,
      showDragHandle: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.55,
      ),
      builder: (context) =>
          _LessonSheet(lessons: lessons, selected: _lessonIds.toSet()),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _lessonIds
        ..clear()
        ..addAll(selected);
      _lessonIds.sort();
    });
  }

  /// 統一的單選彈窗：回傳 `null` 表示取消，`(value: null)` 表示選「全部」。
  Future<({String? value})?> _showOptionSheet({
    required String title,
    required List<SemesterOption> options,
    required String? value,
    String? allLabel,
  }) {
    return showModalBottomSheet<({String? value})>(
      context: context,
      showDragHandle: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.6,
      ),
      builder: (context) => _OptionSheet(
        title: title,
        options: options,
        value: value,
        allLabel: allLabel,
      ),
    );
  }

  Future<void> _search({bool loadMore = false}) async {
    final name = _nameController.text.trim();
    final teacher = _teacherController.text.trim();
    final semester = _semester;
    if (semester == null || semester.isEmpty) return;
    // 校方規定：除暑期（學期代碼 3）外，至少要有系所、共選課程、科目或教師其中之一。
    final summer = semester.endsWith('-3');
    final hasRequired =
        name.isNotEmpty ||
        teacher.isNotEmpty ||
        _department != null ||
        _commonCourseType != null;
    if (!summer && !hasRequired) {
      _snack('請至少選擇系所或共選課程，或輸入科目名稱、教師姓名');
      return;
    }
    final pageIndex = loadMore ? _pageIndex + 1 : 0;
    setState(() {
      if (loadMore) {
        _loadingMore = true;
      } else {
        _loading = true;
        _searched = true;
      }
      _error = null;
    });
    try {
      final result = await ref
          .read(courseSearchApiProvider)
          .search(
            name: name,
            teacher: teacher,
            semester: semester,
            department: _department,
            schoolSystem: _schoolSystem,
            commonCourseType: _commonCourseType,
            week: _week,
            lessonIds: _lessonIds,
            categoryIds: _categoryIds.toList(),
            pageIndex: pageIndex,
          );
      if (!mounted) return;
      setState(() {
        _items = loadMore ? [..._items, ...result.items] : result.items;
        _pageIndex = result.pageIndex;
        _pageCount = result.pageCount;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _message(error));
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  void _openDetail(CourseSearchItem item) {
    if (item.openId.isEmpty) {
      _snack('此課程沒有詳細資訊');
      return;
    }
    final uri = Uri(
      path: kRouteCourseDetail,
      queryParameters: {'openId': item.openId, 'title': item.title},
    );
    context.push(uri.toString());
  }

  String _message(Object error) =>
      error is Failure ? error.message : '查詢失敗，請稍後再試。';

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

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
