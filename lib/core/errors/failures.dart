/// 錯誤模型：Repository 層對上（domain/UI）回傳的失敗型別。
///
/// 對應 Phase 3 實測的學校系統各種回應樣態。
library;

sealed class Failure {
  const Failure({required this.message, this.cause});

  /// 顯示給使用者的訊息（繁體中文）。
  final String message;

  /// 原始例外（log 用，不顯示給使用者）。
  final Object? cause;

  @override
  String toString() => message;
}

/// 網路不可用 / DNS 失敗。
class NetworkFailure extends Failure {
  NetworkFailure({super.cause}) : super(message: '目前沒有網路連線，請確認網路後再試。');

  /// 連線或回應逾時（與「完全沒有網路」分開顯示）。
  NetworkFailure.timeout({super.cause}) : super(message: '連線逾時，請檢查網路後再試。');
}

/// 登入頁解析失敗（頁面結構不符預期 — 學校改版）。
class PageParseFailure extends Failure {
  PageParseFailure({super.cause}) : super(message: '學校系統出現未知的頁面結構，請稍後再試或回報。');
}

/// 驗證碼錯誤。
class CaptchaFailure extends Failure {
  CaptchaFailure({super.cause}) : super(message: '驗證碼不正確，請重新輸入。');
}

/// 帳號或密碼錯誤。
class CredentialFailure extends Failure {
  CredentialFailure({super.cause}) : super(message: '帳號或密碼錯誤，請重新輸入。');
}

/// 帳號被鎖（同一帳號單一 Session；非正常登出 → 鎖 5 分鐘）。
class AccountLockedFailure extends Failure {
  AccountLockedFailure({super.cause})
    : super(message: '帳號已被鎖定或已在其他裝置登入，請稍後再試或洽學校。');
}

/// Session 過期（145 bytes 殼頁樣態 / 轉回登入頁）。
class SessionExpiredFailure extends Failure {
  SessionExpiredFailure({super.cause}) : super(message: '登入已逾時，請重新登入。');
}

/// 伺服器錯誤（「執行結果出現異常」頁 / 5xx）。
///
/// [detail] 只放可顯示給使用者的校方訊息或自訂說明；未提供時一律使用
/// 通用訊息，避免把 Dio／例外原始文字帶到畫面。
class ServerFailure extends Failure {
  ServerFailure({String? detail, super.cause})
    : super(
        message: (detail == null || detail.trim().isEmpty)
            ? '學校系統暫時無法使用，請稍後再試。'
            : detail.trim(),
      );
}

/// 解析資料失敗（表格不存在 / 格式改變）。
class DataParseFailure extends Failure {
  DataParseFailure({String? detail, super.cause})
    : super(message: detail ?? '資料解析失敗，請稍後再試。');
}

/// 該功能在此版本尚未支援（保留下來給未實作的校務模組）。
class UnsupportedFailure extends Failure {
  UnsupportedFailure({required String detail, super.cause})
    : super(message: detail);
}

/// 未知失敗。
class UnknownFailure extends Failure {
  UnknownFailure({super.cause}) : super(message: '發生未預期的錯誤，請稍後再試。');
}
