import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/core/network/providers.dart';
import 'package:nptu_campus/features/learning_alert/learning_alert_page.dart';
import 'package:nptu_campus/features/reward/reward_punish_page.dart';

/// 依校務 API 的回應格式回假資料（`/options` 是物件、資料端點是陣列）。
class _FakeAdapter implements HttpClientAdapter {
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
            'default_semester': {'SYEAR': 115, 'SEME': 1},
          }
        : [
            {'TIME': '115-09-15', 'CONTENT': '記小功一次（測試資料）'},
          ];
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

void main() {
  testWidgets('個人獎懲頁會顯示 API 回傳的紀錄', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [dioProvider.overrideWithValue(_fakeDio())],
        child: const MaterialApp(home: RewardPunishPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('115學年第1學期'), findsOneWidget);
    expect(find.text('記小功一次（測試資料）'), findsOneWidget);
    expect(find.text('載入中'), findsNothing);
  });

  testWidgets('學習預警頁會顯示 API 回傳的紀錄', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [dioProvider.overrideWithValue(_fakeDio())],
        child: const MaterialApp(home: LearningAlertPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('記小功一次（測試資料）'), findsOneWidget);
  });
}

Dio _fakeDio() =>
    Dio(BaseOptions(baseUrl: 'https://example.invalid'))
      ..httpClientAdapter = _FakeAdapter();
