/// RWD 校務 API 的課程查詢（全校開課資料與課程詳細資訊）。
///
/// 對應校方 WebApp 的「課程查詢」頁：
/// - `POST /course/options`：學期、學制、共選課程、星期、節次等選項；
///   系所選單要另外帶 `{department:{SYEAR}}`。
/// - `POST /course/search`：關鍵字搜尋，**必須帶 `PAGEINDEX`**（沒帶會回
///   `database_execute_error`），每頁 20 筆。
/// - `GET  /course/{OPEN_ID}`：課程詳細資訊，回傳 `{title, content}` 陣列。
library;

import 'package:dio/dio.dart';

import '../../core/errors/failures.dart';
import '../../domain/entities/semester_table.dart';

/// 課程查詢的一筆結果。
class CourseSearchItem {
  const CourseSearchItem({
    required this.title,
    required this.openId,
    required this.time,
    required this.code,
    required this.teacher,
    required this.className,
    required this.room,
    required this.credits,
    required this.enrolled,
  });

  /// 科目名稱（含必選修與標記，例如 `(選)巨量資料分析[AI]`）。
  final String title;
  final String openId;
  final String time;
  final String code;
  final String teacher;
  final String className;
  final String room;
  final String credits;
  final String enrolled;
}

/// 一次查詢的結果頁。
class CourseSearchResult {
  const CourseSearchResult({
    required this.items,
    required this.pageIndex,
    required this.pageCount,
  });

  final List<CourseSearchItem> items;
  final int pageIndex;

  /// 校方回報的總頁數（最後一頁可能沒有值，視為 1）。
  final int pageCount;

  bool get hasMore => pageIndex + 1 < (pageCount == 0 ? 1 : pageCount);
}

/// 查詢表單需要的下拉選項。
class CourseSearchOptions {
  const CourseSearchOptions({
    required this.semesters,
    required this.selected,
    required this.schoolSystems,
    required this.commonCourseTypes,
    required this.weeks,
    required this.lessons,
    this.categories = const [],
  });

  final List<SemesterOption> semesters;
  final String selected;
  final List<SemesterOption> schoolSystems;
  final List<SemesterOption> commonCourseTypes;
  final List<SemesterOption> weeks;
  final List<SemesterOption> lessons;

  /// 課程類別（全英授課、遠距教學、AI 課程…）；只有 A0428S 有。
  final List<SemesterOption> categories;
}

/// 課程詳細資訊的一個區塊（標題＋內文）。
class CourseDetailSection {
  const CourseDetailSection({required this.title, required this.content});

  final String title;
  final String content;
}

class RwdCourseSearchApi {
  RwdCourseSearchApi(this._dio, {this.onSessionExpired});

  final Dio _dio;
  final void Function()? onSessionExpired;

  Future<CourseSearchOptions> options({String? semester}) async {
    final body = await _post('/course/options', const {});
    final semesters = _options(body['semester']);
    return CourseSearchOptions(
      semesters: semesters,
      selected: _defaultSemester(body['default_semester'], semesters, semester),
      schoolSystems: _options(body['school_system']),
      commonCourseTypes: _options(body['common_course_type']),
      weeks: _options(body['week']),
      lessons: _options(body['lesson']),
    );
  }

