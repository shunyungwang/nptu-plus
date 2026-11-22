/// RWD 校務 API 的請假資料來源（紀錄、可取消清單、申請、取消）。
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../core/errors/failures.dart';
import '../../domain/entities/semester_table.dart';

/// 一個請假節次（顯示標籤與 API 數值）。
class LeaveLesson {
  const LeaveLesson(this.label, this.value);

  final String label;
  final int value;
}

/// 一筆請假紀錄。
class RwdLeaveRecord {
  const RwdLeaveRecord({
    required this.excuseId,
    required this.dateValue,
    required this.dateLabel,
    required this.lessons,
    required this.lessonsLabel,
    required this.type,
    required this.reason,
    required this.status,
    required this.cancellable,
    required this.revokeDate,
    this.filePk = '',
  });

  final String excuseId;

  /// API 原始日期（民國 `1151030`），取消時要原樣送回。
  final String dateValue;
  final String dateLabel;
  final String lessons;
  final String lessonsLabel;
  final String type;
  final String reason;
  final String status;

  /// 校方是否允許取消（`getRevokable` 有對應資料）。
  final bool cancellable;

  /// 取消時要送出的日期：西元 `20261125`（不是清單上的民國 `1151125`）。
  final String revokeDate;

  final String filePk;
}

/// 請假頁一次需要的資料。
class RwdLeaveData {
  const RwdLeaveData({
    required this.semesters,
    required this.selected,
    required this.types,
    required this.records,
  });

  final List<SemesterOption> semesters;
  final String selected;
  final List<SemesterOption> types;
  final List<RwdLeaveRecord> records;
}

class RwdLeaveApi {
  RwdLeaveApi(this._dio, {this.onSessionExpired});

  final Dio _dio;
  final void Function()? onSessionExpired;

  /// 請假節次：標籤與校方 API 的數值對照（取自 RWD WebApp 的請假表單）。
  ///
  /// 只有 15 個節次，沒有 10～14 節；`9` 與 `A` 是不同節次
  /// （`9` 是 08-09 合併節，`A` 才是第 9 節）。
  static const List<LeaveLesson> lessons = [
    LeaveLesson('M', 78),
    LeaveLesson('1', 1),
    LeaveLesson('2', 2),
    LeaveLesson('3', 3),
    LeaveLesson('4', 4),
    LeaveLesson('N', 45),
    LeaveLesson('5', 5),
    LeaveLesson('6', 6),
    LeaveLesson('7', 7),
    LeaveLesson('8', 8),
    LeaveLesson('9', 89),
    LeaveLesson('A', 9),
    LeaveLesson('B', 10),
    LeaveLesson('C', 11),
    LeaveLesson('D', 12),
  ];

  /// 標籤（`M`、`1`…`D`）轉成 API 要的數值。
  static int lessonValue(String label) {
    for (final lesson in lessons) {
      if (lesson.label == label) return lesson.value;
    }
    return int.tryParse(label) ?? 0;
  }

  Future<RwdLeaveData> load({String? semester}) async {
    final options = await _post('/user/score/options', {
      'semester': const {},
      'default_semester': const {},
    });
    final semesters = _options(options['semester']);
    final selected = _resolve(semesters, semester, options['default_semester']);
    final parsed = _parseSemester(selected);

    final typesBody = await _post('/user/leave-application/options', {
      'leaveType': const {},
    });
    final types = _options(typesBody['leaveType']);

    final records = await _post('/user/leave-records', {
      'SYEAR': parsed.year,
      'SEME': parsed.half,
    });
    final revokable = await _post('/user/leave-application/getRevokable', {
      'SYEAR': parsed.year,
      'SEME': parsed.half,
    });
    final revokableRows = _revokableRows(revokable['list']);

    final dynamic recordList = records['list'];
    final List<dynamic> rawRows = recordList is List ? recordList : const [];
    final rows = rawRows.whereType<Map>().toList();

    return RwdLeaveData(
      semesters: semesters,
      selected: selected,
      types: types,
      records: rows.map((row) {
        final excuseId = _text(row['EXCUSE_ID']);
        final dateValue = _text(row['EXCUSE_DT']);
        final lessons = _text(row['LESSON_CNAME']);
        final revokeDate = _gregorian(dateValue);
        // 可取消清單的 `EXCUSE_DT` 是西元，紀錄清單是民國，比對前要先換算。
        final revokableRow = revokableRows['$excuseId|$revokeDate|$lessons'];
        return RwdLeaveRecord(
          excuseId: excuseId,
          dateValue: dateValue,
          dateLabel: _text(row['EXCUSE_DT_TXT']),
          lessons: lessons,
          lessonsLabel: _lessonLabel(lessons),
          type: _text(row['EXCUSE_ID_TXT']),
          reason: _text(row['REASON']),
          status: _text(row['CHECK_TXT']),
          cancellable: revokableRow != null,
          revokeDate: revokeDate,
          // 取消 API 只認可取消清單上的 FILE_PK（紀錄清單多半是 null）。
          filePk: revokableRow != null
              ? _text(revokableRow['FILE_PK'])
              : _text(row['FILE_PK']),
        );
      }).toList(),
    );
  }

