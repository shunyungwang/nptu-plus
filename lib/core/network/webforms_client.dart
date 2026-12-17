/// 統一 HTTP Client（Dio + CookieJar）— 學校系統 WebForms 串接的基礎。
///
/// 除了 Cookie 持續性與登入過期偵測，這裡也負責「換帳號時中止仍在飛的請求」：
/// 請求完成才發現帳號已切換，是跨帳號資料污染最常見的來源。
library;

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';

import '../constants/app_constants.dart';
import '../errors/failures.dart';

/// 初始化好的 [Dio] 實例。
///
/// - baseUrl 固定為校務系統。
/// - CookieJar 負責 `UNIVWeb_SessionId` / `.PaAuth` / `TS01f68d9a` 的持續性。
/// - [tracker] 追蹤所有進行中的請求，供登入／登出時整批取消。
Dio buildWebFormsDio({
  required CookieJar cookieJar,
  SessionRequestTracker? tracker,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: AppConstants.baseUrl,
      connectTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      followRedirects: false,
      // 伺服器會以 200 + JS 轉址回應；關閉自動轉址利於樣態判斷。
      headers: {
        'Accept': 'text/html,application/json;q=0.9,*/*;q=0.8',
        'Accept-Language': 'zh-TW,zh;q=0.9,en;q=0.8',
      },
      // 遵循學校的 Content-Type（僅 application/x-www-form-urlencoded）。
    ),
  );
  dio.interceptors.add(_TolerantCookieManager(cookieJar));
  dio.interceptors.add(_LoginExpiredInterceptor());
  if (tracker != null) dio.interceptors.add(tracker);
  return dio;
}

/// 追蹤進行中的請求，讓登入／登出可以一次取消上一個帳號的所有請求。
///
/// 每個請求若沒有自己的 [CancelToken]，這裡會補上一個；回應或錯誤回來時移除。
class SessionRequestTracker extends Interceptor {
  final Set<CancelToken> _active = <CancelToken>{};

  /// 目前追蹤中的請求數（測試用）。
  int get activeCount => _active.length;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = options.cancelToken ?? CancelToken();
    options.cancelToken = token;
    _active.add(token);
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _forget(response.requestOptions.cancelToken);
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _forget(err.requestOptions.cancelToken);
    handler.next(err);
  }

  /// 取消所有進行中的請求（換帳號、登出、Session 逾期）。
  void cancelAll([String reason = 'session-changed']) {
    final pending = _active.toList(growable: false);
    _active.clear();
    for (final token in pending) {
      if (!token.isCancelled) token.cancel(reason);
    }
  }

  void _forget(CancelToken? token) {
    if (token != null) _active.remove(token);
  }
}

/// The school's login response includes a malformed `Set-Cookie` header
/// (`Secure;HttpOnly; ...`) alongside valid session cookies. Keep valid cookies
/// and skip only malformed entries so they cannot fail an otherwise good HTTP
/// response.
class _TolerantCookieManager extends CookieManager {
  _TolerantCookieManager(super.cookieJar);

  @override
  Future<void> saveCookies(Response response) async {
    final rawCookies = response.headers['set-cookie'];
    if (rawCookies == null || rawCookies.isEmpty) {
      return super.saveCookies(response);
    }
    final validCookies = <String>[];
    for (final raw in rawCookies) {
      try {
        Cookie.fromSetCookieValue(raw);
        validCookies.add(raw);
      } catch (_) {
        // Ignore this malformed header (FormatException 或 HttpException)，
        // 但繼續儲存其他正常的 cookie。
      }
    }
    response.headers.set('set-cookie', validCookies);
    await super.saveCookies(response);
  }
}

/// 偵測 Phase 3 記錄的「登入過期」殼頁樣態：
/// 回應極小且包含轉回 `/Web/default.htm` 或登入頁的 script。
class _LoginExpiredInterceptor extends Interceptor {
  static final RegExp _redirectStub = RegExp(
    r"default\.htm|Secure/default\.aspx",
    multiLine: true,
  );

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final status = response.statusCode ?? 200;
    // 3xx 是負載平衡轉址（webap ↔ webap2），交給 webFormsSend 跟隨，
    // 不能當成登入過期。
    if (status >= 300 && status < 400) {
      handler.next(response);
      return;
    }
    final data = response.data;
    final path = response.requestOptions.uri.path.toLowerCase();
    final isPublicAuthPage =
        path.endsWith('/secure/default.aspx') ||
        path.endsWith('/modules/captchacreator.aspx');
    if (!isPublicAuthPage &&
        data is String &&
        data.length < 512 &&
        _redirectStub.hasMatch(data)) {
      handler.reject(
        DioException(
          requestOptions: response.requestOptions,
          response: response,
          error: SessionExpiredFailure(),
          message: '校務系統登入已逾時',
        ),
      );
      return;
    }
    handler.next(response);
  }
}

