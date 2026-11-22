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

part 'course_search_widgets.dart';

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
