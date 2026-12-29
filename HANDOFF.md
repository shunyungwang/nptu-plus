# NPTU+ 交接文件（給下一個 AI／開發者）

這份文件說明 NPTU+ Flutter Android App 的程式架構、重要決策，以及上傳 GitHub 與建立 Release 的固定流程。開始改程式前請先讀完。


## 1. 專案基本資訊

| 項目 | 內容 |
| :-- | :-- |
| 專案 | NPTU+ 校務系統 App（國立屏東大學） |
| Flutter / Dart | Flutter 3.47.5 stable / Dart 3.13.4（`pubspec.yaml` 要求 `sdk: ^3.13.4`） |
| 平台 | Android（`tw.edu.nptu.campus`），直向 |
| 目前版本 | `2.0.1+10`（最新 Release：v2.0.1） |
| Repo | https://github.com/shunyungwang/nptu-plus.git（branch `main`，`gh` 已登入 `shunyungwang`） |
| 開發者 | Shunyung Wang（王舜永） |
| 回覆語言 | 繁體中文、簡短 |

版本號要同時改這三個地方：

- `pubspec.yaml` → `version: 2.0.1+10`
- `lib/features/settings/settings_page.dart` → 設定的版本文字
- 版本規則：`+數字` 是 Android versionCode，每次發布必須 +1；舊 Release 不可修改或刪除。


## 2. 目錄架構

```
lib/
├── main.dart                     # 啟動：SharedPreferences、PersistCookieJar、還原 Session、同步小工具
├── app/
│   ├── app.dart                  # MaterialApp + GoRouter（登入導向、StatefulShellRoute）
│   ├── router.dart               # 路由路徑常數 kRoute*
│   ├── providers.dart            # authStatus、currentAccount、sessionGeneration、入口／資料 API Provider 組裝
│   ├── student_data_providers.dart  # 所有資料 FutureProvider（都 watch session 世代）
│   └── navigation_history.dart
├── core/
│   ├── constants/app_constants.dart   # 所有學校網址、Cookie 名稱、路徑
│   ├── errors/failures.dart           # Failure 型別（驗證碼錯、帳密錯、Session 過期…）
│   ├── network/
│   │   ├── rwd_client.dart            # RWD JSON API 的 Dio
│   │   ├── webforms_client.dart       # webap Dio + Cookie + 負載平衡站台處理
│   │   ├── providers.dart             # dioProvider、webFormsDioProvider、cookieJarProvider、authSessionStorageProvider
│   │   └── api_error_mapper.dart
│   ├── storage/auth_session_storage.dart  # 帳密與 cookie 存在 flutter_secure_storage
│   ├── demo/demo_mode.dart        # 測試帳號 test／test1 的登入判斷與模式開關
│   ├── theme/                    # Design System（顏色、字級、間距、圓角、元件樣式）
│   ├── widgets/                  # app_surfaces（AppCard、AppSectionHeader、空/錯/載入畫面）、app_picker
│   └── utils/                    # course_format、period_format、field_labels
├── data/
│   ├── contracts/                # 資料介面（StudentDataApi、LeaveApi、RecordApi、CourseSearchApi、PortalApi、ModuleApi、ActivityApi、CalendarApi、NewsApi）
│   ├── datasources/
│   │   ├── rwd_*.dart                 # rwdapp.nptu.edu.tw/api（帳號密碼登入後的 JSON API）
│   │   ├── webforms_*.dart            # webap.nptu.edu.tw WebForms（入口、模組頁、課程查詢、照片）
│   │   ├── nptu_news_api.dart         # 公開公告（爬 www.nptu.edu.tw）
│   │   ├── nptu_activity_api.dart     # 活動報名（爬 webap /aes/aes/aee0010.aspx）
│   │   └── nptu_calendar_api.dart     # 課務組行事曆
│   ├── demo/                     # 測試模式假資料與 Demo API 實作（直接介面實作，不連網）
│   ├── parsers/                  # HTML → Markdown、WebForms 表單解析、個資解析
│   └── repositories/rwd_auth_repository.dart
├── domain/
│   ├── entities/                 # 課表、選課、出缺勤、個資等模型
│   └── repositories/auth_repository.dart
└── features/
    ├── auth/login_page.dart
    ├── shell/                    # main_shell（玻璃底部導覽列）、app_back_button
    ├── dashboard/ timetable/ grades/ announcements/
    ├── course_search/            # 課程查詢（免登入，走 webap A0428S）
    ├── course_selection/
    ├── attendance/ leave/ grade…
    ├── portal/                   # 校務資訊系統（webap）
    │   ├── portal_page.dart           # 登入（驗證碼）、入口、快速存取、功能分類
    │   ├── portal_quick_access.dart   # 快速存取（SharedPreferences）
    │   ├── portal_webview_page.dart   # 以 WebView 開校方原頁面（帶 cookie）
    │   ├── portal_module_page.dart    # 舊版原生模組頁（表單 PostBack），目前入口用 WebView
    │   └── portal_widgets.dart
    ├── calendar/ activities/ profile/ records/ reward/ learning_alert/
    ├── layout/                   # 底部導覽列與首頁常用功能自訂
    ├── settings/settings_page.dart
    └── widgets/                  # widget_sync_service.dart（Dart → Android 小工具同步）
android/app/src/main/kotlin/tw/edu/nptu/campus/
├── MainActivity.kt
└── widgets/                      # 桌面小工具（今天、整週課表、當月行事曆）
    ├── WidgetScreenProvider*.kt（Calendar/Timetable/MonthCalendar）
    ├── WidgetStore.kt / WidgetUpdates.kt / WidgetPalette.kt / WidgetDates.kt
    ├── WidgetMeasure.kt          # 用 TextPaint 量字，不能建 View
    ├── WidgetConfigActivity.kt   # 長按小工具的外觀設定
    └── WidgetThemeReceiver.kt
test/                             # 約 30 個測試檔（widget + unit + golden）
docs/                             # 舊分析文件（見第 8 節：預設不上傳）
```


