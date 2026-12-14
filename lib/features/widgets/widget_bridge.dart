/// Flutter 與 Android 桌面小工具之間的資料橋接。
///
/// 小工具由 Android 原生 RemoteViews 繪製，不啟動 Flutter。App 把
/// 行事曆與課表整理成小工具需要的格式，透過 MethodChannel 寫入原生
/// SharedPreferences，並立即要求更新小工具。
library;

import 'dart:convert';

import 'package:flutter/services.dart' show MethodChannel;

import '../../core/utils/course_format.dart';
import '../../core/utils/period_format.dart';
import '../../data/datasources/nptu_calendar_api.dart';

class WidgetBridge {
  const WidgetBridge._();

  static const MethodChannel channel = MethodChannel(
    'tw.edu.nptu.campus/widgets',
  );

  /// 儲存目前月份的行事曆事件。原生端會用今天日期篩選。
  static Future<void> saveCalendar({
    required DateTime month,
    required List<NptuCalendarEvent> events,
  }) async {
    await channel.invokeMethod<void>('saveCalendar', {
      'month': monthKey(month),
      'events': jsonEncode([
        for (final event in events) calendarEventToWidget(event),
      ]),
    });
  }

  /// 儲存整週課表。每一天是一串課程（名稱與節次）。
  static Future<void> saveTimetable(List<Map<String, String>> courses) async {
    await channel.invokeMethod<void>('saveTimetable', {
      'days': jsonEncode(timetableDays(courses)),
    });
  }

  /// 登出時清除課表，避免下一位使用者看到上一個帳號的課程。
  static Future<void> clearTimetable() async {
    await channel.invokeMethod<void>('clearTimetable');
  }

  static String monthKey(DateTime month) =>
      '${month.year}-${month.month.toString().padLeft(2, '0')}';

  /// 小工具只需要標題與日期範圍，不傳完整描述。
  static Map<String, Object?> calendarEventToWidget(NptuCalendarEvent event) =>
      {
        'title': event.title,
        'firstDay': event.firstDay,
        'lastDay': event.lastDay,
        'dateLabel': event.dateLabel,
      };

  /// 把校務系統課程整理成 `1..7` 的每日課程清單，依節次排序。
  ///
  /// 每筆課程帶有 `order`、`start`、`end`，Android 端用這些欄位把課程
  /// 放進左側時間軸的對應列。
  static Map<String, List<Map<String, String>>> timetableDays(
    List<Map<String, String>> courses,
  ) {
    final result = <String, List<Map<String, String>>>{
      for (var day = 1; day <= 7; day++) '$day': <Map<String, String>>[],
    };
    final seen = <String>{};

    for (final course in courses) {
      final weekdays = _weekdays(course['weekday'] ?? '');
      if (weekdays.isEmpty) continue;
      final name = (course['name'] ?? '').trim();
      if (name.isEmpty) continue;
      final teacher = cleanTeacherName(course['teacher'] ?? '');
      final codes = _periodCodes(course['period'] ?? '');
      final slots = _slots.where((slot) => codes.contains(slot.code));
      final period = formatPeriodRange(course['period'] ?? '');
      for (final slot in slots) {
        final item = {
          'name': name,
          'teacher': teacher,
          'period': period,
          'code': slot.code,
          'order': _slots.indexOf(slot).toString(),
          'start': slot.start,
          'end': slot.end,
        };
        for (final day in weekdays) {
          final key = '$day|$name|${slot.code}';
          if (!seen.add(key)) continue;
          result['$day']!.add(item);
        }
      }
    }

    for (final day in result.values) {
      day.sort(
        (a, b) => _order(a['order'] ?? '').compareTo(_order(b['order'] ?? '')),
      );
    }
    return result;
  }

  static Set<int> _weekdays(String value) =>
      RegExp(r'\d+')
          .allMatches(value)
          .map((match) => int.tryParse(match.group(0) ?? ''))
          .whereType<int>()
          .where((day) => day >= 1 && day <= 7)
          .toSet();

  static int _order(String value) => int.tryParse(value) ?? 99;

  static Set<String> _periodCodes(String raw) {
    final result = <String>{};
    final value = raw.trim().toUpperCase();
    if (value.isEmpty) return result;

    for (final match in RegExp(r'[MNABCD]').allMatches(value)) {
      final code = match.group(0)!;
      if (_slots.any((slot) => slot.code == code)) result.add(code);
    }

    var tokens = value
        .split(RegExp(r'[^0-9]+'))
        .where((token) => token.isNotEmpty)
        .toList();
    if (tokens.length == 1 && tokens.single.length > 2) {
      final digits = tokens.single;
      final chunks = <String>[];
      for (var end = digits.length; end > 0; end -= 2) {
        chunks.insert(0, digits.substring(end - 2 < 0 ? 0 : end - 2, end));
      }
      tokens = chunks;
    }
    for (final token in tokens) {
      final period = int.tryParse(token);
      if (period == null) continue;
      final code = period.toString().padLeft(2, '0');
      if (_slots.any((slot) => slot.code == code)) result.add(code);
    }
    return result;
  }

  static const List<({String code, String start, String end})> _slots = [
    (code: 'M', start: '07:00', end: '07:50'),
    (code: '01', start: '08:00', end: '08:50'),
    (code: '02', start: '09:00', end: '09:50'),
    (code: '03', start: '10:10', end: '11:00'),
    (code: '04', start: '11:10', end: '12:00'),
    (code: 'N', start: '12:10', end: '13:00'),
    (code: '05', start: '13:30', end: '14:20'),
    (code: '06', start: '14:30', end: '15:20'),
    (code: '07', start: '15:40', end: '16:30'),
    (code: '08', start: '16:40', end: '17:30'),
    (code: '09', start: '17:35', end: '18:25'),
    (code: 'A', start: '18:30', end: '19:15'),
    (code: 'B', start: '19:20', end: '20:05'),
    (code: 'C', start: '20:10', end: '20:55'),
    (code: 'D', start: '21:00', end: '21:45'),
  ];
}
