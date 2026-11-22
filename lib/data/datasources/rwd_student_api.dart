/// RWD 校務 API 的學生資料來源。
///
/// 所有資料都來自學校行動版 WebApp 使用的同一組 JSON API（2026-11 實測）：
/// - `POST /user/info`：姓名、學號、信箱、學籍狀態
/// - `POST /user/timetable`：課表（每列一節課，含星期、節次、科目、教師、教室）
/// - `POST /user/score`：成績（科目、課程名稱、必選修、學分、成績）
/// - `POST /user/absence-statistics`：缺曠／請假時數統計
///
/// 這套 API 沒有公告資料，公告改由學校公開網站提供。
library;

import 'package:dio/dio.dart';

import '../../core/errors/failures.dart';
import '../../domain/entities/attendance_overview.dart';
import '../../domain/entities/course_selection.dart';
import '../../domain/entities/semester_table.dart';
import '../../domain/entities/student_profile.dart';
import 'student_data_api.dart';

class RwdStudentApi implements StudentDataApi {
  RwdStudentApi(this._dio, {this.onSessionExpired});

  final Dio _dio;
  final void Function()? onSessionExpired;

  /// RWD API 沒有公告資料；公告頁改為開啟學校公開網站。
  @override
  Future<List<Map<String, String>>> announcements() async => const [];

  @override
  Future<List<Map<String, String>>> courses() async {
    final data = await courseSelection();
    return data.rows;
  }

  /// 選課查詢：`/user/timetable` 支援 `SYEAR`／`SEME`／`PHASE`。
  ///
  /// 學期清單取自 `/user/score/options`；`/user/timetable/options` 只回
  /// `default_phase`（2026-11 實測），所以預設階段由它決定。
  @override
  Future<CourseSelectionData> courseSelection({
    String? semester,
    int? phase,
  }) async {
    final options = await _semesterOptions();
    final selected = _resolveSemester(options, semester);
    final parsed = _parseSemester(selected);
    final phaseBody = await _post('/user/timetable/options', {
      'default_phase': {'SYEAR': parsed.year, 'SEME': parsed.half},
    });
    final defaultPhase = _asInt(phaseBody['default_phase']) ?? 4;
    final chosenPhase =
        phase != null &&
            kCourseSelectionPhases.any((item) => item.value == phase)
        ? phase
        : defaultPhase;
    final rows = await _post('/user/timetable', {
      'SYEAR': parsed.year,
      'SEME': parsed.half,
      'PHASE': chosenPhase,
    });
    return CourseSelectionData(
      semesters: options.semesters,
      selected: selected,
      phase: chosenPhase,
      rows: _asList(rows)
          .whereType<Map>()
          .map((row) {
            final lesson = _asInt(row['LESSON_ID']);
            return <String, String>{
              'name': _text(row['SUBJ_CNAME']),
              'code': _text(row['SUBJ_ID']),
              'teacher': _text(row['EMP_CNAMES']),
              'room': _text(row['ROOM_CNAME']),
              'class': _text(row['DIVS_CNAME']),
              'courseNo': _text(row['OPEN_IDS']),
              'weekday': _text(row['WEEK_ID']),
              'period': lesson == null ? '' : lesson.toString().padLeft(2, '0'),
            };
          })
          .where((course) => (course['name'] ?? '').isNotEmpty)
          .toList(),
    );
  }

  @override
  Future<StudentProfile> profile() async {
    final info = await _post('/user/info', const {});
    return StudentProfile(
      name: _text(info['name']),
      studentId: _text(info['STUDENT_ID']),
      email: _text(info['email']),
      status: _text(info['NOW_M_TXT']),
      gender: _text(info['SEX_M_TXT']),
    );
  }

  @override
  Future<SemesterTable> grades({String? semester}) async {
    final options = await _semesterOptions();
    final selected = _resolveSemester(options, semester);
    final parsed = _parseSemester(selected);
    final body = await _post('/user/score', {
      'SYEAR': parsed.year,
      'SEME': parsed.half,
    });
    final rows = _asList(body['score'])
        .whereType<Map>()
        .map(
          (row) => <String>[
            _text(row['SUBJ_CN']),
            _text(row['COURSE_CNAME']),
            _text(row['MUST_TXT']),
            _text(row['CREDITS']),
            _text(row['SCORE_TXT']),
          ],
        )
        .toList();
    return SemesterTable(
      semesters: options.semesters,
      selected: selected,
      headers: const ['科目', '課程名稱', '必選修', '學分', '成績'],
      rows: rows,
    );
  }

