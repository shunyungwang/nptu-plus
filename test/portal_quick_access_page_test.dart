import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/app/providers.dart';
import 'package:nptu_campus/data/contracts/portal_api.dart';
import 'package:nptu_campus/domain/entities/portal.dart';
import 'package:nptu_campus/features/portal/portal_page.dart';
import 'package:nptu_campus/features/portal/portal_quick_access.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _entry = PortalMenuEntry(
  code: 'A0207S',
  title: '個人資料查詢',
  url: 'https://webap.nptu.edu.tw/Web/A02/A0207SPage.aspx',
);

class _FakePortalApi implements PortalApi {
  @override
  Future<bool> isLoggedIn() async => true;

  @override
  Future<PortalOverview> loadOverview() async => const PortalOverview(
    title: '國立屏東大學 主選單 114 學年 第 1 學期',
    markdown: '',
    header: PortalHeaderInfo(userName: '王小明', onlineCount: 3),
    menu: [
      PortalMenuGroup(
        title: '個人資料',
        entries: [
          _entry,
          PortalMenuEntry(
            code: 'A0210S',
            title: '聯絡資訊查詢',
            url: 'https://webap.nptu.edu.tw/Web/A02/A0210SPage.aspx',
          ),
        ],
      ),
    ],
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} 未實作');
}

Future<SharedPreferences> _pump(
  WidgetTester tester, {
  Map<String, Object> stored = const {},
}) async {
  SharedPreferences.setMockInitialValues(stored);
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        portalApiProvider.overrideWithValue(_FakePortalApi()),
      ],
      child: const MaterialApp(home: PortalPage()),
    ),
  );
  await tester.pumpAndSettle();
  return prefs;
}

void main() {
  testWidgets('快速存取一開始是空的，按星號後功能會固定在最上面', (tester) async {
    final prefs = await _pump(tester);

    expect(find.text('快速存取'), findsOneWidget);
    expect(find.text('還沒有快速存取'), findsOneWidget);
    expect(find.text('個人資料查詢'), findsNothing);

    // 打開分類面板，在功能右側按星號。
    await tester.tap(find.text('個人資料'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('加入快速存取').first);
    await tester.pumpAndSettle();
    // 關閉面板（點面板上方的遮罩）。
    await tester.tapAt(const Offset(400, 20));
    await tester.pumpAndSettle();

    expect(find.text('還沒有快速存取'), findsNothing);
    expect(find.text('個人資料查詢'), findsOneWidget);
    expect(
      prefs.getStringList(PortalQuickAccessController.storageKey),
      hasLength(1),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('已存的快速存取在開啟頁面時就顯示', (tester) async {
    await _pump(
      tester,
      stored: {
        PortalQuickAccessController.storageKey: [
          jsonEncode({'code': 'A0207S', 'title': '個人資料查詢', 'url': _entry.url}),
        ],
      },
    );

    expect(find.text('還沒有快速存取'), findsNothing);
    expect(find.text('個人資料查詢'), findsOneWidget);
    expect(find.byTooltip('從快速存取移除'), findsOneWidget);
    // 只有一項時不顯示排序按鈕。
    expect(find.text('編輯排序'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('兩項以上快速存取可以開啟面板調整順序', (tester) async {
    await _pump(
      tester,
      stored: {
        PortalQuickAccessController.storageKey: [
          jsonEncode({'code': 'A0207S', 'title': '個人資料查詢', 'url': _entry.url}),
          jsonEncode({
            'code': 'A0210S',
            'title': '聯絡資訊查詢',
            'url': 'https://webap.nptu.edu.tw/Web/A02/A0210SPage.aspx',
          }),
        ],
      },
    );

    await tester.tap(find.text('編輯排序'));
    await tester.pumpAndSettle();

    expect(find.text('調整快速存取順序'), findsOneWidget);
    expect(find.byIcon(Icons.drag_handle), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
