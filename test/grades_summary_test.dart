// 成績頁摘要：`/user/score` 回應的 `SCO_AVG` 帶有「學業平均／已取得累計學分／操行成績」，
// 過去只解析 score 陣列而沒有顯示。
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/data/datasources/rwd_student_api.dart';
import 'package:nptu_campus/features/grades/grades_page.dart';
import 'package:nptu_campus/features/student_data_providers.dart';

const _summary = '學業平均：0.00  已取得累計學分：0    操行成績：0';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.summary);

  final String summary;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final payload = options.path.endsWith('/options')
        ? {
            'semester': [
              {'value': '115-1', 'title': '115學年第1學期'},
            ],
            'default_semester': {'SYEAR': '115', 'SEME': '1'},
          }
        : {
            'score': [
              {
                'SUBJ_CN': '算術處理器設計與實作',
                'COURSE_CNAME': '專業',
                'MUST_TXT': '選',
                'CREDITS': 3,
                'SCORE_TXT': '92',
                'PASS_YN': 'Y',
              },
            ],
            'SCO_AVG': summary,
          };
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

Dio _fakeDio(String summary) =>
    Dio(BaseOptions(baseUrl: 'https://example.invalid'))
      ..httpClientAdapter = _FakeAdapter(summary);

Future<void> _pumpGrades(WidgetTester tester, String summary) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        // 直接用假的 Dio 建 RwdStudentApi，驗證真實的解析邏輯。
        studentDataApiProvider.overrideWithValue(RwdStudentApi(_fakeDio(summary))),
      ],
      child: const MaterialApp(home: GradesPage()),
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
  });

  testWidgets('SCO_AVG 為空時不顯示摘要卡', (tester) async {
    await _pumpGrades(tester, '');

    expect(find.text('學業平均'), findsNothing);
    expect(find.text('操行成績'), findsNothing);
    expect(find.text('算術處理器設計與實作'), findsOneWidget);
  });
}
