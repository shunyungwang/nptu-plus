/// 校務資訊系統入口 API 介面（data 層，正式版由 WebFormsPortalApi 實作）。
library;

import 'dart:typed_data';

import '../../domain/entities/portal.dart';

abstract class PortalApi {
  /// 目前是否已有可用的校務資訊系統 Session（`.PaAuth`）。
  Future<bool> isLoggedIn();

  /// 取得登入頁（確保 Session 存在）與驗證碼。
  Future<PortalLoginForm> prepareLogin();

  /// 只換一張驗證碼（隱藏欄位在同一個 Session 內仍然有效）。
  Future<Uint8List> refreshCaptcha();

  /// 送出登入。成功時不拋錯；失敗時丟出對應的 Failure。
  Future<void> signIn({
    required PortalLoginForm form,
    required String account,
    required String password,
    required String captcha,
  });

  /// 正常登出並清除本機 cookie；回傳學校端是否確認登出。
  Future<bool> signOut();

  /// 把模組網址換成目前實際服務的站台（webap ↔ webap2、/Web ↔ /web1）。
  String resolveModuleUrl(String url);

  /// 登入後的 webap cookie（供內嵌瀏覽器帶入，讓模組頁可直接操作）。
  Future<Map<String, String>> sessionCookies();

  /// 登入後的入口內容：主要內容 + 功能選單。
  Future<PortalOverview> loadOverview();
}
