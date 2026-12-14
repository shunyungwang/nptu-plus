import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/data/datasources/nptu_calendar_api.dart';
import 'package:nptu_campus/features/calendar/calendar_page.dart';
import 'package:nptu_campus/features/student_data_providers.dart';

class _FakeCalendarApi extends NptuCalendarApi {
  _FakeCalendarApi() : super(dio: Dio());

  @override
  Future<NptuCalendarData> fetch() async => const NptuCalendarData(
    entries: [
      NptuCalendarEntry(
        title: '【行事曆】國立屏東大學115學年度行事曆',
        date: '2026-03-23',
        url: 'https://example.invalid/calendar/115',
      ),
    ],
    interactiveUrl: 'https://script.google.com/macros/s/example/exec',
    callbackUrl: 'https://script.google.com/macros/s/example/callback',
  );

  @override
  Future<List<NptuCalendarEvent>> fetchMonth({
    required String callbackUrl,
    required String referer,
    required DateTime month,
  }) async => const [
    NptuCalendarEvent(
      title: '期末考試(正常上課)(課務組)',
      description: '請攜帶學生證。',
      firstDay: '2026-12-14',
      lastDay: '2026-12-18',
      start: '2026-12-13T16:00:00.000Z',
      end: '2026-12-18T16:00:00.000Z',
      allDay: true,
    ),
    NptuCalendarEvent(
      title: '專題演講',
      description: '',
      firstDay: '2026-12-15',
      lastDay: '2026-12-15',
      start: '2026-12-14T16:00:00.000Z',
      end: '2026-12-15T16:00:00.000Z',
      allDay: true,
    ),
  ];
}

Future<void> _pump(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [calendarApiProvider.overrideWithValue(_FakeCalendarApi())],
      child: MaterialApp(home: CalendarPage(now: DateTime(2026, 12, 14))),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('行事曆頁以原生月曆顯示活動，表格預設今天', (tester) async {
    tester.view.physicalSize = const Size(824, 1830);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pump(tester);

    expect(find.text('行事曆'), findsOneWidget);
    expect(find.text('2026 年 12 月'), findsOneWidget);
    expect(find.text('今天'), findsNothing);
    expect(find.text('期末考試(正常上課)(課務組)'), findsWidgets);
    expect(find.text('12/14（一）活動'), findsOneWidget);
    expect(find.text('活動'), findsOneWidget);
    expect(find.text('日期'), findsOneWidget);
    expect(find.text('本月活動'), findsNothing);
    expect(find.text('學年行事曆公告'), findsNothing);
    expect(find.text('115 學年度'), findsNothing);

    final table = find.byKey(const Key('calendar-day-table'));
    expect(
      find.descendant(of: table, matching: find.text('期末考試(正常上課)(課務組)')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: table, matching: find.text('專題演講')),
      findsNothing,
    );

    await tester.tap(find.text('15'));
    await tester.pumpAndSettle();

    expect(find.text('12/15（二）活動'), findsOneWidget);
    expect(
      find.descendant(of: table, matching: find.text('專題演講')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: table, matching: find.text('期末考試(正常上課)(課務組)')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄螢幕不溢位', (tester) async {
    tester.view.physicalSize = const Size(320 * 2, 640 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pump(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('2026 年 12 月'), findsOneWidget);
  });
}
