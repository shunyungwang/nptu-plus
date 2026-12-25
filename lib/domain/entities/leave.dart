/// 請假相關的資料型別與節次對照。
library;

import 'semester_table.dart';

/// 一個請假節次（顯示標籤與 API 數值）。
class LeaveLesson {
  const LeaveLesson(this.label, this.value);

  final String label;
  final int value;
}

/// 請假節次：標籤與校方 API 的數值對照（取自 RWD WebApp 的請假表單）。
///
/// 只有 15 個節次，沒有 10～14 節；`9` 與 `A` 是不同節次
/// （`9` 是 08-09 合併節，`A` 才是第 9 節）。
const List<LeaveLesson> kLeaveLessons = [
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
int leaveLessonValue(String label) {
  for (final lesson in kLeaveLessons) {
    if (lesson.label == label) return lesson.value;
  }
  return int.tryParse(label) ?? 0;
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