## 3. 資料來源與架構原則

資料來源分四種，UI 不直接 import `dio`，一律透過 Provider 取得資料。

1. **RWD 校務 API**（`rwdapp.nptu.edu.tw/api`，帳號密碼登入）
   - 用途：學籍、課表、成績、出缺勤、選課查詢、請假、獎懲、學習預警。
   - 入口：`rwd_auth_repository.dart`；後續呼叫由 `dioProvider`（`buildRwdDio`）。
   - 登入成功會回 `encryptedPwd`，目前只用來判斷登入成功，**沒有保存**（圖書館 API 需要它）。
2. **webap 校務資訊系統**（`webap.nptu.edu.tw`，需圖形驗證碼）
   - 入口：`webforms_portal_api.dart`（登入、`Main.aspx`、`MenuTree.aspx` 選單）。
   - 模組頁：`portal_webview_page.dart` 用 WebView 開校方原頁面，帶入 `.PaAuth`、`UNIVWeb_SessionId`、`TS01*` cookie。
   - 課程查詢：`webforms_course_search_api.dart`（A0428S，訪客免登入）。
3. **公開網頁爬蟲**：公告、活動報名、行事曆（`nptu_news_api.dart`、`nptu_activity_api.dart`、`nptu_calendar_api.dart`）。
4. **示範模式**：帳號 `test`／密碼 `test`，`demoModeProvider` 控制，全部用 `data/demo/` 的假資料（`demo_fixtures.dart` 與各 Demo API），不連網。

狀態管理一律 Riverpod。所有帳號相關的 `FutureProvider` 都要呼叫 `_watchSession(ref)`（watch `sessionGenerationProvider` 與 `currentAccountProvider`），換帳號或 Session 過期時世代 +1，舊快取自動作廢，避免看到上一個帳號的資料。


## 4. 重要技術決策與陷阱（改之前必讀）

- **校務系統負載平衡（2026-12 起）**：入口會 302 轉到 `webap` 或 `webap2`，路徑前綴在 `/Web`、`/web`、`/web1`、`/Web1` 之間變動，並帶 `?loadbalance=數字`。
  - 解法在 `core/network/webforms_client.dart`：`webFormsSite`、`webFormsResolve`、`webFormsSend`、`_adoptSite`、`isWebApHost`。所有 webap 請求都要用 `webFormsSend`，才會跟隨 302 並記住目前站台。
  - 快速存取存的是加入當下的網址，開啟前一定要用 `PortalApi.resolveModuleUrl` 換成目前站台，不然會顯示「未檢測到您的登入資訊」。
  - WebView 的 cookie domain 要用 `widget.url` 的 host。
