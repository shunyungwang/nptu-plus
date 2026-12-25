/// 把小工具需要的資料從校務系統同步到 Android 原生端。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/student_data_providers.dart';
import '../../core/errors/failures.dart';
import 'widget_bridge.dart';

class WidgetSyncResult {
  const WidgetSyncResult({
    required this.calendarCount,
    required this.courseCount,
    this.calendarError,
    this.timetableError,
  });

  final int calendarCount;
  final int courseCount;
  final Object? calendarError;
  final Object? timetableError;

  bool get hasError => calendarError != null || timetableError != null;
}

class WidgetSyncService {
  WidgetSyncService(this._ref);

  final Ref _ref;

  /// 同步目前月份行事曆與整週課表；任一項失敗不影響另一項。
  Future<WidgetSyncResult> syncAll() async {
    var calendarCount = 0;
    var courseCount = 0;
    Object? calendarError;
    Object? timetableError;

    try {
      calendarCount = await syncCalendar();
    } catch (error) {
      calendarError = error;
    }
    try {
      courseCount = await syncTimetable();
    } catch (error) {
      timetableError = error;
    }

    return WidgetSyncResult(
      calendarCount: calendarCount,
      courseCount: courseCount,
      calendarError: calendarError,
      timetableError: timetableError,
    );
  }

  /// 取得公開行事曆目前的月份，寫入小工具。
  Future<int> syncCalendar({DateTime? month}) async {
    final target = month ?? DateTime.now();
    final api = _ref.read(calendarApiProvider);
    final data = await api.fetch();
    if (!data.hasCalendar) {
      throw DataParseFailure(detail: '找不到行事曆資料來源');
    }
    final events = await api.fetchMonth(
      callbackUrl: data.callbackUrl,
      referer: data.interactiveUrl,
      month: target,
    );
    await WidgetBridge.saveCalendar(month: target, events: events);
    return events.length;
  }

  /// 讀取已登入帳號的課表，寫入小工具。
  ///
  /// 空清單不覆蓋小工具既有資料：校務系統偶爾回傳空結果，
  /// 不該因此把桌面上好好的課表清空。
  Future<int> syncTimetable() async {
    final courses = await _ref.read(coursesProvider.future);
    if (courses.isEmpty) return 0;
    await WidgetBridge.saveTimetable(courses);
    return courses.length;
  }
}

final widgetSyncProvider = Provider<WidgetSyncService>(
  (ref) => WidgetSyncService(ref),
);
