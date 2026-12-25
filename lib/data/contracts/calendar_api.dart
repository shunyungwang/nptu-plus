/// 課務組公開行事曆 API 介面（data 層，正式版由 NptuCalendarApi 實作）。
library;

import '../../domain/entities/campus_calendar.dart';

abstract class CalendarApi {
  /// 取得學年行事曆公告與互動行事曆網址。
  Future<NptuCalendarData> fetch();

  /// 取得指定月份的事件。
  Future<List<NptuCalendarEvent>> fetchMonth({
    required String callbackUrl,
    required String referer,
    required DateTime month,
  });
}
