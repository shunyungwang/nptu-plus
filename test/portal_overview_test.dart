// 入口頁：頁首（使用者名稱、線上人數）、功能分類方塊，以及模組頁下拉選單的互動。
// 使用實際爬取的 analysis/crawl（Main.aspx、MenuTree.aspx、B0105S）。
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/app/providers.dart';
import 'package:nptu_campus/core/theme/app_theme.dart';
import 'package:nptu_campus/data/contracts/module_api.dart';
import 'package:nptu_campus/data/datasources/webforms_module_api.dart';
import 'package:nptu_campus/data/datasources/webforms_portal_api.dart';
import 'package:nptu_campus/domain/entities/module.dart';
import 'package:nptu_campus/domain/entities/portal.dart';
import 'package:nptu_campus/features/portal/portal_module_page.dart';
import 'package:nptu_campus/features/portal/portal_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _read(String path) =>
    utf8.decode(File(path).readAsBytesSync(), allowMalformed: true);

final bool _hasCrawl = File('analysis/crawl/main.html').existsSync();

void main() {
  test('頁首解析出使用者名稱與線上人數', () {
    const html = '''
<span id="CommonHeader_lblName" class="Word1">王小明(正式伺服器)</span>
<img alt="線上人數" title="線上人數" src="x.png" /> <font color="white">34人</font>
''';
    final header = parsePortalHeader(html);
    expect(header.userName, '王小明');
    expect(header.onlineCount, 34);
    expect(parsePortalHeader('').onlineCount, isNull);
    expect(parsePortalHeader('<html></html>').userName, '');
  });

  test('實際首頁可解析出名稱與線上人數', () {
    if (!_hasCrawl) return markTestSkipped('沒有爬取資料');
    final header = parsePortalHeader(_read('analysis/crawl/main.html'));
    expect(header.userName, isNotEmpty);
    expect(header.userName, isNot(contains('伺服器')));
    expect(header.onlineCount, isNotNull);
    expect(header.onlineCount, greaterThan(0));
  });

  test('功能選單涵蓋全部 101 個模組', () {
    if (!_hasCrawl) return markTestSkipped('沒有爬取資料');
    final groups = parsePortalMenu(_read('analysis/crawl/menutree.html'));
    final entries = groups.expand((group) => group.entries).toList();
    final expected =
        (jsonDecode(_read('analysis/crawl/menu_items.json')) as List).length;
    expect(expected, 101);
    expect(entries.length, expected);
    expect(groups.length, greaterThanOrEqualTo(29));
    for (final group in groups) {
      expect(group.title, isNot(matches(RegExp(r'^[A-Z]\d+\s'))));
    }
  });

  testWidgets('功能方塊可顯示並點擊進入功能', (tester) async {
    if (!_hasCrawl) return markTestSkipped('沒有爬取資料');
    tester.view.physicalSize = const Size(1080, 12000);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final groups = parsePortalMenu(_read('analysis/crawl/menutree.html'));
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    PortalMenuGroup? opened;
    PortalMenuEntry? picked;
    await tester.pumpWidget(
      // 功能面板右側有「加入快速存取」的星號，需要 ProviderScope。
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          theme: buildLightTheme(),
          home: Scaffold(
            body: Builder(
              builder: (context) => ListView(
                children: [
                  PortalMenuGrid(
                    groups: groups,
                    onOpenGroup: (group) {
                      opened = group;
                      showMenuGroupSheet(context, group, (e) => picked = e);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text(groups.first.title).last);
    await tester.pumpAndSettle();
    expect(opened?.title, groups.first.title);
    await tester.tap(find.text(groups.first.entries.first.title).last);
    await tester.pumpAndSettle();
    expect(picked?.url, groups.first.entries.first.url);
  });

  testWidgets('切換學年期下拉會以對應 PostBack 目標送出', (tester) async {
    if (!_hasCrawl) return markTestSkipped('沒有爬取資料');
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final api = _RecordingApi(_read('analysis/crawl/pages/B0105S.html'));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [moduleApiProvider.overrideWithValue(api)],
        child: MaterialApp(
          theme: buildLightTheme(),
          home: const PortalModulePage(title: '缺曠', url: 'x'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    final options = api.page!.controls.first.options;
    final other = options.firstWhere(
      (o) => o.value != api.page!.controls.first.value,
    );
    await tester.tap(find.text(other.label).last);
    await tester.pumpAndSettle();
    expect(api.eventTargets, [r'B0105S$ddlSYSE']);
    expect(api.lastValues['B0105S:ddlSYSE'], other.value);
  });
}

class _RecordingApi implements ModuleApi {
  _RecordingApi(this.html);

  final String html;
  ModulePage? page;
  final List<String?> eventTargets = [];
  Map<String, String> lastValues = {};

  @override
  Future<ModulePage> load(String url) async =>
      page = parseModulePage(html, url);

  @override
  Future<ModulePage> submit({
    required ModulePage page,
    required Map<String, String> values,
    ModuleAction? action,
    String? eventTarget,
    String? eventArgument,
  }) async {
    eventTargets.add(eventTarget);
    lastValues = values;
    return page;
  }
}
