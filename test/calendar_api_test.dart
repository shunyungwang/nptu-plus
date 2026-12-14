import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/data/datasources/nptu_calendar_api.dart';

class _CalendarAdapter implements HttpClientAdapter {
  _CalendarAdapter(this.html, this.callbackBody);

  final String html;
  final String callbackBody;
  String? lastPostData;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.method == 'POST') lastPostData = options.data as String?;
    return ResponseBody.fromString(
      options.method == 'POST' ? callbackBody : html,
      200,
      headers: {
        Headers.contentTypeHeader: ['text/html; charset=utf-8'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const _html = '''
<div class="module-ptlist">
  <div id="pageptlist">
    <div class="d-item d-title">
      <div class="mbox">
        <div class="d-txt">
          <div class="mtitle">
            <i class="mdate before">2026-03-23 </i>
            <a href="https://cud.nptu.edu.tw/p/405-1065-193507,c4687.php?Lang=zh-tw">
              【行事曆】國立屏東大學115學年度行事曆
            </a>
          </div>
        </div>
      </div>
    </div>
    <div class="d-item d-title">
      <div class="mbox">
        <div class="d-txt">
          <div class="mtitle">
            <i class="mdate before">2025-03-27 </i>
            <a href="/p/405-1065-181202,c4687.php?Lang=zh-tw">
              【行事曆】國立屏東大學114學年度行事曆
            </a>
          </div>
        </div>
      </div>
    </div>
  </div>
</div>
<div class="module-um">
  <iframe src="https://script.google.com/macros/s/example/exec"></iframe>
</div>
''';

final _eventsJson = jsonEncode([
  {
    'allDay': true,
    'original': '期末考試(正常上課)(課務組)',
    'firstDay': '2026-12-14',
    'lastDay': '2026-12-18',
    'start': '2026-12-13T16:00:00.000Z',
    'description': '<p>請攜帶學生證。</p>',
    'end': '2026-12-18T16:00:00.000Z',
    'title': '期末考試(正常上課)(課務組)',
    'fallback': false,
    'originalDescription': '',
  },
]);

final _callbackBody =
    ")]}'\n\n[[\"op.exec\",[0,${jsonEncode(_eventsJson)}]],[\"di\",1]]";

void main() {
  test('解析學年公告、互動介面與每月活動', () async {
    final adapter = _CalendarAdapter(_html, _callbackBody);
    final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'))
      ..httpClientAdapter = adapter;
    final api = NptuCalendarApi(dio: dio);

    final data = await api.fetch();

    expect(data.entries, hasLength(2));
    expect(data.entries.first.title, '【行事曆】國立屏東大學115學年度行事曆');
    expect(data.entries.first.displayTitle, '國立屏東大學115學年度行事曆');
    expect(data.entries.first.yearLabel, '115 學年度');
    expect(data.entries.first.date, '2026-03-23');
    expect(
      data.entries.first.url,
      'https://cud.nptu.edu.tw/p/405-1065-193507,c4687.php?Lang=zh-tw',
    );
    expect(
      data.entries.last.url,
      'https://cud.nptu.edu.tw/p/405-1065-181202,c4687.php?Lang=zh-tw',
    );
    expect(
      data.interactiveUrl,
      'https://script.google.com/macros/s/example/exec',
    );
    expect(
      data.callbackUrl,
      'https://script.google.com/macros/s/example/callback?nocache_id=1',
    );

    final events = await api.fetchMonth(
      callbackUrl: data.callbackUrl,
      referer: data.interactiveUrl,
      month: DateTime(2026, 12),
    );

    expect(events, hasLength(1));
    expect(events.first.title, '期末考試(正常上課)(課務組)');
    expect(events.first.description, '請攜帶學生證。');
    expect(events.first.firstDay, '2026-12-14');
    expect(events.first.lastDay, '2026-12-18');
    expect(events.first.dateLabel, '12/14 – 12/18');
    expect(events.first.occursOn(DateTime(2026, 12, 14)), isTrue);
    expect(events.first.occursOn(DateTime(2026, 12, 18)), isTrue);
    expect(events.first.occursOn(DateTime(2026, 12, 19)), isFalse);

    final encoded = adapter.lastPostData!;
    final request = Uri.decodeQueryComponent(
      encoded.substring('request='.length),
    );
    final fields = jsonDecode(request) as List;
    expect(fields[0], 'loadMonth');
    final monthArgs = jsonDecode(fields[1] as String) as List;
    expect(monthArgs, ['2026-12', 'zh-TW']);
  });
}
