// 快速存取存的是加入當下的網址；校務系統換站台（webap ↔ webap2、/Web ↔ /web1）後，
// 開啟前要換成目前站台，否則學校系統會回「未檢測到您的登入資訊」。
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/core/network/webforms_client.dart';
import 'package:nptu_campus/data/datasources/webforms_portal_api.dart';

class _RedirectAdapter implements HttpClientAdapter {
  final List<Uri> requested = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final uri = options.uri;
    requested.add(uri);
    if (uri.host == 'webap.nptu.edu.tw') {
      return ResponseBody.fromString(
        '',
        302,
        headers: {
          'location': [
            'https://webap2.nptu.edu.tw/web1/Message/Main.aspx',
          ],
        },
      );
    }
    return ResponseBody.fromString(
      '<html><body>模組頁</body></html>',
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
  test('快速存取舊網址會換成目前站台的主機與前綴', () async {
    final adapter = _RedirectAdapter();
    final dio = buildWebFormsDio(cookieJar: CookieJar())
      ..httpClientAdapter = adapter;
    final api = WebFormsPortalApi(dio);

    // 先送出一次請求，讓系統學會現在是 webap2 / web1。
    final response = await webFormsSend<String>(
      dio,
      'https://webap.nptu.edu.tw/Web/Message/Main.aspx',
    );
    expect(response.statusCode, 200);
    expect(adapter.requested.last.toString(),
        'https://webap2.nptu.edu.tw/web1/Message/Main.aspx');

    // 之前存下的快速存取網址（webap / Web）。
    final old =
        'https://webap.nptu.edu.tw/Web/Message/Main.aspx?MODU_ID=A0207S&URL=../A02/A0207SPage.aspx';
    expect(
      api.resolveModuleUrl(old),
      'https://webap2.nptu.edu.tw/web1/Message/Main.aspx?MODU_ID=A0207S&URL=../A02/A0207SPage.aspx',
    );
    // 其他站台（例如外部連結）不變。
    expect(
      api.resolveModuleUrl('https://www.nptu.edu.tw/'),
      'https://www.nptu.edu.tw/',
    );
  });
}
