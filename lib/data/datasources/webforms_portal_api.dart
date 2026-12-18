/// 校務資訊系統（webap.nptu.edu.tw）入口。
///
/// 這裡只做三件事：
/// 1. 取得登入頁的隱藏欄位與圖形驗證碼（登入頁綁定 `UNIVWeb_SessionId`）。
/// 2. 用 App 已保存的帳密 + 使用者輸入的驗證碼送出登入。
/// 3. 登入後抓 `Main.aspx`（主要內容）與 `MenuTree.aspx`（功能選單），轉成 Markdown。
///
/// 驗證碼由學校系統產生，App 只負責顯示與原樣送回，不做任何辨識。
library;

import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;

import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/network/api_error_mapper.dart';
import '../../core/network/webforms_client.dart';
import '../parsers/html_to_markdown.dart';
import '../parsers/webforms_parsers.dart';

/// 一次登入所需的資料：表單隱藏欄位 + 當下這張驗證碼。
class PortalLoginForm {
  const PortalLoginForm({
    required this.hiddenFields,
    required this.captchaBytes,
  });

  final Map<String, String> hiddenFields;
  final Uint8List captchaBytes;
}

/// 選單中的一個模組。
class PortalMenuEntry {
  const PortalMenuEntry({
    required this.code,
    required this.title,
    required this.url,
  });

  final String code;
  final String title;
  final String url;
}

/// 選單中的一個分類（例如「個人資料」）。
class PortalMenuGroup {
  const PortalMenuGroup({required this.title, required this.entries});

  final String title;
  final List<PortalMenuEntry> entries;
}

/// 入口頁頁首資訊：登入者名稱與目前線上人數。
class PortalHeaderInfo {
  const PortalHeaderInfo({this.userName = '', this.onlineCount});

  final String userName;
  final int? onlineCount;
}

/// 解析 Main.aspx 頁首：`CommonHeader_lblName`（例如「王舜永(正式伺服器)」）
/// 與「線上人數」圖示後面的「34人」。
PortalHeaderInfo parsePortalHeader(String html) {
  if (html.trim().isEmpty) return const PortalHeaderInfo();
  final document = html_parser.parse(html);
  final raw = document.querySelector('#CommonHeader_lblName')?.text ?? '';
  final name = raw.replaceAll(RegExp(r'\s*[(（][^)）]*[)）]\s*$'), '').trim();
  final online = RegExp(r'線上人數[\s\S]{0,300}?(\d+)\s*人')
      .firstMatch(html)
      ?.group(1);
  return PortalHeaderInfo(
    userName: name,
    onlineCount: online == null ? null : int.tryParse(online),
  );
}

/// 入口頁內容。
class PortalOverview {
  const PortalOverview({
    required this.title,
    required this.markdown,
    required this.menu,
    this.header = const PortalHeaderInfo(),
  });

  final PortalHeaderInfo header;

  final String title;
  final String markdown;
  final List<PortalMenuGroup> menu;
}

/// 單一模組頁內容。
class PortalMarkdownPage {
  const PortalMarkdownPage({required this.title, required this.markdown});

  final String title;
  final String markdown;
}

class WebFormsPortalApi {
  WebFormsPortalApi(this._dio, {CookieJar? cookieJar}) : _jar = cookieJar;

  final Dio _dio;
  final CookieJar? _jar;

  /// 目前是否已有可用的校務資訊系統 Session（`.PaAuth`）。
  Future<bool> isLoggedIn() async {
    try {
      final html = await _get(AppConstants.mainPagePath);
      return !_isLoggedOut(html);
    } on Failure {
      return false;
    }
  }

  /// 取得登入頁（確保 Session 存在）與驗證碼。
  Future<PortalLoginForm> prepareLogin() async {
    final html = await _get(AppConstants.loginPagePath);
    if (!html.contains('LoginStd:txtAccount')) {
      throw PageParseFailure(cause: '登入頁缺少帳號欄位，學校可能已改版');
    }
    return PortalLoginForm(
      hiddenFields: extractHiddenFields(html),
      captchaBytes: await refreshCaptcha(),
    );
  }