  /// 出缺勤：`/user/leave-records`（請假／曠課紀錄）
  /// 與 `/user/absence-statistics`（課程缺曠統計）。
  @override
  Future<AttendanceOverview> absenceOverview({String? semester}) async {
    final options = await _semesterOptions();
    final selected = _resolveSemester(options, semester);
    final parsed = _parseSemester(selected);
    final body = {'SYEAR': parsed.year, 'SEME': parsed.half};
    final recordsBody = await _post('/user/leave-records', body);
    final statsBody = await _post('/user/absence-statistics', body);

    return AttendanceOverview(
      semesters: options.semesters,
      selected: selected,
      records: _asList(recordsBody).whereType<Map>().map((row) {
        final cutClass = _text(row['CUTCLASS_ID']);
        final statusCode = _text(row['CHECK_M']);
        return AbsenceRecord(
          date: _text(row['EXCUSE_DT_TXT']),
          lessons: _text(row['LESSON_CNAME']),
          subject: _text(row['SUBJ_CN']),
          teacher: _text(row['OPEN_EMP_CNAME']),
          submitter: _text(row['USER_CNAME']),
          reason: _text(row['REASON']),
          type: _text(row['EXCUSE_ID_TXT']),
          statusCode: statusCode.isEmpty ? null : statusCode,
          status: _text(row['CHECK_TXT']),
          isAbsence: cutClass.isNotEmpty,
          absenceLabel: _text(row['CUTCLASS_TXT']),
        );
      }).toList(),
      stats: _asList(statsBody).whereType<Map>().map((row) {
        return CourseAbsenceStat(
          subject: _text(row['SUBJ_CNAME']),
          totalHours: _text(row['SUBJ_TOTAL_HOURS']),
          absentHours: _text(row['ABWOL_HOURS']),
          leaveHours: _text(row['LEAVE_HOURS']),
          deduct: _text(row['DEDUCT_TXT']),
        );
      }).toList(),
    );
  }

  Future<({List<SemesterOption> semesters, String selected})>
  _semesterOptions() async {
    final body = await _post('/user/score/options', {
      'semester': const {},
      'default_semester': const {},
    });
    final semesters = _asList(body['semester'])
        .whereType<Map>()
        .map(
          (option) =>
              SemesterOption(_text(option['value']), _text(option['title'])),
        )
        .where((option) => option.value.isNotEmpty)
        .toList();
    // 預設學期以 API 的 default_semester 為準（清單第一筆是最新學期，
    // 不一定是目前就讀的學期）。
    final defaultSemester = body['default_semester'];
    var selected = '';
    if (defaultSemester is Map) {
      final year = _text(defaultSemester['SYEAR']);
      final half = _text(defaultSemester['SEME']);
      if (year.isNotEmpty && half.isNotEmpty) selected = '$year-$half';
    }
    if (selected.isEmpty && semesters.isNotEmpty) {
      selected = semesters.first.value;
    }
    return (semesters: semesters, selected: selected);
  }

  String _resolveSemester(
    ({List<SemesterOption> semesters, String selected}) options,
    String? semester,
  ) {
    if (semester != null && semester.isNotEmpty) {
      if (options.semesters.isNotEmpty &&
          !options.semesters.any((option) => option.value == semester)) {
        throw DataParseFailure(detail: '所選學期不存在');
      }
      return semester;
    }
    return options.selected;
  }

  ({int year, int half}) _parseSemester(String value) {
    final parts = value.split('-');
    return (
      year: int.tryParse(parts.first) ?? DateTime.now().year - 1911,
      half: parts.length > 1 ? int.tryParse(parts[1]) ?? 1 : 1,
    );
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _dio.post<dynamic>(path, data: body);
      if (response.statusCode == 401) {
        onSessionExpired?.call();
        throw SessionExpiredFailure();
      }
      final data = response.data;
      if (response.statusCode != 200) {
        throw ServerFailure(detail: '$path 回應異常');
      }
      // 課表、缺曠統計等端點直接回傳陣列，其餘回傳物件。
      if (data is List) return {'list': data};
      if (data is! Map) throw ServerFailure(detail: '$path 回應異常');
      final map = data.map((key, value) => MapEntry('$key', value));
      final error = map['error'];
      if (error != null) {
        final message = _text(map['error_description']);
        if (message.contains('登入') || error == 'unauthorized') {
          onSessionExpired?.call();
          throw SessionExpiredFailure();
        }
        throw ServerFailure(detail: message.isEmpty ? '$error' : message);
      }
      return map;
    } on DioException catch (error) {
      if (error.error is Failure) throw error.error as Failure;
      if (error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        throw NetworkFailure();
      }
      throw ServerFailure(detail: error.message ?? '$path 請求失敗');
    }
  }
}

/// API 有時回傳陣列、有時包在 `list` 欄位裡。
List<dynamic> _asList(dynamic value) {
  if (value is List) return value;
  if (value is Map && value['list'] is List) return value['list'] as List;
  return const [];
}

String _text(dynamic value) {
  if (value == null) return '';
  final text = value.toString().trim();
  return text == 'null' ? '' : text;
}

int? _asInt(dynamic value) {
  if (value is int) return value;
  return int.tryParse(_text(value));
}
