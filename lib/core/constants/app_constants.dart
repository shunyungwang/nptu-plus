/// 全域常數：所有對接學校系統的基礎資訊集中在這裡。
/// 來源依據：docs/API_ANALYSIS.md / docs/API_ENDPOINTS.md（Phase 1-3 實測）。
library;

class AppConstants {
  const AppConstants._();

  /// 校務系統基底網址（HTTPS；伺服器端強制 HSTS）。
  static const String baseUrl = 'https://webap.nptu.edu.tw';

  /// 登入頁。
  static const String loginPagePath = '/Web/Secure/default.aspx?sIndex=2';

  /// 圖形驗證碼（JPEG 95x35，4 位數字，綁定 Session）。
  static const String captchaImagePath = '/Web/Modules/CaptchaCreator.aspx';

  /// 語音驗證碼。
  static const String captchaVoicePath =
      '/Web/Modules/CaptchaVoiceHandler.ashx';

  /// 登入後框架首頁（含公告 HOTNEWS_dgData 表格）。
  static const String homePagePath = '/Web/Message/default.aspx';

  /// 主選單。
  static const String menuTreePath = '/Web/Message/MenuTree.aspx';

  /// 個人資料查詢（A0207S）。頁面內含 `#A0207A_imgSTD_PIC` 學生照片。
  static const String studentProfilePath = '/Web/A02/A0207SPage.aspx';

  /// 正式登出（POST CommonHeader:ibtLogOut）。
  static const String mainPagePath = '/Web/Message/Main.aspx';

  // ---- Session / Cookie 名稱（Phase 1 實測）----
  /// 未驗證狀態即核發的 ASP.NET 自訂 Session。
  static const String kSessionCookie = 'UNIVWeb_SessionId';

  /// 登入成功後核發的持久性登入憑證（不透明字串）。
  static const String kAuthCookie = '.PaAuth';

  /// F5 BIG-IP 流量管理 Cookie（每回應重發，需跟隨最新值）。
  static const String kF5Cookie = 'TS01f68d9a';

  // ---- 判斷樣態（Phase 3 實測大小特徵）----
  /// 「未檢測到您的登入資訊」殼頁 ≈145 bytes（登入過期訊號）。
  static const int loginExpiredShellBytes = 145;

  /// 登出後受保護頁的殼頁 ≈177 bytes。
  static const int loggedOutShellBytes = 177;

  /// 登入頁正常渲染大小 ≈23 KB。
  static const int loginPageBytes = 23387;

  // ---- RWD 校務 API（rwdapp.nptu.edu.tw，學校行動版 WebApp 同一套）----
  /// WebApp 入口（同時是 API 的 Origin／Referer）。
  static const String rwdBaseUrl = 'https://rwdapp.nptu.edu.tw';

  /// JSON API 根路徑。
  static const String rwdApiBaseUrl = 'https://rwdapp.nptu.edu.tw/api';

  /// 登入成功後核發的 Express session cookie。
  static const String rwdSessionCookie = 'connect.sid';

  /// 學校公開網站主機（公告連結可能是相對路徑）。
  static const String publicSiteHost = 'https://www.nptu.edu.tw';

  /// 對外公開的公告網站總覽（RWD API 沒有公告資料，改由 App 爬取）。
  static const String publicNewsUrl =
      'https://www.nptu.edu.tw/'
      'p/422-1000-1044.php?Lang=zh-tw';

  /// 公告列表第 [page] 頁（第 1 頁是 `-1044.php`，其餘為 `-1044-N.php`）。
  static String publicNewsUrlForPage(int page, {String categoryId = '1044'}) {
    if (page <= 1) {
      return 'https://www.nptu.edu.tw/p/422-1000-$categoryId.php?Lang=zh-tw';
    }
    return 'https://www.nptu.edu.tw/p/422-1000-$categoryId-$page.php'
        '?Lang=zh-tw';
  }

  // ---- 課務組公開行事曆 ----
  /// 課務組「行事曆」頁（學年公告列表與互動行事曆 iframe）。
  static const String calendarSiteUrl =
      'https://cud.nptu.edu.tw/p/412-1065-4687.php?Lang=zh-tw';

  // ---- 活動報名系統（webap 下的獨立 ASP.NET 子系統）----
  /// 活動報名系統首頁。
  static const String activitySiteUrl = 'https://webap.nptu.edu.tw/aes/';

  /// 公開的活動列表頁（ASP.NET GridView，不需登入）。
  static const String activityListUrl =
      'https://webap.nptu.edu.tw/aes/aes/aee0010.aspx';

  /// 活動詳情頁（校方以彈出視窗開啟）。
  static String activityDetailUrl(String id) =>
      'https://webap.nptu.edu.tw/aes/aes/AEE0010_1.aspx?AsSN=$id';

  /// 活動報名頁。
  static String activitySignupUrl(String id) =>
      'https://webap.nptu.edu.tw/aes/aes/AEE0010.aspx?ASSN=$id';
}
