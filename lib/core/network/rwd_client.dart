/// RWD 校務 API 的 HTTP client。
///
/// 學校行動版 WebApp（rwdapp.nptu.edu.tw）是一套 JSON API：
/// 登入只送帳號密碼，成功後以 `connect.sid` cookie 維持 session，
/// 沒有圖形驗證碼、沒有簽章標頭。這個 client 只負責連線與 cookie 持續性。
library;

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';

import '../constants/app_constants.dart';
import 'webforms_client.dart' show SessionRequestTracker;

Dio buildRwdDio({
  required CookieJar cookieJar,
  SessionRequestTracker? tracker,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: AppConstants.rwdApiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
      // API 以 4xx/5xx + JSON 說明錯誤，交給呼叫端判斷，不讓 Dio 直接丟例外。
      validateStatus: (status) => status != null && status < 500,
      headers: {
        'Accept': 'application/json',
        'Origin': AppConstants.rwdBaseUrl,
        'Referer': '${AppConstants.rwdBaseUrl}/login',
      },
    ),
  );
  dio.interceptors.add(CookieManager(cookieJar));
  if (tracker != null) dio.interceptors.add(tracker);
  return dio;
}
