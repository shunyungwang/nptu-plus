import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/data/datasources/nptu_activity_api.dart';
import 'package:nptu_campus/features/activities/activities_page.dart';
import 'package:nptu_campus/features/student_data_providers.dart';

class _FakeActivityApi extends NptuActivityApi {
  _FakeActivityApi() : super(dio: Dio());

  @override
  Future<List<NptuActivity>> fetch() async => const [
    NptuActivity(
      id: '1',
      title: '報名中的活動',
      target: '全校同學',
      organizer: '課外活動組',
      admitted: 0,
      capacity: 60,
      waiting: 0,
      waitingCapacity: 10,
      activityStart: '2026/12/07 15:40:00',
      activityEnd: '2026/12/07 17:10:00',
      registerStart: '2026/10/27 10:00:00',
      registerEnd: '2026/12/01 17:00:01',
      status: '報名中',
      detailUrl: 'https://example.invalid/detail/1',
      signupUrl: 'https://example.invalid/signup/1',
    ),
    NptuActivity(
      id: '2',
      title: '已截止的活動',
      target: '全校同學',
      organizer: '教務處',
      admitted: 45,
      capacity: 45,
      waiting: 0,
      waitingCapacity: 5,
      activityStart: '2026/12/08 15:40:00',
      activityEnd: '2026/12/08 17:30:00',
      registerStart: '2026/10/05 08:30:00',
      registerEnd: '2026/11/30 12:00:00',
      status: '已截止',
      detailUrl: 'https://example.invalid/detail/2',
      signupUrl: '',
    ),
  ];
}

Future<void> _pump(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [activityApiProvider.overrideWithValue(_FakeActivityApi())],
      child: const MaterialApp(home: ActivitiesPage()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('活動頁載入列表，並可切換報名狀態', (tester) async {
    await _pump(tester);

    expect(find.text('活動報名'), findsOneWidget);
    expect(find.text('報名中的活動'), findsOneWidget);
    expect(find.text('已截止的活動'), findsOneWidget);
    expect(find.text('報名對象'), findsNWidgets(2));
    expect(find.text('主辦單位'), findsNWidgets(2));
    expect(find.text('課外活動組'), findsOneWidget);
    expect(find.text('全校同學'), findsNWidgets(2));
    expect(find.textContaining('錄取 0 / 60 人'), findsOneWidget);
    expect(find.textContaining('備取 0 / 10 人'), findsOneWidget);
    expect(find.textContaining('2026/12/07 15:40:00'), findsOneWidget);
    expect(find.text('我要報名'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, '報名中'));
    await tester.pumpAndSettle();
    expect(find.text('報名中的活動'), findsOneWidget);
    expect(find.text('已截止的活動'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, '已截止'));
    await tester.pumpAndSettle();
    expect(find.text('報名中的活動'), findsNothing);
    expect(find.text('已截止的活動'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
