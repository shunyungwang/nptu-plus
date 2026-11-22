/// Auth Repository 抽象介面（domain 層，data 層實作）。
library;

abstract class AuthRepository {
  /// 以校務帳號密碼登入 RWD API；成功回 true，失敗擲回對應 [Failure]。
  Future<bool> signIn({required String account, required String password});

  /// 還原已保存的登入憑證（App 冷啟動時呼叫）。
  Future<bool> restoreSession();

  /// 登出並清除本機憑證；回傳伺服器端是否確認登出。
  Future<bool> signOut();
}
