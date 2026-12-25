/// 校內活動報名的資料型別。
library;

/// 一筆校內活動。
class NptuActivity {
  const NptuActivity({
    required this.id,
    required this.title,
    required this.target,
    required this.organizer,
    required this.admitted,
    required this.capacity,
    required this.waiting,
    required this.waitingCapacity,
    required this.activityStart,
    required this.activityEnd,
    required this.registerStart,
    required this.registerEnd,
    required this.status,
    required this.detailUrl,
    required this.signupUrl,
  });

  final String id;
  final String title;

  /// 報名對象。
  final String target;

  /// 主辦單位。
  final String organizer;

  /// 目前已錄取人數；校方未顯示時為 null（視為 0）。
  final int? admitted;

  /// 錄取名額。
  final int capacity;

  /// 目前備取人數；校方未顯示時為 null（視為 0）。
  final int? waiting;

  /// 備取名額。
  final int waitingCapacity;

  final String activityStart;
  final String activityEnd;
  final String registerStart;
  final String registerEnd;

  /// `報名中`、`已截止` 或 `已額滿`。
  final String status;

  final String detailUrl;
  final String signupUrl;

  bool get canRegister => signupUrl.isNotEmpty;

  /// 活動開始日期，例：`12/07`。
  String get shortDate => _shortDate(activityStart);

  /// 活動年份，例：`2026`。
  String get year =>
      RegExp(r'^(\d{4})[-/]').firstMatch(activityStart)?.group(1) ?? '';

  /// 報名截止日期，例：`12/01`。
  String get registrationDeadline => _shortDate(registerEnd);

  /// 例：`錄取 85 / 200 人`。
  String get admittedLabel => '錄取 ${admitted ?? 0} / $capacity 人';

  /// 例：`備取 0 / 10 人`。
  String get waitingLabel => '備取 ${waiting ?? 0} / $waitingCapacity 人';

  /// 活動起迄，含星期；例：`2026/12/07 15:40:00 (一)`。
  String get activityRange {
    if (activityStart.isEmpty) return '';
    if (activityEnd.isEmpty) return _withWeekday(activityStart);
    return '${_withWeekday(activityStart)}\n～ ${_withWeekday(activityEnd)}';
  }

  /// 報名起迄，含星期。
  String get registrationRange {
    if (registerStart.isEmpty) return '';
    if (registerEnd.isEmpty) return _withWeekday(registerStart);
    return '${_withWeekday(registerStart)}\n～ ${_withWeekday(registerEnd)}';
  }
}

String _withWeekday(String raw) {
  if (raw.isEmpty) return '';
  final match = RegExp(r'(\d{4})/(\d{1,2})/(\d{1,2})').firstMatch(raw);
  if (match == null) return raw;
  final date = DateTime.tryParse(
    '${match.group(1)}-${match.group(2)!.padLeft(2, '0')}-'
    '${match.group(3)!.padLeft(2, '0')}',
  );
  if (date == null) return raw;
  const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
  return '$raw (${weekdays[date.weekday - 1]})';
}

String _shortDate(String raw) {
  final match = RegExp(r'\d{4}[-/](\d{1,2})[-/](\d{1,2})').firstMatch(raw);
  if (match == null) return '';
  return '${match.group(1)!.padLeft(2, '0')}/'
      '${match.group(2)!.padLeft(2, '0')}';
}
