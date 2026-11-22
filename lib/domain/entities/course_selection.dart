/// 選課查詢的資料：學期、選課階段與已選課程。
library;

import 'semester_table.dart';

/// 一個選課階段（對應校方 `PHASE` 參數）。
class CourseSelectionPhase {
  const CourseSelectionPhase(this.value, this.label);

  final int value;
  final String label;
}

/// 校方 WebApp 的選課階段清單。
const List<CourseSelectionPhase> kCourseSelectionPhases = [
  CourseSelectionPhase(1, '獎勵預選課程'),
  CourseSelectionPhase(2, '第1次選課'),
  CourseSelectionPhase(3, '第2次選課'),
  CourseSelectionPhase(4, '選課完成'),
];

class CourseSelectionData {
  const CourseSelectionData({
    required this.semesters,
    required this.selected,
    required this.phase,
    required this.rows,
  });

  final List<SemesterOption> semesters;

  /// 目前顯示的學期（`115-1`）。
  final String selected;

  /// 目前顯示的選課階段（1～4）。
  final int phase;

  /// 每個上課節次一列，UI 再依開課號碼合併。
  final List<Map<String, String>> rows;
}
