// 以實際爬取的 101 個校務模組頁做離線實測（不連線、不送出任何資料）。
//
// 1. 送出內容：App 組出的 POST 表單，必須和瀏覽器對同一頁會送出的欄位一致。
// 2. 畫面：每一頁都能轉成原生欄位／按鈕／卡片，沒有溢位、沒有程式變數名。
// 3. 互動：按下每個動作按鈕、切換下拉選單，都會用正確的 PostBack 目標送出。
//
// 需要先執行 analysis/crawl_portal.py 產生 analysis/crawl/pages。
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:nptu_campus/app/providers.dart';
import 'package:nptu_campus/core/theme/app_theme.dart';
import 'package:nptu_campus/data/contracts/module_api.dart';
import 'package:nptu_campus/data/datasources/webforms_module_api.dart';
import 'package:nptu_campus/domain/entities/module.dart';
import 'package:nptu_campus/features/portal/portal_module_page.dart';

final Directory _dir = Directory('analysis/crawl/pages');

List<File> _pages() => _dir.existsSync()
    ? (_dir.listSync().whereType<File>().toList()
        ..sort((a, b) => a.path.compareTo(b.path)))
    : <File>[];

String _read(File file) =>
    utf8.decode(file.readAsBytesSync(), allowMalformed: true);

String _id(File file) => file.uri.pathSegments.last.replaceAll('.html', '');

/// 程式變數名的樣子：`ddlSYSE`、`txtBEGIN_DT`、`ibtQuery`、`A0809Q:ddl…`。
final RegExp _variableName = RegExp(
  r'\b(?:ddl|txt|chk|ibt|btn|cmd|rbl|rdo|lbl)[A-Z][A-Za-z0-9_]*|\b[A-Z]{2,}_[A-Z]{1,}\b|\b[A-Z]\d{4}[A-Z]\d?:',
);

class _Recorder implements HttpClientAdapter {
  _Recorder(this.html);