  /// 只換一張驗證碼（隱藏欄位在同一個 Session 內仍然有效）。
  Future<Uint8List> refreshCaptcha() async {
    try {
      final response = await webFormsSend<List<int>>(
        _dio,
        '${AppConstants.captchaImagePath}?ts=${DateTime.now().millisecondsSinceEpoch}',
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw PageParseFailure(cause: '驗證碼圖片是空的');
      }
      return Uint8List.fromList(bytes);
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  /// 送出登入。成功時不拋錯；失敗時丟出對應的 [Failure]。
  Future<void> signIn({
    required PortalLoginForm form,
    required String account,
    required String password,
    required String captcha,
  }) async {
    final fields = Map<String, String>.from(form.hiddenFields)
      ..['__EVENTTARGET'] = ''
      ..['__EVENTARGUMENT'] = ''
      ..['__VIEWSTATEENCRYPTED'] = ''
      ..['__SCROLLPOSITIONX'] = '0'
      ..['__SCROLLPOSITIONY'] = '0'
      ..['LoginStd:txtAccount'] = account
      ..['LoginStd:txtPassWord'] = password
      ..['LoginStd:txtCheckCode'] = captcha
      ..['LoginStd:ibtLogin.x'] = '0'
      ..['LoginStd:ibtLogin.y'] = '0';

    final html = await _post(AppConstants.loginPagePath, fields);
    if (isLoginSuccessRedirect(html)) return;
    if (isCaptchaError(html)) throw CaptchaFailure();

    final message = _loginMessage(html);
    if (message != null && RegExp(r'鎖|已登入|已簽入').hasMatch(message)) {
      throw AccountLockedFailure(cause: message);
    }
    if (message != null && RegExp(r'帳號|密碼|驗證|錯誤|不符').hasMatch(message)) {
      throw CredentialFailure(cause: message);
    }
    throw ServerFailure(detail: message ?? '登入校務資訊系統失敗，請稍後再試。');
  }

  /// 正常登出：學校只允許單一 Session，沒按登出就離開會鎖帳號數分鐘。
  ///
  /// 流程（實測）：GET `Main.aspx` 取隱藏欄位，再 POST 同一頁並帶
  /// `CommonHeader:ibtLogOut.x/y`。無論結果如何都會清掉本機 `.PaAuth`，
  /// 避免下次帶著已失效的 Session 進站。
  Future<bool> signOut() async {
    var confirmed = false;
    try {
      final html = await _get(AppConstants.mainPagePath);
      if (!_isLoggedOut(html)) {
        final fields = extractHiddenFields(html)
          ..['CommonHeader:ibtLogOut.x'] = '0'
          ..['CommonHeader:ibtLogOut.y'] = '0';
        final response = await _post(AppConstants.mainPagePath, fields);
        confirmed = RegExp(
          r'default\.htm',
          caseSensitive: false,
        ).hasMatch(response);
      }
    } on Failure {
      // Session 已經失效（或離線）時仍要清本機 cookie。
    } finally {
      final site = webFormsSite(_dio);
      await _jar?.delete(Uri.parse(AppConstants.baseUrl), true);
      await _jar?.delete(Uri.parse('${site.scheme}://${site.authority}/'), true);
    }
    return confirmed;
  }

  /// 把模組網址換成目前實際服務的站台（webap ↔ webap2、/Web ↔ /web1）。
  ///
  /// 快速存取存的是加入當下的網址；下次登入後站台可能已換，
  /// 直接開舊網址會被學校系統當成未登入。
  String resolveModuleUrl(String url) => webFormsResolve(_dio, url).toString();

  /// 登入後的 webap cookie（供內嵌瀏覽器帶入，讓模組頁可直接操作）。
  Future<Map<String, String>> sessionCookies() async {
    final jar = _jar;
    if (jar == null) return const {};
    final site = webFormsSite(_dio);
    final cookies = await jar.loadForRequest(
      Uri.parse('${site.scheme}://${site.authority}/'),
    );
    // 校方的 cookie 名稱帶前導點（`.PaAuth`），比對時兩者都接受。
    const wanted = {'PaAuth', 'UNIVWeb_SessionId'};
    // F5 負載平衡 cookie（TS01…）也要帶，否則可能被導到另一台伺服器。
    bool keep(String name) => wanted.contains(name) || name.startsWith('TS01');
    return {
      for (final cookie in cookies)
        if (keep(cookie.name.replaceFirst(RegExp(r'^\.'), '')))
          cookie.name: cookie.value,
    };
  }

  /// 登入後的入口內容：主要內容 + 功能選單。
  Future<PortalOverview> loadOverview() async {
    final mainHtml = await _get(AppConstants.mainPagePath);
    if (_isLoggedOut(mainHtml)) throw SessionExpiredFailure();
    final menuHtml = await _get(AppConstants.menuTreePath);
    // 選單連結要對到目前的站台（webap 或 webap2、/Web 或 /web1）。
    final menuUrl = webFormsResolve(_dio, AppConstants.menuTreePath).toString();
    return PortalOverview(
      title: _pageTitle(mainHtml) ?? '校務資訊系統',
      markdown: htmlToMarkdown(mainHtml),
      menu: parsePortalMenu(menuHtml, menuUrl: menuUrl),
      header: parsePortalHeader(mainHtml),
    );
  }

  /// 讀取任一功能模組頁，並轉成 Markdown。
  Future<PortalMarkdownPage> loadPage(
    String url, {
    required String title,
  }) async {
    final html = await _get(url);
    if (_isLoggedOut(html)) throw SessionExpiredFailure();
    return PortalMarkdownPage(
      title: _pageTitle(html) ?? title,
      markdown: htmlToMarkdown(html),
    );
  }

  bool _isLoggedOut(String html) =>
      isRedirectShell(html) || html.contains('未檢測到您的登入資訊');

  String? _loginMessage(String html) {
    final document = html_parser.parse(html);
    final label = document.querySelector(r'[id$="lblMsg"]');
    final text = label?.text.trim() ?? '';
    if (text.isNotEmpty) return text;
    final alerts = extractAlerts(html);
    return alerts.isEmpty ? null : alerts.first;
  }

  String? _pageTitle(String html) {
    final document = html_parser.parse(html);
    final title = document.querySelector('title')?.text.trim() ?? '';
    return title.isEmpty ? null : title;
  }

  Future<String> _get(String path) async {
    try {
      final response = await webFormsSend<String>(
        _dio,
        path,
        options: Options(responseType: ResponseType.plain),
      );
      return response.data ?? '';
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  Future<String> _post(String path, Map<String, String> fields) async {
    try {
      final response = await webFormsSend<String>(
        _dio,
        path,
        method: 'POST',
        data: fields,
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          responseType: ResponseType.plain,
        ),
      );
      return response.data ?? '';
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  Failure _failure(DioException error) {
    logApiFailure(error);
    return failureFrom(error);
  }
}

/// 解析 `MenuTree.aspx`：`.univ-menu-group` 是分類，`a.univ-menu-item` 是模組。
///
/// 連結本身就是 `Main.aspx?...&URL=<模組頁>`，直接沿用即可取得該模組內容；
/// 舊版選單沒有這些 class 時，退回抓所有模組連結。
List<PortalMenuGroup> parsePortalMenu(String html, {String? menuUrl}) {
  if (html.trim().isEmpty) return const [];
  final document = html_parser.parse(html);
  final base = Uri.parse(
    menuUrl ?? '${AppConstants.baseUrl}${AppConstants.menuTreePath}',
  );
  final seen = <String>{};
  final groups = <PortalMenuGroup>[];

  for (final group in document.querySelectorAll('.univ-menu-group')) {
    final title =
        group.querySelector('.univ-menu-parent-name')?.text.trim() ?? '';
    final entries = <PortalMenuEntry>[];
    for (final anchor in group.querySelectorAll('a.univ-menu-item')) {
      final url = _resolveMenuUrl(base, anchor.attributes['href'] ?? '');
      if (url == null || !seen.add(url)) continue;
      final name =
          (anchor.querySelector('.univ-menu-item-name')?.text ?? anchor.text)
              .trim();
      if (name.isEmpty) continue;
      entries.add(
        PortalMenuEntry(
          code: (anchor.querySelector('.univ-menu-item-code')?.text ?? '')
              .trim(),
          title: name,
          url: url,
        ),
      );
    }
    if (entries.isEmpty) continue;
    groups.add(
      PortalMenuGroup(title: title.isEmpty ? '功能' : title, entries: entries),
    );
  }
  if (groups.isNotEmpty) return groups;

  final fallback = <PortalMenuEntry>[];
  for (final anchor in document.querySelectorAll('a[href]')) {
    final url = _resolveMenuUrl(base, anchor.attributes['href'] ?? '');
    if (url == null || !seen.add(url)) continue;
    final name = anchor.text.trim();
    if (name.isEmpty) continue;
    fallback.add(PortalMenuEntry(code: '', title: name, url: url));
  }
  if (fallback.isEmpty) return const [];
  return [PortalMenuGroup(title: '功能選單', entries: fallback)];
}

/// 只接受指向 `.aspx` 頁面的連結（排除 javascript postback 與外部連結）。
String? _resolveMenuUrl(Uri base, String href) {
  final trimmed = href.trim();
  if (trimmed.isEmpty || trimmed.startsWith('javascript:')) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || uri.hasScheme && uri.scheme != 'https') return null;
  final resolved = base.resolveUri(uri);
  if (resolved.host != base.host) return null;
  if (!resolved.path.toLowerCase().endsWith('.aspx')) return null;
  return resolved.toString();
}
