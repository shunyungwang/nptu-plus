/// 本機測試模式：`test` / `test` 登入後不連校務系統，全部資料由本機提供。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 測試帳號（只存在 App 內，與校務系統無關）。
const String kDemoAccount = 'test';
const String kDemoPassword = 'test';

bool isDemoCredentials(String account, String password) =>
    account.trim().toLowerCase() == kDemoAccount && password == kDemoPassword;

final demoModeProvider = NotifierProvider<DemoModeController, bool>(
  DemoModeController.new,
);

class DemoModeController extends Notifier<bool> {
  @override
  bool build() => false;

  void enable() => state = true;

  void disable() => state = false;
}
