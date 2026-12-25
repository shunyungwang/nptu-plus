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

import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../core/errors/failures.dart';
import '../../core/network/api_error_mapper.dart';
import '../../domain/entities/attendance_overview.dart';
import '../../domain/entities/course_selection.dart';
import '../../domain/entities/semester_table.dart';
import '../../domain/entities/student_profile.dart';
import '../contracts/student_data_api.dart';
import 'rwd_json.dart';

class RwdStudentApi implements StudentDataApi {
  RwdStudentApi(this._dio, {this.onSessionExpired, this.loadPhoto});

  final Dio _dio;
  final void Function()? onSessionExpired;

  /// 學生照片載入器（webap A 卡）。校務系統沒有可用的照片來源時回傳 null。
  /// 照片只存在記憶體，不寫入檔案或日誌。
  final Future<Uint8List?> Function()? loadPhoto;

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
              'name': jsonText(row['SUBJ_CNAME']),
              'code': jsonText(row['SUBJ_ID']),
              'teacher': jsonText(row['EMP_CNAMES']),
              'room': jsonText(row['ROOM_CNAME']),
              'class': jsonText(row['DIVS_CNAME']),
              'courseNo': jsonText(row['OPEN_IDS']),
              'weekday': jsonText(row['WEEK_ID']),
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

    // 學年度取自成績／課表共用的學期選單（default_semester），
    // 例如 `115` + `1`；取不到時不影響個人資料顯示。
    var academicYear = '';
    var academicTerm = '';
    try {
      final options = await _semesterOptions();
      final parts = options.selected.split('-');
      if (parts.isNotEmpty) academicYear = parts.first.trim();
      if (parts.length > 1) academicTerm = parts[1].trim();
    } on Failure {
      // 學年度是附加資訊，失敗時略過。
    }

    Uint8List? photo;
    if (loadPhoto != null) {
      try {
        photo = await loadPhoto!();
      } catch (_) {
        // 沒有 webap Session 或沒有照片時顯示預設頭像，不影響個資載入。
        photo = null;
      }
    }

    return StudentProfile(
      name: jsonText(info['name']),
      studentId: jsonText(info['STUDENT_ID']),
      email: jsonText(info['email']),
      status: jsonText(info['NOW_M_TXT']),
      gender: jsonText(info['SEX_M_TXT']),
      academicYear: academicYear,
      academicTerm: academicTerm,
      photo: photo,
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
    final passingBySubject = await _subjectPassingScores(options);
    final scoreRows = _asList(body['score']).whereType<Map>().toList();
    final rows = scoreRows
        .map(
          (row) => <String>[
            jsonText(row['SUBJ_CN']),
            jsonText(row['COURSE_CNAME']),
            jsonText(row['MUST_TXT']),
            jsonText(row['CREDITS']),
            jsonText(row['SCORE_TXT']),
          ],
        )
        .toList();
    return SemesterTable(
      semesters: options.semesters,
      selected: selected,
      headers: const ['科目', '課程名稱', '必選修', '學分', '成績'],
      rows: rows,
      summary: jsonText(body['SCO_AVG']),
      passingScores: [
        for (final row in scoreRows)
          passingBySubject[jsonText(row['SUBJ_CN'])] ?? 60,
      ],
    );
  }

  /// 每門課的及格分數：依課表的開課班級名稱（`DIVS_CNAME`）判斷，
  /// 含「碩」（例如「資工碩」）為 70 分，其餘為 60 分。
  ///
  /// 依預設學期優先、其餘學期依序查詢；同科目優先採用預設學期的班級，
  /// 查不到課表時以 60 分為準。
  Future<Map<String, int>> _subjectPassingScores(
    ({List<SemesterOption> semesters, String selected}) options,
  ) async {
    final classNames = <String, String>{};
    final seen = <String>{};
    final semesters = [
      options.selected,
      for (final option in options.semesters) option.value,
    ].where((value) => value.isNotEmpty && seen.add(value));
    for (final semester in semesters) {
      try {
        final parsed = _parseSemester(semester);
        final phaseBody = await _post('/user/timetable/options', {
          'default_phase': {'SYEAR': parsed.year, 'SEME': parsed.half},
        });
        final defaultPhase = _asInt(phaseBody['default_phase']) ?? 4;
        final rows = await _post('/user/timetable', {
          'SYEAR': parsed.year,
          'SEME': parsed.half,
          'PHASE': defaultPhase,
        });
        for (final row in _asList(rows).whereType<Map>()) {
          final subject = jsonText(row['SUBJ_CNAME']);
          final className = jsonText(row['DIVS_CNAME']);
          if (subject.isNotEmpty && className.isNotEmpty) {
            classNames.putIfAbsent(subject, () => className);
          }
        }
      } on SessionExpiredFailure {
        rethrow;
      } on Failure {
        // 此學期查不到課表時換下一個學期。
      }
    }
    return {
      for (final entry in classNames.entries)
        entry.key: entry.value.contains('碩') ? 70 : 60,
    };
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
        final cutClass = jsonText(row['CUTCLASS_ID']);
        final statusCode = jsonText(row['CHECK_M']);
        return AbsenceRecord(
          date: jsonText(row['EXCUSE_DT_TXT']),
          lessons: jsonText(row['LESSON_CNAME']),
          subject: jsonText(row['SUBJ_CN']),
          teacher: jsonText(row['OPEN_EMP_CNAME']),
          submitter: jsonText(row['USER_CNAME']),
          reason: jsonText(row['REASON']),
          type: jsonText(row['EXCUSE_ID_TXT']),
          statusCode: statusCode.isEmpty ? null : statusCode,
          status: jsonText(row['CHECK_TXT']),
          isAbsence: cutClass.isNotEmpty,
          absenceLabel: jsonText(row['CUTCLASS_TXT']),
        );
      }).toList(),
      stats: _asList(statsBody).whereType<Map>().map((row) {
        return CourseAbsenceStat(
          subject: jsonText(row['SUBJ_CNAME']),
          totalHours: jsonText(row['SUBJ_TOTAL_HOURS']),
          absentHours: jsonText(row['ABWOL_HOURS']),
          leaveHours: jsonText(row['LEAVE_HOURS']),
          deduct: jsonText(row['DEDUCT_TXT']),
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
          (option) => SemesterOption(
            jsonText(option['value']),
            jsonText(option['title']),
          ),
        )
        .where((option) => option.value.isNotEmpty)
        .toList();
    // 預設學期以 API 的 default_semester 為準（清單第一筆是最新學期，
    // 不一定是目前就讀的學期）。
    final defaultSemester = body['default_semester'];
    var selected = '';
    if (defaultSemester is Map) {
      final year = jsonText(defaultSemester['SYEAR']);
      final half = jsonText(defaultSemester['SEME']);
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
        final message = jsonText(map['error_description']);
        if (message.contains('登入') || error == 'unauthorized') {
          onSessionExpired?.call();
          throw SessionExpiredFailure();
        }
        throw ServerFailure(detail: message.isEmpty ? null : message);
      }
      return map;
    } on DioException catch (error) {
      logApiFailure(error);
      throw failureFrom(error);
    }
  }
}

/// API 有時回傳陣列、有時包在 `list` 欄位裡。
List<dynamic> _asList(dynamic value) {
  if (value is List) return value;
  if (value is Map && value['list'] is List) return value['list'] as List;
  return const [];
}

int? _asInt(dynamic value) {
  if (value is int) return value;
  return int.tryParse(jsonText(value));
}
