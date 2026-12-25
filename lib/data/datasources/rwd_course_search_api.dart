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
import '../../core/network/api_error_mapper.dart';
import '../../domain/entities/course_search.dart';
import '../../domain/entities/semester_table.dart';
import '../contracts/course_search_api.dart';
import 'rwd_json.dart';

class RwdCourseSearchApi with CourseSearchBase implements CourseSearchApi {
  RwdCourseSearchApi(this._dio, {this.onSessionExpired});

  final Dio _dio;
  final void Function()? onSessionExpired;

  @override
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
  @override
  Future<List<SemesterOption>> departments(String semester) async {
    final parts = semester.split('-');
    final body = await _post('/course/options', {
      'department': {'SYEAR': parts.first},
    });
    return _options(body['department']);
  }

  /// 搜尋開課資料。[semester] 形如 `115-1`；篩選值為 `null` 表示全部。
  @override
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
      pageIndex: int.tryParse(jsonText(body['PAGEINDEX'])) ?? pageIndex,
      pageCount: int.tryParse(jsonText(body['PAGECOUNT'])) ?? 0,
    );
  }

  /// 課程詳細資訊（依 `OPEN_ID`）。
  @override
  Future<List<CourseDetailSection>> detail(String openId) async {
    try {
      final response = await _dio.get<dynamic>('/course/$openId');
      final data = response.data;
      if (data is! List) {
        if (data is Map && data['error'] != null) {
          throw ServerFailure(detail: jsonText(data['error_description']));
        }
        throw ServerFailure(detail: '課程詳細資訊格式異常');
      }
      return data
          .whereType<Map>()
          .map(
            (row) => CourseDetailSection(
              title: jsonText(row['title']),
              content: jsonText(row['content']),
            ),
          )
          .where((section) => section.title.isNotEmpty)
          .toList();
    } on DioException catch (error) {
      logApiFailure(error);
      throw failureFrom(error);
    }
  }

  CourseSearchItem _parseItem(Map row) {
    final title = jsonText(row['courseName']);
    final openId = jsonText(row['OPEN_ID']);
    final info = _fields(jsonText(row['courseInfo']));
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
        final message = jsonText(map['error_description']);
        if (message.contains('登入')) {
          onSessionExpired?.call();
          throw SessionExpiredFailure();
        }
        throw ServerFailure(detail: message);
      }
      return map;
    } on DioException catch (error) {
      logApiFailure(error);
      throw failureFrom(error);
    }
  }

  List<SemesterOption> _options(dynamic value) {
    final list = value is List ? value : const [];
    return list
        .whereType<Map>()
        .map(
          (option) => SemesterOption(
            jsonText(option['value']),
            jsonText(option['title']),
          ),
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
      final year = jsonText(value['SYEAR']);
      final half = jsonText(value['SEME']);
      if (year.isNotEmpty && half.isNotEmpty) return '$year-$half';
    }
    return semesters.isEmpty ? '' : semesters.first.value;
  }
}
