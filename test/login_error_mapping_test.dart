// 登入錯誤轉換測試：用 Dio 的 HttpClientAdapter 模擬校方回應，
// 驗證「密碼錯誤（500）」與「真正 5xx」能正確區分。
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/core/errors/failures.dart';
import 'package:nptu_campus/core/network/api_error_mapper.dart';

/// 固定回應的 Dio adapter（不需要真實網路）。
class _MockAdapter implements HttpClientAdapter {
  _MockAdapter(this.statusCode, this.body);

  final int statusCode;
  final String body;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    body,
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

Dio _mockDio(int statusCode, String body) => Dio(
  BaseOptions(
    baseUrl: 'https://example.invalid',
    // 與 buildRwdDio 相同：5xx 會變成 DioException。
    validateStatus: (status) => status != null && status < 500,
  ),
)..httpClientAdapter = _MockAdapter(statusCode, body);

Future<Failure> _loginFailure(int statusCode, String body) async {
  try {
    await _mockDio(statusCode, body).post<dynamic>('/auth/login');
    fail('預期收到 DioException');
  } on DioException catch (error) {
    return failureFrom(error, isLogin: true);
  }
}

void main() {
  test('500 + 帳號或密碼錯誤 → CredentialFailure（不顯示 Dio 原文）', () async {
    final failure = await _loginFailure(
      500,
      '{"error":"database_execute_error",'
      '"error_description":"帳號或密碼錯誤，無法登入!!"}',
    );

    expect(failure, isA<CredentialFailure>());
    expect(failure.message, '帳號或密碼錯誤，請重新輸入。');
    expect(failure.message, isNot(contains('validateStatus')));
    expect(failure.message, isNot(contains('database_execute_error')));
  });

  test('500 已登入 → AccountLockedFailure', () async {
    final failure = await _loginFailure(
      500,
      '{"error":"already_logged_in","error_description":"已經登入"}',
    );

    expect(failure, isA<AccountLockedFailure>());
    expect(failure.message, contains('已在其他裝置登入'));
  });

  test('500 真正的伺服器故障 → 通用訊息，不轉貼技術細節', () async {
    final failure = await _loginFailure(
      500,
      '{"error":"database_execute_error",'
      '"error_description":"ORA-00933: SQL command not properly ended"}',
    );

    expect(failure, isA<ServerFailure>());
    expect(failure.message, '學校系統暫時無法使用，請稍後再試。');
    expect(failure.message, isNot(contains('ORA-')));
  });

  test('連線逾時 → NetworkFailure（逾時訊息）', () {
    final failure = failureFrom(
      DioException(
        requestOptions: RequestOptions(path: '/auth/login'),
        type: DioExceptionType.connectionTimeout,
      ),
      isLogin: true,
    );

    expect(failure, isA<NetworkFailure>());
    expect(failure.message, '連線逾時，請檢查網路後再試。');
  });

  test('沒有網路 → NetworkFailure（離線訊息）', () {
    final failure = failureFrom(
      DioException(
        requestOptions: RequestOptions(path: '/auth/login'),
        type: DioExceptionType.connectionError,
      ),
      isLogin: true,
    );

    expect(failure, isA<NetworkFailure>());
    expect(failure.message, contains('沒有網路連線'));
  });

  test('資料 API 的 401 → SessionExpiredFailure', () {
    final failure = failureFrom(
      DioException(
        requestOptions: RequestOptions(path: '/user/info'),
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: RequestOptions(path: '/user/info'),
          statusCode: 401,
        ),
      ),
    );

    expect(failure, isA<SessionExpiredFailure>());
  });
}
