import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/data/datasources/nptu_calendar_api.dart';
import 'package:nptu_campus/features/widgets/widget_bridge.dart';

void main() {
  test('行事曆事件只傳小工具需要的欄位', () {
    const event = NptuCalendarEvent(
      title: '期末考試(正常上課)(課務組)',
      description: '請攜帶學生證。',
      firstDay: '2026-12-14',
      lastDay: '2026-12-18',
      start: '2026-12-13T16:00:00.000Z',
      end: '2026-12-18T16:00:00.000Z',
      allDay: true,
    );

    expect(WidgetBridge.calendarEventToWidget(event), {
      'title': '期末考試(正常上課)(課務組)',
      'firstDay': '2026-12-14',
      'lastDay': '2026-12-18',
      'dateLabel': '12/14 – 12/18',
    });
    expect(WidgetBridge.monthKey(DateTime(2026, 12)), '2026-12');
  });

  test('課表依星期分組並依節次排序', () {
    final days = WidgetBridge.timetableDays([
      {
        'name': '微積分',
        'teacher': '王小明(1234)',
        'weekday': '1,3',
        'period': '0607',
      },
      {'name': '國文', 'teacher': '陳老師', 'weekday': '1', 'period': '02'},
      {'name': '', 'weekday': '2', 'period': '03'},
    ]);

    expect(days['1'], [
      {
        'name': '國文',
        'teacher': '陳老師',
        'period': '2 節',
        'code': '02',
        'order': '2',
        'start': '09:00',
        'end': '09:50',
      },
      {
        'name': '微積分',
        'teacher': '王小明',
        'period': '6–7 節',
        'code': '06',
        'order': '7',
        'start': '14:30',
        'end': '15:20',
      },
      {
        'name': '微積分',
        'teacher': '王小明',
        'period': '6–7 節',
        'code': '07',
        'order': '8',
        'start': '15:40',
        'end': '16:30',
      },
    ]);
    expect(days['3'], [
      {
        'name': '微積分',
        'teacher': '王小明',
        'period': '6–7 節',
        'code': '06',
        'order': '7',
        'start': '14:30',
        'end': '15:20',
      },
      {
        'name': '微積分',
        'teacher': '王小明',
        'period': '6–7 節',
        'code': '07',
        'order': '8',
        'start': '15:40',
        'end': '16:30',
      },
    ]);
    expect(days['2'], isEmpty);
    expect(days['7'], isEmpty);
  });

  test('同一課程的星期與節次會展開，且不重複', () {
    final days = WidgetBridge.timetableDays([
      {'name': '體育', 'teacher': '李教練', 'weekday': '2,2', 'period': '05,05'},
    ]);

    expect(days['2'], [
      {
        'name': '體育',
        'teacher': '李教練',
        'period': '5 節',
        'code': '05',
        'order': '6',
        'start': '13:30',
        'end': '14:20',
      },
    ]);
  });
}
