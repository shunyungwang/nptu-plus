/// RWD 校務 API 的個人紀錄資料來源：個人獎懲與學習預警。
///
/// 兩支端點的結構相同（學期選單 + `{TIME, CONTENT}` 陣列）：
/// - `POST /user/reward-punishment/options`、`POST /user/reward-punishment`
/// - `POST /user/learning-alert/options`、`POST /user/learning-alert`
library;

import 'package:dio/dio.dart';

import '../../core/errors/failures.dart';
import '../../domain/entities/semester_table.dart';

/// 一筆紀錄（日期與內容）。
class StudentRecordEntry {
  const StudentRecordEntry({required this.time, required this.content});

  final String time;
  final String content;

  bool get isEmpty => time.isEmpty && content.isEmpty;
}

/// 一頁紀錄資料。
class StudentRecordData {
  const StudentRecordData({
    required this.semesters,
    required this.selected,
    required this.entries,
  });

  final List<SemesterOption> semesters;

  /// 目前顯示的學期（`115-1`）。
  final String selected;
  final List<StudentRecordEntry> entries;
}

class RwdRecordApi {
  RwdRecordApi(this._dio, {this.onSessionExpired});

  final Dio _dio;
  final void Function()? onSessionExpired;

  /// 個人獎懲。
  Future<StudentRecordData> rewardPunish({String? semester}) =>
      _load('/user/reward-punishment', semester: semester);

  /// 學習預警。
  Future<StudentRecordData> learningAlert({String? semester}) =>
      _load('/user/learning-alert', semester: semester);

  Future<StudentRecordData> _load(String path, {String? semester}) async {
    final optionsRaw = await _post('$path/options', {
      'semester': const {},
      'default_semester': const {},
    });
    final options = optionsRaw is Map ? optionsRaw : const <String, dynamic>{};
    final semesters = _options(options['semester']);
    final selected = _resolve(semesters, semester, options['default_semester']);
    final parsed = _parseSemester(selected);

    final rowsRaw = await _post(path, {
      'SYEAR': parsed.year,
      'SEME': parsed.half,
    });
    final rows = rowsRaw is List ? rowsRaw : const [];

    return StudentRecordData(
      semesters: semesters,
      selected: selected,
      entries: rows.whereType<Map>().map((row) {
        return StudentRecordEntry(
          time: _text(row['TIME']),
          content: _text(row['CONTENT']),
        );
      }).toList(),
    );
  }

  Future<dynamic> _post(String path, Map<String, dynamic> body) async {
    try {
      final response = await _dio.post<dynamic>(path, data: body);
      if (response.statusCode == 401) {
        onSessionExpired?.call();
        throw SessionExpiredFailure();
      }
      final data = response.data;
      if (data is List) return data;
      if (data is Map) {
        if (data['error'] != null) {
          final message = _text(data['error_description']);
          if (message.contains('登入')) {
            onSessionExpired?.call();
            throw SessionExpiredFailure();
          }
          throw ServerFailure(detail: message);
        }
        // `/options` 直接回傳 `{semester: [...], default_semester: {...}}`，
        // 資料端點則可能是陣列或包在 `list` 裡。
        final list = data['list'];
        if (list is List) return list;
        return data;
      }
      throw ServerFailure(detail: '$path 回應異常');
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

  String _resolve(
    List<SemesterOption> options,
    String? semester,
    dynamic defaultSemester,
  ) {
    if (semester != null && semester.isNotEmpty) return semester;
    if (defaultSemester is Map) {
      final year = _text(defaultSemester['SYEAR']);
      final half = _text(defaultSemester['SEME']);
      if (year.isNotEmpty && half.isNotEmpty) return '$year-$half';
    }
    return options.isEmpty ? '' : options.first.value;
  }

  ({int year, int half}) _parseSemester(String value) {
    final parts = value.split('-');
    return (
      year: int.tryParse(parts.first) ?? DateTime.now().year - 1911,
      half: parts.length > 1 ? int.tryParse(parts[1]) ?? 1 : 1,
    );
  }
}

String _text(dynamic value) {
  if (value == null) return '';
  final text = value.toString().trim();
  return text == 'null' ? '' : text;
}
