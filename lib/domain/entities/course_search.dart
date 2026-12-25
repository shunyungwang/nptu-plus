/// 課程查詢相關的資料型別。
library;

import 'semester_table.dart';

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