  final String html;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      html,
      200,
      headers: {
        Headers.contentTypeHeader: ['text/html; charset=utf-8'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// 瀏覽器按下 [clickName] 按鈕時，會對這一頁送出哪些欄位（獨立於 App 的解析器）。
Map<String, String> _browserFields(
  String html, {
  String? clickName,
  bool clickIsImage = false,
}) {
  final document = html_parser.parse(html);
  final fields = <String, String>{};
  for (final element in document.querySelectorAll(
    'input[name],select[name],textarea[name]',
  )) {
    final name = element.attributes['name']!;
    if (element.attributes.containsKey('disabled')) continue;
    final tag = element.localName;
    final type = (element.attributes['type'] ?? 'text').toLowerCase();
    if (tag == 'input') {
      if (const {'submit', 'image', 'button', 'reset', 'file'}.contains(type)) {
        continue;
      }
      if ((type == 'checkbox' || type == 'radio') &&
          !element.attributes.containsKey('checked')) {
        continue;
      }
      fields[name] =
          element.attributes['value'] ?? (type == 'checkbox' ? 'on' : '');
    } else if (tag == 'select') {
      final options = element.querySelectorAll('option');
      final selected = options.where(
        (option) => option.attributes.containsKey('selected'),
      );
      final chosen = selected.isNotEmpty
          ? selected.first
          : (options.isNotEmpty ? options.first : null);
      if (chosen != null) {
        fields[name] = chosen.attributes['value'] ?? chosen.text.trim();
      }
    } else if (tag == 'textarea') {
      // HTML 規格：textarea 開頭的第一個換行不屬於內容。
      fields[name] = element.text.replaceFirst(RegExp(r'^\r?\n'), '');
    }
  }
  if (clickName != null && clickName.isNotEmpty) {
    if (clickIsImage) {
      fields['$clickName.x'] = '0';
      fields['$clickName.y'] = '0';
    }
  }
  return fields;
}

/// UI 在使用者沒動任何欄位時會送出的值（對應 PortalModulePage._values）。
Map<String, String> _defaultValues(ModulePage page) {
  final values = <String, String>{};
  final radios = <String, String>{};
  for (final control in page.controls) {
    if (control.disabled) continue;
    if (control.isRadio) {
      if (control.checked) radios[control.name] = control.value;
    } else if (control.isCheckbox) {
      if (control.checked) {
        values[control.name] = control.value.isEmpty ? 'on' : control.value;
      }
    } else if (control.isSelect) {
      values[control.name] = control.value;
    } else {
      values[control.name] = control.value;
    }
  }
  return {...values, ...radios};
}

void main() {
  final pages = _pages();

  test('已爬取 101 個模組頁', () {
    if (pages.isEmpty) {
      markTestSkipped('analysis/crawl/pages 不存在');
      return;
    }
    expect(pages.length, 101);
  });

  group('送出內容與瀏覽器一致（不實際送出）', () {
    for (final file in pages) {
      final id = _id(file);
      test(id, () async {
        final html = _read(file);
        final recorder = _Recorder(html);
        final api = WebFormsModuleApi(
          Dio(BaseOptions(baseUrl: 'https://webap.nptu.edu.tw'))
            ..httpClientAdapter = recorder,
        );
        final page = await api.load('/Web/Test/${id}Page.aspx');
        final values = _defaultValues(page);
        final problems = <String>[];

        Future<void> check(
          String what, {
          ModuleAction? action,
          String? eventTarget,
          String? eventArgument,
        }) async {
          recorder.requests.clear();
          await api.submit(
            page: page,
            values: values,
            action: action,
            eventTarget: eventTarget,
            eventArgument: eventArgument,
          );
          final posted = Map<String, String>.from(
            recorder.requests.single.data as Map,
          );
          final expected = _browserFields(
            html,
            clickName: action?.name,
            clickIsImage:
                (action?.imageButton ?? false) &&
                (action?.eventTarget ?? '').isEmpty,
          );
          // 校方頁首的共用欄位（登出、訊息框）App 刻意不送。
          expected.removeWhere((name, _) => name.startsWith('CommonHeader'));
          for (final entry in expected.entries) {
            if (!posted.containsKey(entry.key)) {
              problems.add('$what 缺少欄位 ${entry.key}');
            } else if (posted[entry.key]!.trim() != entry.value.trim() &&
                !entry.key.startsWith('__EVENT')) {
              problems.add(
                '$what 欄位 ${entry.key} 值不同：App「${posted[entry.key]}」瀏覽器「${entry.value}」',
              );
            }
          }
          if (action != null) {
            final target = action.eventTarget ?? '';
            if (target.isNotEmpty) {
              if (posted['__EVENTTARGET'] != target) {
                problems.add('$what 事件目標錯誤');
              }
            } else if (action.imageButton) {
              if (posted['${action.name}.x'] == null) {
                problems.add('$what 缺少圖片按鈕座標');
              }
            } else if (action.name.isNotEmpty &&
                !posted.containsKey(action.name)) {
              problems.add('$what 缺少按鈕欄位 ${action.name}');
            }
          }
          if (eventTarget != null && posted['__EVENTTARGET'] != eventTarget) {
            problems.add('$what 事件目標錯誤');
          }
          if (!posted.containsKey('__VIEWSTATE') &&
              page.hiddenFields.containsKey('__VIEWSTATE')) {
            problems.add('$what 缺少 __VIEWSTATE');
          }
        }

        for (final action in page.actions) {
          await check('按鈕「${action.label}」', action: action);
        }
        for (final control in page.controls.where(
          (control) => control.postbackTarget != null,
        )) {
          await check(
            '下拉「${control.label}」',
            eventTarget: control.postbackTarget,
            eventArgument: control.eventArgument,
          );
        }
        for (final table in page.tables) {
          for (var i = 0; i < table.rows.length; i++) {
            for (final action in table.actionsAt(i)) {
              await check('列按鈕「${action.label}」', action: action);
            }
          }
        }
        expect(problems, isEmpty, reason: problems.join('\n'));
      });
    }
  });

  group('畫面轉成原生元件', () {
    for (final file in pages) {
      final id = _id(file);
      testWidgets(id, (tester) async {
        tester.view.physicalSize = const Size(1080, 12000);
        tester.view.devicePixelRatio = 2.625;
        addTearDown(tester.view.reset);

        final html = _read(file);
        final api = _FakeApi(html, '/Web/Test/${id}Page.aspx');
        await tester.pumpWidget(
          ProviderScope(
            overrides: [moduleApiProvider.overrideWithValue(api)],
            child: MaterialApp(
              theme: buildLightTheme(),
              home: PortalModulePage(
                title: id,
                url: '/Web/Test/${id}Page.aspx',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$id 畫面例外或溢位');

        final texts = tester
            .widgetList<Text>(find.byType(Text))
            .map((text) => text.data ?? text.textSpan?.toPlainText() ?? '')
            .toList();
        expect(texts.where((t) => t.trim().isNotEmpty), isNotEmpty);
        final leaked = [
          for (final text in texts)
            if (_variableName.hasMatch(text)) text,
        ];
        expect(leaked, isEmpty, reason: '$id 出現程式變數名：$leaked');
        final inputs = tester.widgetList<InputDecorator>(
          find.byType(InputDecorator),
        );
        for (final input in inputs) {
          final label = input.decoration.labelText ?? '';
          expect(
            _variableName.hasMatch(label),
            isFalse,
            reason: '$id 欄位名稱是變數名：$label',
          );
        }
      });
    }
  });

  group('按鈕與下拉互動', () {
    for (final file in pages) {
      final id = _id(file);
      testWidgets(id, (tester) async {
        tester.view.physicalSize = const Size(1080, 12000);
        tester.view.devicePixelRatio = 2.625;
        addTearDown(tester.view.reset);
        final html = _read(file);
        final api = _FakeApi(html, '/Web/Test/${id}Page.aspx');
        await tester.pumpWidget(
          ProviderScope(
            overrides: [moduleApiProvider.overrideWithValue(api)],
            child: MaterialApp(
              theme: buildLightTheme(),
              home: PortalModulePage(
                title: id,
                url: '/Web/Test/${id}Page.aspx',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final page = api.page!;
        for (final action in page.actions.where((a) => !a.isReport)) {
          api.submitted.clear();
          final button = find.ancestor(
            of: find.text(action.label),
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
          );
          expect(button, findsWidgets, reason: '$id 找不到按鈕「${action.label}」');
          await tester.tap(button.first);
          await tester.pumpAndSettle();
          // 頁面通知會用 SnackBar 浮在動作列上，等它收起來再按下一顆。
          await tester.pump(const Duration(seconds: 6));
          await tester.pumpAndSettle();
          expect(
            api.submitted.map((s) => s.action?.label),
            contains(action.label),
            reason: '$id 按鈕「${action.label}」沒有送出',
          );
        }
        expect(tester.takeException(), isNull);
      });
    }
  });
}

class _Submit {
  _Submit(this.action, this.eventTarget, this.values);

  final ModuleAction? action;
  final String? eventTarget;
  final Map<String, String> values;
}

/// 不連線的模組 API：load 回傳解析後的頁面，submit 只記錄、不送出。
class _FakeApi implements ModuleApi {
  _FakeApi(this.html, this.url);

  final String html;
  final String url;
  ModulePage? page;
  final List<_Submit> submitted = [];

  @override
  Future<ModulePage> load(String url) async =>
      page = parseModulePage(html, this.url);

  @override
  Future<ModulePage> submit({
    required ModulePage page,
    required Map<String, String> values,
    ModuleAction? action,
    String? eventTarget,
    String? eventArgument,
  }) async {
    submitted.add(_Submit(action, eventTarget, values));
    return page;
  }
}
