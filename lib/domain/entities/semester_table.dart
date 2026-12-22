/// 學期選單與表格資料（成績／出缺勤共用的通用結構）。
library;

class SemesterOption {
  const SemesterOption(this.value, this.label);

  final String value;
  final String label;
}

/// 一個學期的表格資料：可選學期、目前選取學期、表頭與資料列。
class SemesterTable {
  const SemesterTable({
    required this.semesters,
    required this.selected,
    required this.rows,
    this.headers = const [],
    this.summary = '',
    this.passingScores = const [],
  });

  final List<SemesterOption> semesters;
  final String selected;
  final List<List<String>> rows;
  final List<String> headers;

  /// 成績摘要原文（API 的 `SCO_AVG`，例如
  /// 「學業平均：0.00  已取得累計學分：0    操行成績：0」）；其他表格為空字串。
  final String summary;

  /// 每列成績對應的及格分數（與 [rows] 等長；未提供時為 60）。
  /// 碩士班開課的課程為 70，大學部課程為 60。
  final List<int> passingScores;
}