- **Cookie**：`PersistCookieJar(ignoreExpires: true)`（`.PaAuth` 是 session cookie）；`_TolerantCookieManager` 會跳過格式錯誤的 `Set-Cookie`；`_LoginExpiredInterceptor` 略過 3xx，並排除公開頁（`Secure/default.aspx`、`CaptchaCreator.aspx`）。
- **登入過期判斷**：HTML 含「未檢測到您的登入資訊」或 `isRedirectShell(html)`。
- **請求取消**：`SessionRequestTracker` 在登入、登出、Session 過期時取消所有進行中請求。
- **校務系統單一 Session**：沒正常登出會鎖帳號約 5 分鐘。App 登出時會先 POST `CommonHeader:ibtLogOut`，而且在 WebView 內按登出（網址 `/Web/default.htm`）要回傳 `true` 讓入口頁回到登入畫面。
- **桌面小工具**：App 內的 `widget_sync_service.dart` 把課表與行事曆寫給 Android 小工具；小工具在廣播環境不能用 View 量字，`WidgetMeasure.kt` 用 `TextPaint`。改小工具請一起看 `android/.../widgets/`。
- **快速存取**：存在 SharedPreferences 的 `portal.quickAccess`（JSON 陣列，以功能代碼辨識）；`PortalQuickAccessController.reorder` 接收的是最終位置（配合 `ReorderableListView.onReorderItem`）。
- **設計規範**：版面尺寸、間距、圓角都用 `core/theme/` 的常數（`AppDimensions`、`AppSpacing`、`AppRadius`），不要自己寫固定數字；共用卡片與頁面狀態用 `app_surfaces.dart`。
- **DEMO 模式**：新增功能時要考慮 `demoModeProvider`，不要在 demo 模式打真 API。


## 5. 開發與檢查指令（Git Bash on Windows）

```bash
# 分析：一定要指定 lib test，不能直接跑 flutter analyze
# （根目錄有 adaptive_liquid_glass-main/ 與 Scrapling-0.5.1/，會被一起掃）
flutter analyze lib test

# 只跑跟改動有關的測試（優先）
flutter test test/portal_quick_access_test.dart test/portal_quick_access_page_test.dart

# 全測試（目前已知基準：408 過，2 個既有 golden 失敗：screenshots_test.dart 的 dashboard_light／dashboard_dark）
flutter test

# 更新截圖（改到畫面才需要）
flutter test test/screenshots_test.dart --update-goldens

# 需要連學校系統的實測（會用真實帳密，帳密不可寫進檔案或 commit）
flutter test test/live_course_search_test.dart --dart-define=LIVE=true
```

- 沒有連接的 Android 裝置或模擬器時，無法看實機畫面與 logcat；UI 改動要明確告訴使用者「未在實機查看」。
- Scrapling 的 browser 工具目前不可用（Playwright chromium 未安裝），實測 API 請用 `make_request` 或一般 HTTP。
- Python（Windows 原生）看不到 Git Bash 的 `/tmp`，暫存檔若給 Python 讀請放專案內，用完刪除。


## 6. 上傳 GitHub 與建立 Release 的固定流程

**規則：先 commit 給使用者看，等使用者說「好／請 push」才能 push 與建立 Release。不可自己決定上傳。**

步驟：

1. 改程式，跑 `flutter analyze lib test` 與相關測試。
2. 更新版本號（`pubspec.yaml` + `settings_page.dart`，versionCode +1）。
3. commit（訊息用繁體中文、`fix:`／`feat:`／`docs:` 開頭，一句說明為什麼，結尾加 AI 標註）：

```bash
git add <改動的檔案>
git commit -m "$(cat <<'EOF'
fix: 簡短說明修正內容，發布 1.1.x

說明原因與做法。

🤖 Generated with Codebuff
Co-Authored-By: Codebuff <noreply@codebuff.com>
EOF
)"
```

4. 給使用者看 commit（`git log --oneline -3`、`git show --stat HEAD`），等待確認。
5. 使用者確認後：

```bash
git push origin main
flutter build apk --release        # 約 60–150 秒
# 確認 versionCode / versionName
cat build/app/outputs/apk/release/output-metadata.json
cp build/app/outputs/flutter-apk/app-release.apk build/app/outputs/flutter-apk/nptu-plus-1.1.x.apk
sha256sum build/app/outputs/flutter-apk/nptu-plus-1.1.x.apk
gh release create v1.1.x build/app/outputs/flutter-apk/nptu-plus-1.1.x.apk \
  --title "NPTU+ 1.1.x" --latest --notes "$(cat <<'EOF'
## NPTU+ 1.1.x

- 修改項目 1
- 修改項目 2

APK 下載：`nptu-plus-1.1.x.apk`
EOF
)"
gh release view v1.1.x --json name,tagName,assets --jq '{name,tagName,assets:[.assets[]|{name,size}]}'
gh release list --limit 6
```

