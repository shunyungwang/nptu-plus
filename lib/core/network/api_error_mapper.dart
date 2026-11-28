/// 統一的網路錯誤轉換：DioException → 可顯示給使用者的 [Failure]。
///
/// 目的：
/// - UI 永遠只拿到繁中友善訊息，不會看到 Dio 的 `validateStatus` 原文、
///   堆疊或 URL。
/// - 校方「帳號或密碼錯誤」是以 HTTP 500 + JSON 回應，因此不能只看狀態碼；
///   必須讀回應本文的 `error` / `error_description` 特徵。
/// - 真正的 5xx（資料庫、伺服器例外）一律顯示通用訊息。
library;

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../errors/failures.dart';

/// 帳號／密碼錯誤的校方特徵（2026-11 實測：
/// `{"error":"database_execute_error","error_description":"帳號或密碼錯誤，無法登入!!"}`）。
final RegExp _credentialPattern = RegExp(
  r'帳號或密碼|密碼錯誤|密碼不正確|帳號不存在|帳號錯誤|invalid.{0,20}(password|credential|login)',
  caseSensitive: false,
);

/// 帳號被鎖／已在其他裝置登入的特徵。
final RegExp _lockedPattern = RegExp(
  r'鎖|已登入|已簽入|already_logged_in|locked',
  caseSensitive: false,
);

/// 明顯是程式／Dio 原始文字，不可顯示給使用者。
final RegExp _technicalPattern = RegExp(
  r'validateStatus|status code of|DioException|exception|stack ?trace|<html|<!doctype',
  caseSensitive: false,
);

/// 把任何錯誤轉成 [Failure]。
///
/// [isLogin] 為 true 時，5xx 回應會優先依「帳號或密碼錯誤／已登入」特徵判斷，
/// 因為校方登入失敗也是 500。
Failure failureFrom(Object error, {bool isLogin = false}) {
  if (error is Failure) return error;
  if (error is DioException) return _fromDio(error, isLogin: isLogin);
  if (error is TimeoutException) return NetworkFailure.timeout(cause: error);
  return UnknownFailure(cause: error);
}

Failure _fromDio(DioException error, {required bool isLogin}) {
  // 攔截器（登入逾時等）已放入 Failure 的，直接沿用。
  final cause = error.error;
  if (cause is Failure) return cause;

  switch (error.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
      return NetworkFailure.timeout(cause: error);
    case DioExceptionType.connectionError:
    case DioExceptionType.badCertificate:
      return NetworkFailure(cause: error);
    case DioExceptionType.cancel:
      return UnknownFailure(cause: error);
    case DioExceptionType.badResponse:
    case DioExceptionType.unknown:
      break;
  }

  final status = error.response?.statusCode;
  final body = _bodyText(error.response?.data);

  if (isLogin) {
    // 先看本文特徵：校方把密碼錯誤也包成 500。
    if (_lockedPattern.hasMatch(body)) {
      return AccountLockedFailure(cause: body);
    }
    if (_credentialPattern.hasMatch(body)) {
      return CredentialFailure(cause: body);
    }
    if (status == 401 || status == 403) {
      return CredentialFailure(cause: body);
    }
    return ServerFailure(cause: body);
  }

  if (status == 401) return SessionExpiredFailure(cause: body);
  if (status == 403) {
    return ServerFailure(detail: '沒有權限存取這項資料。');
  }
  // 真正的伺服器錯誤：不轉貼校方或 Dio 的技術文字。
  if (status != null && status >= 500) {
    return ServerFailure(cause: body);
  }
  if (body.isNotEmpty && !_technicalPattern.hasMatch(body)) {
    return ServerFailure(detail: body, cause: error);
  }
  return ServerFailure(cause: body);
}

/// 取出 JSON／純文字錯誤訊息，避免把整份 HTML 或密碼欄位帶出去。
String _bodyText(dynamic data) {
  if (data == null) return '';
  if (data is Map) {
    final parts = <String>[];
    for (final key in const [
      'error_description',
      'error',
      'message',
      'Message',
      'error_message',
    ]) {
      final value = data[key];
      if (value == null) continue;
      final text = value.toString().trim();
      if (text.isNotEmpty && text != 'null' && !parts.contains(text)) {
        parts.add(text);
      }
    }
    return parts.join('｜');
  }
  if (data is String) return data.trim();
  return '';
}

/// 只在 debug 模式記錄方法與狀態碼；不記錄網址參數、帳號、密碼或回應本文。
void logApiFailure(DioException error) {
  if (!kDebugMode) return;
  final options = error.requestOptions;
  final status = error.response?.statusCode;
  debugPrint(
    '[api] ${options.method} ${options.path} → '
    '${status ?? error.type.name}',
  );
}
