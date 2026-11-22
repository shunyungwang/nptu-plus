import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/data/datasources/webforms_module_api.dart';

const _moduleHtml = '''
<html><head><title>測試 [A0809Q]</title></head><body>
<form id="_default" method="post" action="./A0809QPage.aspx">
<input type="hidden" name="__VIEWSTATE" value="vs" />
<input type="hidden" name="__EVENTVALIDATION" value="ev" />
<table>
<tr><td>學年期</td><td>
  <select name="A0809Q:ddlSYSE" onchange="javascript:setTimeout('__doPostBack(&#39;A0809Q\$ddlSYSE&#39;,&#39;&#39;)', 0)">
    <option value="1151" selected>115學年第1學期</option>
    <option value="1142">114學年第2學期</option>
  </select>
</td></tr>
<tr><td>備註</td><td><input type="text" name="A0809Q:txtMEMO" value="abc" /></td></tr>
</table>
<input type="submit" name="A0809Q:ibtQuery" value="查詢" />
<input type="image" name="CommonHeader:ibtLogOut" alt="登出" />
<table class="DgTable" id="A0809Q_dgData">
<tr><th>科目</th><th>成績</th></tr>
<tr><td>微積分</td><td>90</td></tr>
</table>
</form></body></html>
''';

const _afterSubmitHtml = '''
<html><head><title>測試 [A0809Q]</title></head><body>
<form id="_default"><input type="hidden" name="__VIEWSTATE" value="vs2" />
<table><tr><td>學年期</td><td>
  <select name="A0809Q:ddlSYSE"><option value="1142" selected>114學年第2學期</option></select>
</td></tr></table>
<script>alert("查詢完成");</script>
<table class="DgTable" id="A0809Q_dgData">
<tr><th>科目</th><th>成績</th></tr>
<tr><td>物理學</td><td>85</td></tr>
</table>
</form></body></html>
''';

class _RecordingAdapter implements HttpClientAdapter {
  RequestOptions? last;
  Object? lastData;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    last = options;
    lastData = options.data;
    return ResponseBody.fromString(
      options.method == 'POST' ? _afterSubmitHtml : _moduleHtml,
      200,
      headers: {
        Headers.contentTypeHeader: ['text/html; charset=utf-8'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('解析模組頁的欄位、動作與表格', () {
    final page = parseModulePage(
      _moduleHtml,
      'https://webap.nptu.edu.tw/Web/A08/A0809QPage.aspx',
    );

    expect(page.hiddenFields['__VIEWSTATE'], 'vs');
    expect(page.controls, hasLength(2));

    final select = page.controls.first;
    expect(select.label, '學年期');
    expect(select.isSelect, isTrue);
    expect(select.value, '1151');
    expect(select.postbackTarget, r'A0809Q$ddlSYSE');
    expect(select.options.map((option) => option.label), [
      '115學年第1學期',
      '114學年第2學期',
    ]);

    expect(page.controls.last.label, '備註');
    expect(page.controls.last.value, 'abc');

    // 校方頁首的「登出」不應該被當成模組動作。
    expect(page.actions.map((action) => action.label), ['查詢']);
    expect(page.tables.single.headers, ['科目', '成績']);
    expect(page.tables.single.rows, [
      ['微積分', '90'],
    ]);
  });

  test('送出時帶回隱藏欄位、欄位值與事件目標', () async {
    final adapter = _RecordingAdapter();
    final api = WebFormsModuleApi(
      Dio(BaseOptions(baseUrl: 'https://webap.nptu.edu.tw'))
        ..httpClientAdapter = adapter,
    );
    final page = await api.load('/Web/A08/A0809QPage.aspx');

    final next = await api.submit(
      page: page,
      values: {'A0809Q:ddlSYSE': '1142', 'A0809Q:txtMEMO': '備註內容'},
      eventTarget: r'A0809Q$ddlSYSE',
    );

    final body = adapter.lastData! as Map;
    expect(body['__VIEWSTATE'], 'vs');
    expect(body['A0809Q:ddlSYSE'], '1142');
    expect(body['A0809Q:txtMEMO'], '備註內容');
    expect(body['__EVENTTARGET'], r'A0809Q$ddlSYSE');

    expect(next.notice, '查詢完成');
    expect(next.hiddenFields['__VIEWSTATE'], 'vs2');
    expect(next.tables.single.rows.single.first, '物理學');
  });

  test('href 裡的 PostBack（頁籤、清單切換）也會轉成動作', () {
    const html = '''
<html><body><form>
<a href="javascript:__doPostBack('A05Menu\$lbt1','')">已選課程清單</a>
<a href="javascript:WebForm_DoPostBackWithOptions(new WebForm_PostBackOptions(&quot;A02Menu:lbt7&quot;, &quot;&quot;, true, &quot;&quot;, &quot;&quot;, false, true))">註冊紀錄</a>
</form></body></html>
''';
    final page = parseModulePage(html, 'https://example/page.aspx');

    expect(page.actions.map((action) => action.label), ['已選課程清單', '註冊紀錄']);
    expect(page.actions.first.eventTarget, r'A05Menu$lbt1');
    expect(page.actions.last.eventTarget, 'A02Menu:lbt7');
  });

  test('表格列的按鈕、表格內勾選框與課表格都被辨識', () {
    const html = '''
<html><body><form>
<table class="DgTable" id="B0155A_dgDataSession">
<tr><th>節次</th><th>時間</th><th>一</th><th>二</th></tr>
<tr><td>1</td><td>08:10</td><td></td><td>微積分</td></tr>
</table>
<table class="DgTable" id="B3662S2_dgData">
<tr><th>選取</th><th>證照名稱</th><th>操作</th></tr>
<tr>
<td><input type="checkbox" name="B3662S2\$dgData\$chk\$0" /></td>
<td>多益 800</td>
<td><a href="javascript:__doPostBack('B3662S2\$dgData\$_ctl0\$_ctl2','')">修改</a></td>
</tr>
</table>
</form></body></html>
''';
    final page = parseModulePage(html, 'https://example/page.aspx');

    final schedule = page.tables.first;
    expect(schedule.isSchedule, isTrue);
    expect(schedule.rows.single.first, '1');

    final grid = page.tables.last;
    expect(grid.isSchedule, isFalse);
    expect(grid.actionsAt(0).map((action) => action.label), ['修改']);
    expect(grid.actionsAt(0).single.eventTarget, r'B3662S2$dgData$_ctl0$_ctl2');
    // 表格內的列動作不應該重複出現在頁面動作列。
    expect(page.actions, isEmpty);

    final checkbox = page.controls.single;
    expect(checkbox.inGrid, isTrue);
    expect(checkbox.label, '選取 多益 800');
    expect(checkbox.checked, isFalse);
  });
}
