// 成績頁：`/user/score` 回應的 `SCO_AVG` 摘要、欄位顯示、依每門課的開課班級著色
// （大學部課程低於 60 分紅色、碩士班課程低於 70 分紅色，及格為藍色）。
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/app/providers.dart';
import 'package:nptu_campus/app/student_data_providers.dart';
import 'package:nptu_campus/core/theme/app_colors.dart';
import 'package:nptu_campus/core/theme/app_theme.dart';
import 'package:nptu_campus/data/datasources/rwd_student_api.dart';
import 'package:nptu_campus/domain/entities/semester_table.dart';
import 'package:nptu_campus/features/grades/grades_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _summary = '學業平均：0.00  已取得累計學分：0    操行成績：0';

const List<Map<String, dynamic>> _defaultScores = [
  <String, dynamic>{
    'SUBJ_CN': '算術處理器設計與實作',
    'COURSE_CNAME': '專業',
    'MUST_TXT': '選',
    'CREDITS': 3,
    'SCORE_TXT': '92',
    'PASS_YN': 'Y',
  },
];

const List<Map<String, dynamic>> _defaultTimetable = [
  <String, dynamic>{'SUBJ_CNAME': '專題討論(一)', 'DIVS_CNAME': '資工碩'},
];

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(
    this.summary, {
    this.scores = _defaultScores,
    this.timetable = _defaultTimetable,
  });

  final String summary;
  final List<Map<String, dynamic>> scores;
  final List<Map<String, dynamic>> timetable;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    final Object payload;
    if (path.endsWith('/score/options')) {
      payload = {
        'semester': [
          {'value': '115-1', 'title': '115學年第1學期'},
        ],
        'default_semester': {'SYEAR': '115', 'SEME': '1'},
      };
    } else if (path.endsWith('/timetable/options')) {
      payload = {'default_phase': 4};
    } else if (path.endsWith('/timetable')) {
      payload = timetable;
    } else {
      payload = {'score': scores, 'SCO_AVG': summary};
    }
    return ResponseBody.fromString(
      jsonEncode(payload),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Dio _fakeDio(
  String summary, {
  List<Map<String, dynamic>> scores = _defaultScores,
  List<Map<String, dynamic>> timetable = _defaultTimetable,
}) => Dio(BaseOptions(baseUrl: 'https://example.invalid'))
  ..httpClientAdapter = _FakeAdapter(
    summary,
    scores: scores,
    timetable: timetable,
  );

Future<void> _pumpGrades(WidgetTester tester, String summary) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        // 直接用假的 Dio 建 RwdStudentApi，驗證真實的解析邏輯。
        studentDataApiProvider.overrideWithValue(
          RwdStudentApi(_fakeDio(summary)),
        ),
      ],
      child: const MaterialApp(home: GradesPage()),
    ),
  );
  await tester.pumpAndSettle();
}

Future<Color?> _colorOfText(WidgetTester tester, String text) async =>
    tester.widget<Text>(find.text(text)).style?.color;

