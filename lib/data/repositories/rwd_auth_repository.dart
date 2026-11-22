/// RWD 校務 API 的登入實作。
///
/// 流程（與學校 WebApp 完全相同，實測 2026-11）：
/// 1. `POST /api/auth/login`，body `{"login_id": ..., "secret": {"password": ...}}`
/// 2. 回應 200 + `{"message": "登入成功", "encryptedPwd": ...}`，並核發
///    `connect.sid` cookie；後續請求只要帶這個 cookie。
/// 3. `POST /api/user/info` 取得使用者資料，成功才視為登入完成。
library;

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/storage/auth_session_storage.dart';
import '../../domain/repositories/auth_repository.dart';

class RwdAuthRepository implements AuthRepository {
  RwdAuthRepository(this._dio, this._storage, {required CookieJar cookieJar})
    : _jar = cookieJar;

  final Dio _dio;
  final CookieJar _jar;
  final AuthSessionStorage _storage;

  static Uri get _baseUri => Uri.parse(AppConstants.rwdApiBaseUrl);

  @override
  Future<bool> signIn({
    required String account,
    required String password,
  }) async {
    final loginId = account.trim();
    if (loginId.isEmpty || password.isEmpty) throw CredentialFailure();

    final Response<dynamic> response;
    try {
      response = await _dio.post<dynamic>(
        '/auth/login',
        data: {
          'login_id': loginId,
          'secret': {'password': password},
        },
      );
    } on DioException catch (error) {
      throw _networkFailure(error);
    }

    final body = response.data;
    final encryptedPwd = body is Map ? body['encryptedPwd'] : null;
    if (response.statusCode != 200 || encryptedPwd is! String) {
      throw _mapLoginError(body);
    }

    final authCookie = await _readSessionCookie();
    if (authCookie == null) {
      throw ServerFailure(detail: '登入未核發 session');
    }

    // 用需要授權的 API 再確認一次，避免只拿到 cookie 卻沒有真正登入。
    final info = await _userInfo();
    if (info == null) throw ServerFailure(detail: '登入後無法取得使用者資料');

    await _storage.saveSession(
      account: loginId,
      paAuthCookie: authCookie,
      password: password,
    );
    return true;
  }

  @override
  Future<bool> restoreSession() async {
    final stored = await _storage.readAuthCookie();
    final jarHasCookie = await _readSessionCookie() != null;
    if (stored == null && !jarHasCookie) return false;

    if (!jarHasCookie && stored != null) {
      await _jar.saveFromResponse(_baseUri, [
        Cookie(AppConstants.rwdSessionCookie, stored)
          ..path = '/'
          ..domain = 'rwdapp.nptu.edu.tw',
      ]);
    }
    final info = await _userInfo();
    if (info == null) {
      await _clearSession();
      return false;
    }
    return true;
  }

  @override
  Future<bool> signOut() async {
    var confirmed = false;
    try {
      final response = await _dio.post<dynamic>('/auth/logout');
      confirmed = response.statusCode == 200;
    } on DioException {
      // 離線或伺服器未回應時仍要清掉本機憑證。
    } finally {
      await _clearSession();
    }
    return confirmed;
  }

  Future<Map<String, dynamic>?> _userInfo() async {
    try {
      final response = await _dio.post<dynamic>('/user/info', data: const {});
      final body = response.data;
      if (response.statusCode != 200 || body is! Map) return null;
      if (body['error'] != null) return null;
      return body.map((key, value) => MapEntry('$key', value));
    } on DioException {
      return null;
    }
  }

  Future<void> _clearSession() async {
    await _storage.clear();
    await _jar.delete(_baseUri, true);
  }

  Future<String?> _readSessionCookie() async {
    final cookies = await _jar.loadForRequest(_baseUri);
    for (final cookie in cookies) {
      if (cookie.name == AppConstants.rwdSessionCookie) return cookie.value;
    }
    return null;
  }

  Failure _mapLoginError(dynamic body) {
    final message = body is Map
        ? '${body['error_description'] ?? body['error'] ?? body['message'] ?? ''}'
        : '';
    if (message.contains('鎖') || message.contains('locked')) {
      return AccountLockedFailure();
    }
    if (message.contains('已登入') || message.contains('已簽入')) {
      return AccountLockedFailure();
    }
    return CredentialFailure();
  }

  Failure _networkFailure(DioException error) {
    final type = error.type;
    if (type == DioExceptionType.connectionTimeout ||
        type == DioExceptionType.receiveTimeout ||
        type == DioExceptionType.sendTimeout ||
        type == DioExceptionType.connectionError) {
      return NetworkFailure();
    }
    return ServerFailure(detail: error.message ?? '登入失敗');
  }
}
