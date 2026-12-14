# NPTU+ 校務系統 App

國立屏東大學學生用的 Android App，以 Flutter 開發。登入後可以查課表、成績、出缺勤，也能直接在手機上請假。

資料來源有三個：

- 校務資料：學校行動版 WebApp 使用的同一組 API（`rwdapp.nptu.edu.tw`）。
- 公告：學校公開網站（`www.nptu.edu.tw`）。
- 校務資訊系統：`webap.nptu.edu.tw`，進入時要輸入圖形驗證碼。

## 功能

| 功能 | 內容 |
| :-- | :-- |
| 首頁 | 今日課程、最新一則公告、自訂的常用功能捷徑。下拉可重新整理 |
| 課表 | 依星期切換，以時間軸列出每節課。點課程可開啟課程大綱 |
| 成績 | 可選學期，列出科目、學分與分數 |
| 公告 | 依學校網站分類：總覽、一般、招生、活動、榮譽、選課、徵才 |
| 選課查詢 | 可切換學期與選課階段（獎勵預選、第 1 次、第 2 次、選課完成）。同一門課的多個節次合併成一筆 |
| 課程查詢 | 全校開課資料，條件與學校的課表查詢頁相同（學期、系所、學制、科目、教師、星期、節次等）。不需登入 |
| 出缺勤 | 曠課請假紀錄可依核定狀態篩選，另有各科缺曠統計 |
| 請假申請 | 選日期、節次、假別，填原因並可附檔案後送出。已送出的假單可以取消 |
| 個人資料 | 學籍與聯絡資訊，次要欄位預設收合 |
| 個人獎懲、學習預警 | 依學期列出紀錄 |
| 校務資訊系統 | 沿用 App 的帳號密碼，只需輸入驗證碼。功能頁會轉成 App 內的原生畫面 |
| 桌面小工具 | 今天行事曆、整週課表、當月行事曆。長按小工具可選純白、OLED 純黑、透明與文字深淺 |
| 設定 | 淺色、深色或跟隨系統主題。可調整底部導覽列的項目與順序（最多 5 個），以及首頁的常用功能 |

帳號、密碼和登入 cookie 存在 Android 安全儲存區（`flutter_secure_storage`），登出時會清除。密碼會保留，是因為進入校務資訊系統時要自動帶入。

想先看看畫面，可以用測試帳號 `test`／密碼 `test` 登入。這個模式不連線，資料全部是 App 內建的假資料。

## 畫面

截圖使用測試帳號的假資料。每個畫面都有淺色與深色兩個版本，全部放在 [`docs/screenshots/`](docs/screenshots/)。

| 登入 | 首頁 | 課表 |
| :-: | :-: | :-: |
| <img src="docs/screenshots/login_light.png" width="240"> | <img src="docs/screenshots/dashboard_light.png" width="240"> | <img src="docs/screenshots/timetable_light.png" width="240"> |

| 成績 | 公告 | 出缺勤 |
| :-: | :-: | :-: |
| <img src="docs/screenshots/grades_light.png" width="240"> | <img src="docs/screenshots/announcements_light.png" width="240"> | <img src="docs/screenshots/attendance_light.png" width="240"> |

| 缺曠統計 | 選課查詢 | 課程查詢 |
| :-: | :-: | :-: |
| <img src="docs/screenshots/attendance_stats_light.png" width="240"> | <img src="docs/screenshots/course_selection_light.png" width="240"> | <img src="docs/screenshots/course_search_light.png" width="240"> |

| 課程查詢篩選 | 課程詳細資訊 | 個人資料 |
| :-: | :-: | :-: |
| <img src="docs/screenshots/course_search_filter_light.png" width="240"> | <img src="docs/screenshots/course_detail_light.png" width="240"> | <img src="docs/screenshots/profile_light.png" width="240"> |

| 個人獎懲 | 學習預警 | 設定 |
| :-: | :-: | :-: |
| <img src="docs/screenshots/reward_punish_light.png" width="240"> | <img src="docs/screenshots/learning_alert_light.png" width="240"> | <img src="docs/screenshots/settings_light.png" width="240"> |

| 導覽列與常用功能 | 首頁（深色） | 課表（深色） |
| :-: | :-: | :-: |
| <img src="docs/screenshots/layout_settings_light.png" width="240"> | <img src="docs/screenshots/dashboard_dark.png" width="240"> | <img src="docs/screenshots/timetable_dark.png" width="240"> |

## 執行

開發時使用 Flutter 3.47.5（stable）。

```powershell
flutter pub get
flutter run
```

跑測試：

```powershell
flutter test
```

截圖由 `test/screenshots_test.dart` 產生。改了畫面要更新截圖時：

```powershell
flutter test test/screenshots_test.dart --update-goldens
```

## Android 簽署

沒有發行用 keystore 時，release build 會改用本機的 debug key，只適合自己安裝測試。要正式發布，請在 `android/key.properties` 填入 `storeFile`、`storePassword`、`keyAlias`、`keyPassword`。這個檔案和 keystore 都已列在 `.gitignore`，不會被提交。

```powershell
flutter build apk --release
```

## 開發者

Shunyung Wang（王舜永）