/// 用本機測試帳號登入後開啟成績頁。
Future<void> _pumpDemoAccount(WidgetTester tester, String account) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(container.dispose);
  await container
      .read(authStatusProvider.notifier)
      .signIn(account: account, password: account);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(theme: buildLightTheme(), home: const GradesPage()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('成績頁顯示 SCO_AVG 的學業平均、累計學分與操行成績', (tester) async {
    await _pumpGrades(tester, _summary);

    expect(find.text('學業平均'), findsOneWidget);
    expect(find.text('0.00'), findsOneWidget);
    expect(find.text('已取得累計學分'), findsOneWidget);
    // 累計學分與操行成績都是 0。
    expect(find.text('0'), findsNWidgets(2));
    expect(find.text('操行成績'), findsOneWidget);
    expect(find.text('算術處理器設計與實作'), findsOneWidget);
    // 課程類別、必選修與學分顯示在同一行。
    expect(find.text('專業 · 選 · 3 學分'), findsOneWidget);
  });

  testWidgets('SCO_AVG 為空時不顯示摘要卡', (tester) async {
    await _pumpGrades(tester, '');

    expect(find.text('學業平均'), findsNothing);
    expect(find.text('操行成績'), findsNothing);
    expect(find.text('算術處理器設計與實作'), findsOneWidget);
  });

  testWidgets('低於 60 分的成績是紅色，60 分以上是藍色', (tester) async {
    const table = SemesterTable(
      semesters: [],
      selected: '115-1',
      headers: ['科目', '課程名稱', '必選修', '學分', '成績'],
      rows: [
        ['A', '科目一', '選', '3', '92'],
        ['B', '科目二', '選', '3', '60'],
        ['C', '科目三', '選', '3', '59'],
        ['D', '科目四', '選', '1', '通過'],
      ],
    );
    final theme = buildLightTheme();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gradesProvider.overrideWith((ref, semester) async => table),
        ],
        child: MaterialApp(theme: theme, home: const GradesPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(await _colorOfText(tester, '92'), AppSemanticColors.passLight);
    expect(await _colorOfText(tester, '60'), AppSemanticColors.passLight);
    expect(await _colorOfText(tester, '59'), theme.colorScheme.error);
    // 非數字成績維持預設文字色。
    expect(
      await _colorOfText(tester, '通過'),
      theme.textTheme.titleMedium?.color,
    );
  });

  testWidgets('每門課依自己的及格分數著色：碩士課 69 分紅、大學部課 65 分藍', (tester) async {
    const table = SemesterTable(
      semesters: [],
      selected: '115-1',
      headers: ['科目', '課程名稱', '必選修', '學分', '成績'],
      passingScores: [70, 60],
      rows: [
        ['碩士課', '專業', '選', '3', '69'],
        ['大學部課', '專業', '選', '3', '65'],
      ],
    );
    final theme = buildLightTheme();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gradesProvider.overrideWith((ref, semester) async => table),
        ],
        child: MaterialApp(theme: theme, home: const GradesPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(await _colorOfText(tester, '69'), theme.colorScheme.error);
    expect(await _colorOfText(tester, '65'), AppSemanticColors.passLight);
  });

  testWidgets('測試帳號 test（大學部）低於 60 紅色、60 以上藍色', (tester) async {
    await _pumpDemoAccount(tester, 'test');
    final theme = buildLightTheme();

    expect(await _colorOfText(tester, '59'), theme.colorScheme.error);
    expect(await _colorOfText(tester, '60'), AppSemanticColors.passLight);
    expect(await _colorOfText(tester, '88'), AppSemanticColors.passLight);
  });

  testWidgets('測試帳號 test1（碩士班）低於 70 紅色、70 以上藍色', (tester) async {
    await _pumpDemoAccount(tester, 'test1');
    final theme = buildLightTheme();

    expect(await _colorOfText(tester, '69'), theme.colorScheme.error);
    expect(await _colorOfText(tester, '70'), AppSemanticColors.passLight);
    expect(await _colorOfText(tester, '75'), AppSemanticColors.passLight);
    expect(find.text('92'), findsOneWidget);
  });

  test('每門課依課表的開課班級決定及格分數（碩士 70、大學部 60）', () async {
    final api = RwdStudentApi(
      _fakeDio(
        _summary,
        scores: const [
          {'SUBJ_CN': '專題討論(一)', 'SCORE_TXT': '69'},
          {'SUBJ_CN': '多媒體通訊', 'SCORE_TXT': '65'},
        ],
        timetable: const [
          {'SUBJ_CNAME': '專題討論(一)', 'DIVS_CNAME': '資工碩'},
          {'SUBJ_CNAME': '多媒體通訊', 'DIVS_CNAME': '資工三A'},
        ],
      ),
    );
    final table = await api.grades();
    expect(table.passingScores, [70, 60]);
  });

  test('課表查不到該科目時，及格分數以 60 分為準', () async {
    final api = RwdStudentApi(
      _fakeDio(
        _summary,
        scores: const [
          {'SUBJ_CN': '查不到的科目', 'SCORE_TXT': '65'},
        ],
        timetable: const [],
      ),
    );
    final table = await api.grades();
    expect(table.passingScores, [60]);
  });
}