6. 回報使用者：commit、push、Release 連結、APK 檔名與大小、SHA-256、舊版本沒動；建置成功不代表實機畫面已確認。

注意：

- **不可修改、刪除或覆蓋舊 Release**（v1.1.2、v1.1.1、v1.1.0、1.0.1；1.0.1 的 tag 是 `Android`）。
- `--latest` 設為新版本。
- 建置時沒有任何簽章錯誤就代表用本機 debug key 簽署（`android/key.properties` 不存在，已 gitignore）；不可提交任何 keystore、密碼或帳號。
- 發布完成後 `build/` 與 APK 不會被提交（已 gitignore）。


## 7. 版本歷史

| 版本 | commit | 內容 |
| :-- | :-- | :-- |
| 1.0.1 | `Android` tag | 初版 |
| 1.1.0 | `ab84c7d` | 新增行事曆與桌面小工具 |
| 1.1.1 | `d20dccb` | 小工具版面、自動字級、錯誤訊息 |
| 1.1.2 | `02df007` | 修正校務系統負載平衡轉址、Cookie 例外、內嵌網頁站台 |
| 1.1.3 | `5e0dd22` + `b7fc7bf` | 快速存取修正站台網址、新增編輯排序按鈕 |
| 1.1.4 | `de822c8` + `0cf4791` + `18d11d2` + `68d4380` + `0640ea5` + `5e6c1a1` + `22549d3` + `3fec226` + `c3bde09` + `00a54ec` | 成績頁顯示學業平均／累計學分／操行成績（單列三欄置中）、成績依分數著色（碩士課 70、大學部課 60）、修正快速存取拖曳背景、測試模式 BFBZ001 成績改 59、成績列加上課程類別與必選修、新增測試帳號（test/test 大學部、test1/test1 碩士班） |
| 2.0.0 | `9446ade` | 架構優化：純資料型別搬 domain、統一 contracts 介面、demo 與 API 介面化、解除 core→data、Provider 與欄位對照搬 app／core、feature／測試 import 清理；版本 2.0.0+9 |
| 2.0.1 | `7045954` | 修正成績摘要卡「已取得累計學分」被截斷的問題（改為縮小字級顯示完整標籤）；版本 2.0.1+10 |


## 8. 已知未套用／可延伸的功能

以下已實測可用但 App 尚未使用（報告在 2026-12 稽核）：

- **圖書館 API**（RWD，7 支）：`/library/search`、`/library/book/{id}`、`borrow-record`、`reserve-record`、`renew-book`、`reserve-book`、`reserve-cancel`。需要登入回應的 `encryptedPwd`，目前 `RwdAuthRepository` 登入後把它丟掉；若要做圖書館頁，要先保存它。
- **推播通知**（3 支）：`/fcm-token`、`/fcm-token/channels`、`/fcm-token/notification-history`（需要 Firebase 設定）。
- 其他：`/external-links`、`/collect-logs`、`/course/options`、`/course/search`、`/course/{openId}`、`/teacher/*`、webap 語音驗證碼 `CaptchaVoiceHandler.ashx`。
- webap 101 個模組中有 17 個回「執行結果出現異常」，經實測是校方開放期間或前置條件限制，不是 App 問題。


## 9. 檔案與環境注意事項

- `.gitignore` 會忽略 `/docs/*.md`（本交接文件放根目錄才不會被忽略）、`/analysis/`、`/Scrapling-0.5.1/`、`/adaptive_liquid_glass-main/`、`/校徽檔案/`、keystore、`build/`。這些是使用者本機的分析資料，不要提交。
- 工作區可能有未追蹤的 `NPTU 校務系統.lnk`（桌面捷徑），不要加入 commit。
- 學校帳號密碼只能用在當次測試，不可寫進程式、文件、commit 或訊息；測試完要正常登出。
- 分支 `chore/cleanup-and-refactor` 是舊分支，目前以 `main` 為準。
- `lib/features/portal/portal_module_page.dart` 目前入口流程不用（入口改為 WebView），但測試與 `portal_module_test.dart` 還在，不要隨意刪除。