// ---- 站台路由（負載平衡） -------------------------------------------------

const String _siteKey = 'webforms.site';

Uri _defaultSite() => Uri.parse('${AppConstants.baseUrl}/Web/');

/// 是否為校務系統主機（webap、webap2…）。
bool isWebApHost(String host) =>
    RegExp(r'^webap\d*\.nptu\.edu\.tw$', caseSensitive: false).hasMatch(host);

/// 目前實際服務的校務站台（`scheme://host/前綴/`）。
///
/// 2026-12 起校務系統加上負載平衡：入口會 302 轉到 `webap` 或 `webap2`，
/// 站台前綴也會在 `/Web`、`/web1`… 之間變動。記住上次轉到的站台，
/// 後續請求才會送到同一個主機與前綴，Session cookie 才不會遺失。
Uri webFormsSite(Dio dio) {
  final stored = dio.options.extra[_siteKey];
  return stored is Uri ? stored : _defaultSite();
}

/// 把校務路徑（`/Web/...`）或任何 webap 主機的網址，換成目前站台的網址。
Uri webFormsResolve(Dio dio, String url) {
  final site = webFormsSite(dio);
  final target = Uri.tryParse(url.trim());
  if (target == null) return site;
  if (target.hasScheme && !isWebApHost(target.host)) return target;
  final relative = _relativePath(target.path, site);
  if (relative == null) {
    return target.hasScheme
        ? target
        : site.resolve(target.path.replaceFirst(RegExp(r'^/+'), ''));
  }
  return site.resolveUri(
    Uri(path: relative, query: target.hasQuery ? target.query : null),
  );
}

String? _relativePath(String path, Uri site) {
  if (path.toLowerCase().startsWith(site.path.toLowerCase())) {
    return path.substring(site.path.length);
  }
  final match = RegExp(r'^/[Ww]eb\d?/(.*)$').firstMatch(path);
  return match?.group(1);
}

/// 送出請求並自動跟隨 302；每次轉址都更新站台（主機與前綴）。
Future<Response<T>> webFormsSend<T>(
  Dio dio,
  String url, {
  String method = 'GET',
  Object? data,
  Options? options,
}) async {
  var uri = webFormsResolve(dio, url);
  var requestMethod = method;
  Object? requestData = data;
  var requestOptions = options;
  Response<T>? last;
  for (var hop = 0; hop <= 6; hop++) {
    final response = await dio.requestUri<T>(
      uri,
      data: requestData,
      options: (requestOptions ?? Options()).copyWith(
        method: requestMethod,
        followRedirects: false,
        validateStatus: (status) => status != null && status < 400,
      ),
    );
    last = response;
    final status = response.statusCode ?? 200;
    final location = response.headers.value('location');
    if (status < 300 || status >= 400 || location == null) return response;
    final next = uri.resolve(location);
    _adoptSite(dio, uri, next);
    uri = webFormsResolve(dio, next.toString());
    // 跟瀏覽器一樣：轉址後一律用 GET 重新取得頁面（不重送表單）。
    requestMethod = 'GET';
    requestData = null;
    requestOptions = Options(
      headers: requestOptions?.headers,
      responseType: requestOptions?.responseType,
    );
  }
  return last!;
}

/// 從轉址目標學到新的站台：主機可能換成 webap2，路徑前綴可能換成 /Web1/。
void _adoptSite(Dio dio, Uri requested, Uri next) {
  if (!isWebApHost(next.host)) return;
  final site = webFormsSite(dio);
  final relative = _relativePath(requested.path, site) ?? '';
  final nextPath = next.path;
  final tail = relative.isEmpty ? '' : '/$relative';
  if (tail.isNotEmpty && nextPath.toLowerCase().endsWith(tail.toLowerCase())) {
    final prefix = nextPath.substring(0, nextPath.length - relative.length);
    dio.options.extra[_siteKey] = Uri.parse(
      '${next.scheme}://${next.authority}'
      '${prefix.endsWith('/') ? prefix : '$prefix/'}',
    );
    return;
  }
  dio.options.extra[_siteKey] = site.replace(
    scheme: next.scheme,
    host: next.host,
    port: next.port,
  );
}
