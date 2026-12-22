/// 本機測試模式：`test` / `test`（大學部）或 `test1` / `test1`（碩士班）
/// 登入後不連校務系統，全部資料由本機提供。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 測試帳號（只存在 App 內，與校務系統無關）。
/// `test` / `test` 是大學部，`test1` / `test1` 是碩士班。
const String kDemoAccount = 'test';
const String kDemoMasterAccount = 'test1';

bool isDemoCredentials(String account, String password) {
  final id = account.trim().toLowerCase();
  return (id == kDemoAccount && password == kDemoAccount) ||
      (id == kDemoMasterAccount && password == kDemoMasterAccount);
}

/// 測試帳號是否為碩士班（`test1`）。
bool isDemoMasterAccount(String? account) =>
    account?.trim().toLowerCase() == kDemoMasterAccount;

final demoModeProvider = NotifierProvider<DemoModeController, bool>(
  DemoModeController.new,
);

class DemoModeController extends Notifier<bool> {
  @override
  bool build() => false;

  void enable() => state = true;

  void disable() => state = false;
}
