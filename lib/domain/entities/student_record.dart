/// 個人紀錄（獎懲、學習預警）的資料型別。
library;

import 'semester_table.dart';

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
