import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/data/datasources/nptu_activity_api.dart';

class _HtmlAdapter implements HttpClientAdapter {
  _HtmlAdapter(this.html);

  final String html;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    html,
    200,
    headers: {
      Headers.contentTypeHeader: ['text/html; charset=utf-8'],
    },
  );

  @override
  void close({bool force = false}) {}
}

const _html = '''
<table id="GridView1">
  <tr>
    <th>活動名稱</th><th>報名對象</th><th>主辦單位</th><th>錄(備)取人數</th>
    <th>活動起迄日期</th><th>報名起迄日期</th><th>報名</th>
  </tr>
  <tr>
    <td>
      <a href="" onclick="window.open('AEE0010_1.aspx?AsSN=20261202112428','winNews');return(false);">
        <span>115年度行政人員年終座談會</span>
      </a>
    </td>
    <td>全校行政人員</td>
    <td>人事室</td>
    <td>錄取： 85 / 200 人 備取： 0 / 0 人</td>
    <td>開始：2026/12/09 09:00:00 (三) 結束：2026/12/09 12:00:00 (三)</td>
    <td>報名開始日期：2026/12/02 14:00:00 (三) 報名結束日期：2026/12/08 16:00:08 (二)</td>
    <td><a href="AEE0010.aspx?ASSN=20261202112428">我要報名</a></td>
  </tr>
  <tr>
    <td>
      <a href="" onclick="window.open('AEE0010_1.aspx?AsSN=20261027100213','winNews');return(false);">
        <span>勞動權益宣導</span>
      </a>
    </td>
    <td>全校同學</td>
    <td>職涯輔導組</td>
    <td>錄取： / 60 人 備取： / 10 人</td>
    <td>開始：2026/12/07 15:40:00 (一) 結束：2026/12/07 17:10:00 (一)</td>
    <td>報名開始日期：2026/10/27 10:00:00 (二) 報名結束日期：2026/12/01 17:00:01 (二)</td>
    <td>已截止</td>
  </tr>
</table>
''';

void main() {
  test('解析活動名稱、日期、名額與報名狀態', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'))
      ..httpClientAdapter = _HtmlAdapter(_html);

    final items = await NptuActivityApi(dio: dio).fetch();

    expect(items, hasLength(2));
    final open = items.first;
    expect(open.title, '115年度行政人員年終座談會');
    expect(open.target, '全校行政人員');
    expect(open.organizer, '人事室');
    expect(open.admitted, 85);
    expect(open.capacity, 200);
    expect(open.waiting, 0);
    expect(open.waitingCapacity, 0);
    expect(open.admittedLabel, '錄取 85 / 200 人');
    expect(open.waitingLabel, '備取 0 / 0 人');
    expect(open.shortDate, '12/09');
    expect(open.year, '2026');
    expect(open.registrationDeadline, '12/08');
    expect(open.activityRange, contains('2026/12/09 09:00:00 (三)'));
    expect(open.activityRange, contains('2026/12/09 12:00:00 (三)'));
    expect(open.registrationRange, contains('2026/12/08 16:00:08 (二)'));
    expect(open.status, '報名中');
    expect(open.canRegister, isTrue);
    expect(open.detailUrl, contains('AsSN=20261202112428'));
    expect(open.signupUrl, contains('ASSN=20261202112428'));

    final closed = items.last;
    expect(closed.title, '勞動權益宣導');
    expect(closed.admitted, isNull);
    expect(closed.capacity, 60);
    expect(closed.waiting, isNull);
    expect(closed.waitingCapacity, 10);
    expect(closed.admittedLabel, '錄取 0 / 60 人');
    expect(closed.waitingLabel, '備取 0 / 10 人');
    expect(closed.status, '已截止');
    expect(closed.canRegister, isFalse);
    expect(closed.signupUrl, isEmpty);
  });
}
