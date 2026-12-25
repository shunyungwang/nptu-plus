/// 課程查詢資料來源的共同介面。
///
/// 正式版由 RwdCourseSearchApi 與 WebFormsCourseSearchApi 實作；
/// 測試模式由 DemoCourseSearchApi 實作。
library;

import '../../core/errors/failures.dart';
import '../../domain/entities/course_search.dart';
import '../../domain/entities/semester_table.dart';

abstract interface class CourseSearchApi {
  Future<CourseSearchOptions> options({String? semester});

  /// 系所選單依學期（學年）不同，需另外呼叫。
  Future<List<SemesterOption>> departments(String semester);

  /// 搜尋開課資料。[semester] 形如 `115-1`；篩選值為 `null` 表示全部。
  Future<CourseSearchResult> search({
    String name = '',
    String teacher = '',
    required String semester,
    String? department,
    String? schoolSystem,
    String? commonCourseType,
    String? week,
    List<String> lessonIds = const [],
    List<String> categoryIds = const [],
    int pageIndex = 0,
  });

  /// 課程詳細資訊（依 `OPEN_ID`）。
  Future<List<CourseDetailSection>> detail(String openId);

  /// 依課表上的科目找課程大綱：用科目名稱查詢目前學期，
  /// 再以科目代碼（同代碼多班時再比教師、班級）對出那一門課。
  Future<List<CourseDetailSection>> syllabus({
    required String code,
    required String name,
    String teacher = '',
    String className = '',
  });
}

/// 各課程查詢實作共用的課程大綱查詢流程。
mixin CourseSearchBase implements CourseSearchApi {
  @override
  Future<List<CourseDetailSection>> syllabus({
    required String code,
    required String name,
    String teacher = '',
    String className = '',
  }) async {
    final keyword = name.trim();
    if (keyword.isEmpty) throw ServerFailure(detail: '這門課沒有科目名稱，無法查詢大綱');
    final semester = (await options()).selected;
    final items = (await search(name: keyword, semester: semester)).items;
    final match = pickCourse(
      items,
      code: code,
      name: keyword,
      teacher: teacher,
      className: className,
    );
    if (match == null || match.openId.isEmpty) {
      throw ServerFailure(detail: '在本學期開課資料中找不到「$keyword」的課程大綱');
    }
    return detail(match.openId);
  }
}

/// 從查詢結果挑出課表上的那一門課：科目代碼優先，同代碼多班時比教師與班級；
/// 沒有代碼時退回比對科目名稱（忽略「(選)」「(必)」前綴）。
CourseSearchItem? pickCourse(
  List<CourseSearchItem> items, {
  required String code,
  required String name,
  String teacher = '',
  String className = '',
}) {
  String bare(String title) => title
      .replaceFirst(RegExp(r'^\([^)]*\)'), '')
      .replaceAll(RegExp(r'\[[^\]]*\]$'), '')
      .trim();
  String person(String value) =>
      value.replaceAll(RegExp(r'[(（][^)）]*[)）]'), '').trim();
  final code0 = code.trim().toUpperCase();
  var candidates = code0.isEmpty
      ? const <CourseSearchItem>[]
      : items.where((item) => item.code.toUpperCase() == code0).toList();
  if (candidates.isEmpty) {
    candidates = items
        .where((item) => bare(item.title) == name.trim())
        .toList();
  }
  if (candidates.length <= 1) return candidates.firstOrNull;
  int score(CourseSearchItem item) {
    var value = 0;
    final who = person(teacher);
    if (who.isNotEmpty && person(item.teacher).contains(who)) value += 2;
    if (className.isNotEmpty && item.className == className.trim()) value += 1;
    return value;
  }

  candidates.sort((a, b) => score(b).compareTo(score(a)));
  return candidates.first;
}
