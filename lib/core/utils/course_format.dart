/// 課程欄位的顯示整理。
///
/// 校務系統 A0515S 的欄位帶有校內代碼，例如授課教師 `王隆仁(227001)`、
/// 學分 `3.00`；直接顯示會把內部代碼當成課程資訊。
library;

/// `王隆仁(227001)` → `王隆仁`；`甲(1)、乙(2)` 這類只有一位數的括號保留原樣。
String cleanTeacherName(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return value;
  final cleaned = value
      .replaceAll(RegExp(r'\(\s*[0-9][0-9\-]*\s*\)'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return cleaned.isEmpty ? value : cleaned;
}

/// `3.00` → `3`；`0.50` → `0.5`；其他格式原樣回傳。
String formatCredits(String raw) {
  final value = double.tryParse(raw.trim().replaceAll(',', ''));
  if (value == null) return raw.trim();
  if (value == value.roundToDouble()) return value.round().toString();
  return value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
}
