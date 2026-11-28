/// 全站頁面左上角的返回鍵。
///
/// 與 Android 系統返回鍵完全一致：
/// 1. 先交給目前頁面的 Navigator（含 `PopScope` 的未儲存提醒、Dialog 等）。
/// 2. 已經在最上層分頁根頁面時，才切回上一個實際造訪的分頁。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/navigation_history.dart';

/// 防止快速連點返回鍵造成連續 pop。
DateTime? _lastBackRequest;

/// 回到 App 上一頁。
Future<void> goBackInApp(BuildContext context) async {
  final now = DateTime.now();
  final last = _lastBackRequest;
  if (last != null &&
      now.difference(last) < const Duration(milliseconds: 280)) {
    return;
  }
  _lastBackRequest = now;

  // 交給 Navigator：push 頁面會帶轉場 pop；有 PopScope 的頁面會先顯示提醒。
  if (await Navigator.of(context).maybePop()) return;
  if (!context.mounted) return;

  final history = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(navigationHistoryProvider(GoRouter.of(context)));
  history.goBack();
}

/// AppBar 左上角的返回鍵。
class AppBackButton extends StatelessWidget {
  const AppBackButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      tooltip: '返回',
      onPressed: () => goBackInApp(context),
    );
  }
}
