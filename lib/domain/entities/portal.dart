/// 校務資訊系統入口相關的資料型別。
library;

import 'dart:typed_data';

/// 一次登入所需的資料：表單隱藏欄位 + 當下這張驗證碼。
class PortalLoginForm {
  const PortalLoginForm({
    required this.hiddenFields,
    required this.captchaBytes,
  });

  final Map<String, String> hiddenFields;
  final Uint8List captchaBytes;
}

/// 選單中的一個模組。
class PortalMenuEntry {
  const PortalMenuEntry({
    required this.code,
    required this.title,
    required this.url,
  });

  final String code;
  final String title;
  final String url;
}

/// 選單中的一個分類（例如「個人資料」）。
class PortalMenuGroup {
  const PortalMenuGroup({required this.title, required this.entries});

  final String title;
  final List<PortalMenuEntry> entries;
}

/// 入口頁頁首資訊：登入者名稱與目前線上人數。
class PortalHeaderInfo {
  const PortalHeaderInfo({this.userName = '', this.onlineCount});

  final String userName;
  final int? onlineCount;
}

/// 入口頁內容。
class PortalOverview {
  const PortalOverview({
    required this.title,
    required this.markdown,
    required this.menu,
    this.header = const PortalHeaderInfo(),
  });

  final PortalHeaderInfo header;

  final String title;
  final String markdown;
  final List<PortalMenuGroup> menu;
}
