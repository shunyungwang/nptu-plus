/// Network 層 Provider：CookieJar、Dio、Auth Session Storage。
library;

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../storage/auth_session_storage.dart';
import 'rwd_client.dart';
import 'webforms_client.dart';

/// CookieJar（main.dart 以檔案路徑 override 注入）。
final cookieJarProvider = Provider<CookieJar>((ref) {
  throw UnimplementedError('main.dart 必須 override 注入 PersistCookieJar');
});

/// 安全儲存。
final secureStorageProvider = Provider<FlutterSecureStorage>(
  (ref) => const FlutterSecureStorage(),
);

/// 進行中請求的追蹤器：換帳號時可整批取消，避免舊請求回寫新帳號畫面。
final sessionRequestTrackerProvider = Provider<SessionRequestTracker>(
  (ref) => SessionRequestTracker(),
);

/// 校務 API 的 Dio（RWD JSON API + CookieJar + 請求追蹤器）。
final dioProvider = Provider<Dio>(
  (ref) => buildRwdDio(
    cookieJar: ref.watch(cookieJarProvider),
    tracker: ref.watch(sessionRequestTrackerProvider),
  ),
);

/// Session 安全儲存。
final authSessionStorageProvider = Provider<AuthSessionStorage>(
  (ref) => AuthSessionStorage(ref.watch(secureStorageProvider)),
);

/// 校務資訊系統（webap）的 Dio：CookieJar 內含 `.PaAuth`，與 RWD API 各自獨立。
final webFormsDioProvider = Provider<Dio>(
  (ref) => buildWebFormsDio(
    cookieJar: ref.watch(cookieJarProvider),
    tracker: ref.watch(sessionRequestTrackerProvider),
  ),
);
