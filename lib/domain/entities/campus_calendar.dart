/// 課務組行事曆的資料型別。
library;

/// 一個學年行事曆公告。
class NptuCalendarEntry {
  const NptuCalendarEntry({
    required this.title,
    required this.date,
    required this.url,
  });

  final String title;
  final String date;
  final String url;

  /// 例：`115 學年度`；標題沒有學年度時為空字串。
  String get yearLabel {
    final match = RegExp(r'(\d{3})\s*學年度').firstMatch(title);
    return match == null ? '' : '${match.group(1)} 學年度';
  }

  /// 去掉標題開頭的「【行事曆】」，方便卡片顯示。
  String get displayTitle =>
      title.replaceFirst(RegExp(r'^【行事曆】\s*'), '').trim();
}

/// 行事曆中的一筆活動。
class NptuCalendarEvent {
  const NptuCalendarEvent({
    required this.title,
    required this.description,
    required this.firstDay,
    required this.lastDay,
    required this.start,
    required this.end,
    required this.allDay,
  });

  final String title;
  final String description;

  /// 活動涵蓋的第一天與最後一天（`yyyy-MM-dd`，台北時間）。
  final String firstDay;
  final String lastDay;

  /// 原始 ISO 時間，保留給後續需要的畫面。
  final String start;
  final String end;
  final bool allDay;

  /// 例：`12/14` 或 `12/14 – 12/18`。
  String get dateLabel {
    final first = _shortDate(firstDay);
    if (first.isEmpty) return '';
    final last = _shortDate(lastDay);
    if (last.isEmpty || last == first) return first;
    return '$first – $last';
  }

  /// 這筆活動是否涵蓋某一天。
  bool occursOn(DateTime day) {
    if (firstDay.isEmpty) return false;
    final key = _dateKey(day);
    final last = lastDay.isEmpty ? firstDay : lastDay;
    return key.compareTo(firstDay) >= 0 && key.compareTo(last) <= 0;
  }
}

/// 行事曆頁的資料：學年公告列表與互動行事曆事件介面。
class NptuCalendarData {
  const NptuCalendarData({
    required this.entries,
    required this.interactiveUrl,
    required this.callbackUrl,
  });

  final List<NptuCalendarEntry> entries;
  final String interactiveUrl;

  /// Google Apps Script 的 `callback` 網址；用來取得每月事件。
  final String callbackUrl;

  bool get hasCalendar => callbackUrl.isNotEmpty;
}

String _dateKey(DateTime day) =>
    '${day.year}-${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

String _shortDate(String raw) {
  final match = RegExp(r'^\d{4}-(\d{2})-(\d{2})$').firstMatch(raw);
  if (match == null) return raw;
  return '${match.group(1)}/${match.group(2)}';
}