  /// 系所選單依學期（學年）不同，需另外呼叫。
  Future<List<SemesterOption>> departments(String semester) async {
    final parts = semester.split('-');
    final body = await _post('/course/options', {
      'department': {'SYEAR': parts.first},
    });
    return _options(body['department']);
  }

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
  }) async {
    final parts = semester.split('-');
    final body = await _post('/course/search', {
      'SUBJ_CNAME': name.trim(),
      'EMP_CNAME': teacher.trim(),
      'SYEAR': int.tryParse(parts.first) ?? 0,
      'SEME': parts.length > 1 ? int.tryParse(parts[1]) ?? 1 : 1,
      'DEPT_ID': department,
      'SCH_SYS_M': schoolSystem,
      'COMMON_ID': commonCourseType,
      'WEEK_ID': week,
      'LESSON_IDS': lessonIds.join(','),
      'PAGEINDEX': pageIndex,
    });
    final rows = body['data'];
    return CourseSearchResult(
      items: rows is List
          ? rows.whereType<Map>().map(_parseItem).toList()
          : const [],
      pageIndex: int.tryParse(_text(body['PAGEINDEX'])) ?? pageIndex,
      pageCount: int.tryParse(_text(body['PAGECOUNT'])) ?? 0,
    );
  }

  /// 依課表上的科目找課程大綱：用科目名稱查詢目前學期，
  /// 再以科目代碼（同代碼多班時再比教師、班級）對出那一門課。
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

  /// 課程詳細資訊（依 `OPEN_ID`）。
  Future<List<CourseDetailSection>> detail(String openId) async {
    try {
      final response = await _dio.get<dynamic>('/course/$openId');
      final data = response.data;
      if (data is! List) {
        if (data is Map && data['error'] != null) {
          throw ServerFailure(detail: _text(data['error_description']));
        }
        throw ServerFailure(detail: '課程詳細資訊格式異常');
      }
      return data
          .whereType<Map>()
          .map(
            (row) => CourseDetailSection(
              title: _text(row['title']),
              content: _text(row['content']),
            ),
          )
          .where((section) => section.title.isNotEmpty)
          .toList();
    } on DioException catch (error) {
      if (error.error is Failure) throw error.error as Failure;
      final data = error.response?.data;
      if (data is Map && data['error_description'] != null) {
        throw ServerFailure(detail: _text(data['error_description']));
      }
      throw ServerFailure(detail: error.message ?? '課程詳細資訊請求失敗');
    }
  }

  CourseSearchItem _parseItem(Map row) {
    final title = _text(row['courseName']);
    final openId = _text(row['OPEN_ID']);
    final info = _fields(_text(row['courseInfo']));
    return CourseSearchItem(
      title: title.isEmpty ? info['科目代碼'] ?? '（未命名課程）' : title,
      openId: openId,
      time: info['時間'] ?? '',
      code: info['科目代碼'] ?? '',
      teacher: info['任課教師'] ?? '',
      className: info['班級'] ?? '',
      room: info['地點'] ?? '',
      credits: info['學分'] ?? '',
      enrolled: info['已選/限額'] ?? '',
    );
  }

  /// `courseInfo` 是換行分隔的 `標籤 : 值` 文字。
  Map<String, String> _fields(String raw) {
    final result = <String, String>{};
    for (final line in raw.split('\n')) {
      final index = line.indexOf(':');
      if (index <= 0) continue;
      final key = line.substring(0, index).trim();
      final value = line.substring(index + 1).trim();
      if (key.isEmpty || value.isEmpty) continue;
      result[key] = value;
    }
    return result;
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _dio.post<dynamic>(path, data: body);
      final data = response.data;
      if (data is! Map) throw ServerFailure(detail: '$path 回應異常');
      final map = data.map((key, value) => MapEntry('$key', value));
      if (map['error'] != null) {
        final message = _text(map['error_description']);
        if (message.contains('登入')) {
          onSessionExpired?.call();
          throw SessionExpiredFailure();
        }
        throw ServerFailure(detail: message);
      }
      return map;
    } on DioException catch (error) {
      if (error.error is Failure) throw error.error as Failure;
      final data = error.response?.data;
      if (data is Map && data['error_description'] != null) {
        throw ServerFailure(detail: _text(data['error_description']));
      }
      throw ServerFailure(detail: error.message ?? '$path 請求失敗');
    }
  }

  List<SemesterOption> _options(dynamic value) {
    final list = value is List ? value : const [];
    return list
        .whereType<Map>()
        .map(
          (option) =>
              SemesterOption(_text(option['value']), _text(option['title'])),
        )
        .where((option) => option.value.isNotEmpty)
        .toList();
  }

  String _defaultSemester(
    dynamic value,
    List<SemesterOption> semesters,
    String? semester,
  ) {
    if (semester != null && semester.isNotEmpty) return semester;
    if (value is Map) {
      final year = _text(value['SYEAR']);
      final half = _text(value['SEME']);
      if (year.isNotEmpty && half.isNotEmpty) return '$year-$half';
    }
    return semesters.isEmpty ? '' : semesters.first.value;
  }
}

String _text(dynamic value) {
  if (value == null) return '';
  final text = value.toString().trim();
  return text == 'null' ? '' : text;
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
