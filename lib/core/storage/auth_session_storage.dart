/// 登入憑證安全儲存 — Android Keystore 保護（flutter_secure_storage）。
///
/// 保存學號、WebForms 的 `.PaAuth` cookie 值，以及登入密碼：
/// 「校務資訊系統」只需要使用者輸入驗證碼，帳密由這裡帶入，避免二次輸入。
/// 三者都只存在系統加密儲存區，不寫入 Log、不進版本控制。
library;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 儲存鍵值。
const String kAuthCookieKey = 'auth.paAuthCookie';
const String kAccountKey = 'auth.account';
const String kPasswordKey = 'auth.password';

class AuthSessionStorage {
  AuthSessionStorage(this._secure);

  final FlutterSecureStorage _secure;

  Future<void> saveSession({
    required String account,
    required String paAuthCookie,
    String? password,
  }) async {
    await _secure.write(key: kAccountKey, value: account);
    await _secure.write(key: kAuthCookieKey, value: paAuthCookie);
    if (password != null && password.isNotEmpty) {
      await _secure.write(key: kPasswordKey, value: password);
    }
  }

  Future<String?> readAuthCookie() => _secure.read(key: kAuthCookieKey);

  Future<String?> readAccount() => _secure.read(key: kAccountKey);

  /// 登入密碼（供校務資訊系統自動帶入）；沒有存過時回傳 null。
  Future<String?> readPassword() => _secure.read(key: kPasswordKey);

  Future<void> clear() async {
    await _secure.delete(key: kAuthCookieKey);
    await _secure.delete(key: kAccountKey);
    await _secure.delete(key: kPasswordKey);
  }
}
