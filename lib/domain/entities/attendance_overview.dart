/// 出缺勤頁資料：請假／曠課紀錄與課程缺曠統計。
library;

import 'semester_table.dart';

/// 一筆請假或曠課紀錄（對應校方 `/user/leave-records`）。
class AbsenceRecord {
  const AbsenceRecord({
    required this.date,
    required this.lessons,
    required this.subject,
    required this.teacher,
    required this.submitter,
    required this.reason,
    required this.type,
    required this.statusCode,
    required this.status,
    required this.isAbsence,
    required this.absenceLabel,
  });

  /// 例：`115-10-30`。
  final String date;

  /// 例：`01,02,N`。
  final String lessons;
  final String subject;
  final String teacher;

  /// 登錄者。
  final String submitter;
  final String reason;

  /// 假別（公假、事假…）。
  final String type;

  /// 核定狀態代碼（`null` 表示未核定）。
  final String? statusCode;

  /// 核定狀態文字（已核定、導師未審…）。
  final String status;

  /// 是否為曠課（校方以 `CUTCLASS_ID` 區分）。
  final bool isAbsence;
  final String absenceLabel;

  /// 給篩選器用的狀態鍵。
  String get statusKey => statusCode ?? 'null';
}

/// 課程缺曠統計（對應 `/user/absence-statistics`）。
class CourseAbsenceStat {
  const CourseAbsenceStat({
    required this.subject,
    required this.totalHours,
    required this.absentHours,
    required this.leaveHours,
    required this.deduct,
  });

  final String subject;
  final String totalHours;
  final String absentHours;
  final String leaveHours;
  final String deduct;

  double get absentValue => double.tryParse(absentHours) ?? 0;
  double get leaveValue => double.tryParse(leaveHours) ?? 0;
}

class AttendanceOverview {
  const AttendanceOverview({
    required this.semesters,
    required this.selected,
    required this.records,
    required this.stats,
  });

  final List<SemesterOption> semesters;
  final String selected;
  final List<AbsenceRecord> records;
  final List<CourseAbsenceStat> stats;
}