  /// 送出請假申請。附件選填；`leaveLessons` 使用節次代碼（`01`、`N`…）。
  Future<void> apply({
    required DateTime date,
    required List<String> lessons,
    required String type,
    required String reason,
    Uint8List? attachment,
    String? attachmentName,
  }) async {
    // 校方驗証：leaveLessons 必須是數字（送字串會回
    // `invalid_parameter ... This parameter is number but not string`）。
    final payload = <String, dynamic>{
      'leavedate': _isoDate(date),
      'leaveLessons': lessons.map(RwdLeaveApi.lessonValue).toList(),
      'leaveType': type,
      'leaveReason': reason,
    };
    final form = FormData();
    form.fields.add(MapEntry('jsonData', jsonEncode(payload)));
    if (attachment != null && attachment.isNotEmpty) {
      form.files.add(
        MapEntry(
          'image',
          MultipartFile.fromBytes(
            attachment,
            filename: attachmentName ?? 'attachment',
          ),
        ),
      );
    }
    final response = await _rawPost('/user/leave-application/apply', form);
    final body = response.data;
    if (body is! Map || body['error'] != null) {
      throw ServerFailure(
        detail: body is Map
            ? _text(body['error_description'])
            : '校方沒有回應申請結果，請重新送出',
      );
    }
    // 校方回 200 不代表真的寫入：2026-11 實測帶附件時伺服器內部例外，
    // 回應成功但目前没有建立紀錄，所以送出後再查一次紀錄確認。
    await _confirmCreated(date: date, lessons: lessons);
  }

  /// 送出後確認紀錄真的出現（校方對同一日期＋節次只會有一筆）。
  Future<void> _confirmCreated({
    required DateTime date,
    required List<String> lessons,
  }) async {
    final semester = _semesterOf(date);
    final records = await _post('/user/leave-records', {
      'SYEAR': semester.year,
      'SEME': semester.half,
    });
    final rows = records['list'];
    final expected = _rocDateValue(date);
    // 同一天可能因不同課程拆成多筆，所以把所有節次聯集起來比對。
    final createdLessons = <String>{
      if (rows is List)
        for (final row in rows.whereType<Map>())
          if (_text(row['EXCUSE_DT']) == expected)
            ..._text(row['LESSON_CNAME'])
                .split(',')
                .map((token) => token.trim()),
    };
    final created = lessons.every(createdLessons.contains);
    if (!created) {
      throw ServerFailure(detail: '校方回報送出成功，但紀錄沒有出現，請重新整理確認');
    }
  }

  /// 學年度與學期（8 月起為上學期）。
  ({int year, int half}) _semesterOf(DateTime date) =>
      (year: date.year - 1911, half: date.month >= 8 ? 1 : 2);

  /// 校方紀錄的日期格式：民國年月日（`1151202`）。
  String _rocDateValue(DateTime date) =>
      '${date.year - 1911}'
      '${date.month.toString().padLeft(2, '0')}'
      '${date.day.toString().padLeft(2, '0')}';

  /// 取消一筆請假（需要與 `getRevokable` 完全相符的鍵）。
  ///
  /// 校方前端送的 `EXCUSE_DT` 是 `getRevokable` 列上的西元日期（`EXCUSE_DT` 直接
  /// `parseInt`），不是紀錄清單的民國日期；送民國日期伺服器找不到資料，回 500。
  Future<void> revoke(RwdLeaveRecord record) async {
    final response = await _rawPost('/user/leave-application/revoke', {
      'EXCUSE_ID': record.excuseId,
      'EXCUSE_DT': int.tryParse(record.revokeDate) ?? record.revokeDate,
      'LESSON_CNAME': record.lessons,
      'FILE_PK': record.filePk,
    });
    final body = response.data;
    if (body is Map && body['error'] != null) {
      throw ServerFailure(detail: _text(body['error_description']));
    }
  }

  Future<Response<dynamic>> _rawPost(String path, Object body) async {
    try {
      final response = await _dio.post<dynamic>(path, data: body);
      if (response.statusCode == 401) {
        onSessionExpired?.call();
        throw SessionExpiredFailure();
      }
      return response;
    } on DioException catch (error) {
      if (error.error is Failure) throw error.error as Failure;
      // 校方 5xx 也在這裡，優先顯示校方自己的 error_description。
      final data = error.response?.data;
      if (data is Map && data['error_description'] != null) {
        throw ServerFailure(detail: _text(data['error_description']));
      }
      throw ServerFailure(detail: error.message ?? '$path 請求失敗');
    }
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response = await _rawPost(path, body);
    final data = response.data;
    // 請假紀錄端點直接回傳陣列。
    if (data is List) return {'list': data};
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
  }

  List<SemesterOption> _options(dynamic value) {
    final list = value is List
        ? value
        : (value is Map && value['list'] is List
              ? value['list'] as List
              : const []);
    return list
        .whereType<Map>()
        .map(
          (option) =>
              SemesterOption(_text(option['value']), _text(option['title'])),
        )
        .where((option) => option.value.isNotEmpty)
        .toList();
  }

  /// 優先用呼叫端指定的學期，其次用 API 的 `default_semester`，最後才取清單第一筆。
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

  /// 可取消清單以 `EXCUSE_ID|西元日期|節次` 為鍵，值保留整列（要取 `FILE_PK`）。
  Map<String, Map> _revokableRows(dynamic value) {
    final list = value is List ? value : const [];
    return {
      for (final row in list.whereType<Map>())
        '${_text(row['EXCUSE_ID'])}|${_text(row['EXCUSE_DT'])}|'
                '${_text(row['LESSON_CNAME'])}':
            row,
    };
  }

  /// `leave-records` 的日期是民國（`1151125`），取消相關端點要西元（`20261125`）。
  String _gregorian(String raw) {
    final value = int.tryParse(raw);
    if (value == null || value > 10000000) return raw;
    return '${value + 19110000}';
  }

  String _lessonLabel(String raw) {
    final tokens = raw
        .split(',')
        .map((token) => token.trim())
        .where((token) => token.isNotEmpty)
        .toList();
    return tokens.join('、');
  }

  String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

String _text(dynamic value) {
  if (value == null) return '';
  final text = value.toString().trim();
  return text == 'null' ? '' : text;
}
