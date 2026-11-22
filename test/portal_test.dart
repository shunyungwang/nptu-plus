import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/core/errors/failures.dart';
import 'package:nptu_campus/data/datasources/webforms_portal_api.dart';
import 'package:nptu_campus/data/parsers/html_to_markdown.dart';

const _loginPage = '''
<html><body><form method="post" action="./default.aspx?sIndex=2">
<input type="hidden" name="__VIEWSTATE" id="__VIEWSTATE" value="abc" />
<input type="hidden" name="__EVENTVALIDATION" value="def" />
<input type="text" name="LoginStd:txtAccount" />
<input type="password" name="LoginStd:txtPassWord" />
<input type="text" name="LoginStd:txtCheckCode" maxlength="4" />
</form></body></html>
''';

const _mainPage = '''
<html><head><title>國立屏東大學 主選單</title></head><body>
<table class="DgTable" id="HOTNEWS_dgData">
<tr><td>日期</td><td>公布主題</td><td>類別</td><td>單位</td></tr>
<tr><td>2026/10/30</td><td>高教深耕計畫徵件</td><td>一般公告</td><td>教務處</td></tr>
</table>
</body></html>
''';

const _menuPage = '''
<html><body><div id="MenuTree1_MenuRoot">
<div class="univ-menu-group" data-menu-key="A021">
  <div class="univ-menu-header">
    <span class="univ-menu-parent-code">A021</span>
    <span class="univ-menu-parent-name">個人資料</span>
  </div>
  <div class="univ-menu-children">
    <a class="univ-menu-item" href="../Message/Main.aspx?MENU_ID=A021&amp;MODU_ID=A0207S&amp;URL=../A02/A0207SPage.aspx">
      <span class="univ-menu-item-code">A0207S</span>
      <span class="univ-menu-item-name">個人資料查詢</span>
    </a>
  </div>
</div>
</div></body></html>
''';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter({this.loginResponse = ''});
  final String loginResponse;
  int logoutPosts = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    if (path.contains('CaptchaCreator')) {
      return ResponseBody.fromBytes(
        const [0xFF, 0xD8, 0xFF, 0xE0],
        200,
        headers: {
          Headers.contentTypeHeader: ['image/jpeg'],
        },
      );
    }
    if (options.method == 'POST') {
      if (path.contains('Main.aspx')) {
        logoutPosts++;
        return _html(
          "<script>top.location.href='https://webap.nptu.edu.tw/Web/default.htm';</script>",
        );
      }
      return _html(loginResponse);
    }
    if (path.contains('MenuTree')) return _html(_menuPage);
    if (path.contains('Main.aspx')) return _html(_mainPage);
    return _html(_loginPage);
  }

  ResponseBody _html(String body) => ResponseBody.fromString(
    body,
    200,
    headers: {
      Headers.contentTypeHeader: ['text/html; charset=utf-8'],
    },
  );

  @override
  void close({bool force = false}) {}
}

Dio _dio(_FakeAdapter adapter) =>
    Dio(BaseOptions(baseUrl: 'https://webap.nptu.edu.tw'))
      ..httpClientAdapter = adapter;

void main() {
  test('HTML 轉 Markdown 保留標題、清單與表格列，丟掉腳本與表單', () {
    final markdown = htmlToMarkdown(
      '<html><body><h2>系統公告</h2><ul><li>第一項</li></ul>$_mainPage</body></html>',
    );

    expect(markdown, contains('## 系統公告'));
    expect(markdown, contains('- 第一項'));
    expect(markdown, contains('| 日期 | 公布主題 | 類別 | 單位 |'));
    expect(markdown, contains('| 2026/10/30 | 高教深耕計畫徵件 | 一般公告 | 教務處 |'));
    expect(htmlToMarkdown(_loginPage), isNot(contains('__VIEWSTATE')));
  });

  test('功能選單解析出分類與模組絕對網址', () {
    final groups = parsePortalMenu(_menuPage);

    expect(groups, hasLength(1));
    expect(groups.first.title, '個人資料');
    expect(groups.first.entries.single.title, '個人資料查詢');
    expect(
      groups.first.entries.single.url,
      'https://webap.nptu.edu.tw/Web/Message/Main.aspx?MENU_ID=A021&MODU_ID=A0207S&URL=../A02/A0207SPage.aspx',
    );
  });

  test('登入成功（學校回轉址 script）不拋錯', () async {
    final api = WebFormsPortalApi(
      _dio(
        _FakeAdapter(
          loginResponse:
              "<script>top.location.href='../Message/default.aspx';</script>",
        ),
      ),
    );
    final form = await api.prepareLogin();

    expect(form.hiddenFields['__VIEWSTATE'], 'abc');
    expect(form.captchaBytes, isNotEmpty);
    await expectLater(
      api.signIn(
        form: form,
        account: 'A12345678',
        password: 'secret',
        captcha: '1234',
      ),
      completes,
    );
  });

  test('驗證碼不符會回 CaptchaFailure', () async {
    final api = WebFormsPortalApi(
      _dio(
        _FakeAdapter(
          loginResponse: '<html><script>alert("驗證碼不符!!");</script>$_loginPage',
        ),
      ),
    );
    final form = await api.prepareLogin();

    await expectLater(
      api.signIn(
        form: form,
        account: 'A12345678',
        password: 'secret',
        captcha: '0000',
      ),
      throwsA(isA<CaptchaFailure>()),
    );
  });

  test('登出會送出 ibtLogOut 並清掉 webap cookie', () async {
    final jar = CookieJar();
    final uri = Uri.parse('https://webap.nptu.edu.tw');
    await jar.saveFromResponse(uri, [
      Cookie('PaAuth', 'abc')
        ..path = '/'
        ..domain = 'webap.nptu.edu.tw',
    ]);
    final adapter = _FakeAdapter();
    final api = WebFormsPortalApi(_dio(adapter), cookieJar: jar);

    expect(await api.signOut(), isTrue);
    expect(adapter.logoutPosts, 1);
    expect(await jar.loadForRequest(uri), isEmpty);
  });

  test('sessionCookies 只帶出 webap 的登入 cookie', () async {
    final jar = CookieJar();
    final uri = Uri.parse('https://webap.nptu.edu.tw');
    await jar.saveFromResponse(uri, [
      Cookie('.PaAuth', 'abc')..path = '/',
      Cookie('unrelated', 'x')..path = '/',
    ]);
    final api = WebFormsPortalApi(_dio(_FakeAdapter()), cookieJar: jar);

    expect(await api.sessionCookies(), {'.PaAuth': 'abc'});
  });

  test('登入後入口頁取得公告內容與功能選單', () async {
    final api = WebFormsPortalApi(_dio(_FakeAdapter()));
    final overview = await api.loadOverview();

    expect(overview.markdown, contains('高教深耕計畫徵件'));
    expect(overview.menu.single.title, '個人資料');
  });
}
