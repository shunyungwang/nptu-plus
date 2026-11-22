// 以實際爬取的 101 個模組頁驗證通用解析器。需先執行 analysis/crawl_portal.py。
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/data/datasources/webforms_module_api.dart';

void main() {
  final dir = Directory('analysis/crawl/pages');
  test('every crawled module parses into native widgets', () {
    if (!dir.existsSync()) {
      markTestSkipped('analysis/crawl/pages 不存在');
      return;
    }
    final lines = <String>[];
    var empty = 0;
    for (final file
        in dir.listSync().whereType<File>().toList()
          ..sort((a, b) => a.path.compareTo(b.path))) {
      final html = utf8.decode(file.readAsBytesSync(), allowMalformed: true);
      final page = parseModulePage(html, file.path);
      final id = file.uri.pathSegments.last.replaceAll('.html', '');
      final rows = page.tables.fold<int>(0, (n, t) => n + t.rows.length);
      final rowActs = page.tables.fold<int>(
        0,
        (n, t) => n + t.rowActions.fold<int>(0, (m, a) => m + a.length),
      );
      final blank =
          page.controls.isEmpty &&
          page.actions.isEmpty &&
          page.tables.isEmpty &&
          page.fallbackMarkdown.isEmpty;
      if (blank) empty++;
      lines.add(
        '$id controls=${page.controls.length} actions=${page.actions.length} '
        'tables=${page.tables.length} rows=$rows rowActs=$rowActs '
        'fallback=${page.fallbackMarkdown.length} notice=${page.notice.length}'
        '${blank ? " BLANK" : ""}',
      );
    }
    File('analysis/crawl/dart_audit.txt').writeAsStringSync(lines.join('\n'));
    expect(empty, 0);
  });

  test('semester dropdown on real pages triggers its postback', () {
    final file = File('analysis/crawl/pages/A0809Q.html');
    if (!file.existsSync()) {
      markTestSkipped('analysis/crawl/pages 不存在');
      return;
    }
    final page = parseModulePage(file.readAsStringSync(), 'A0809QPage.aspx');
    final select = page.controls.firstWhere((c) => c.isSelect);
    expect(select.postbackTarget, 'A0809Q\$ddlSYSE');
  });

  test('closed-period message and report buttons are surfaced', () {
    final closed = File('analysis/crawl/pages/A0511S.html');
    final report = File('analysis/crawl/pages/A0551R.html');
    if (!closed.existsSync() || !report.existsSync()) {
      markTestSkipped('analysis/crawl/pages 不存在');
      return;
    }
    expect(
      parseModulePage(closed.readAsStringSync(), 'x').fallbackMarkdown,
      contains('非選課期間'),
    );
    final actions = parseModulePage(report.readAsStringSync(), 'x').actions;
    expect(actions.where((a) => a.isReport), isNotEmpty);
    expect(actions.any((a) => a.label == 'Back to menu'), isFalse);
  });

  test('dump control labels', () {
    final out = StringBuffer();
    for (final file in dir.listSync().whereType<File>()) {
      final page = parseModulePage(
        utf8.decode(file.readAsBytesSync(), allowMalformed: true),
        file.path,
      );
      final id = file.uri.pathSegments.last.replaceAll('.html', '');
      for (final c in page.controls) {
        out.writeln(
          '$id|${c.name}|${c.type}|${c.label}|${c.inGrid}|${c.value}',
        );
      }
      for (final a in page.actions) {
        out.writeln('$id|ACTION|${a.name}|${a.label}|${a.eventTarget}');
      }
    }
    File('analysis/crawl/labels.txt').writeAsStringSync(out.toString());
  });
}
