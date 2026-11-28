/// 分頁導覽歷史：只記錄「底部導覽分頁的根頁面」。
///
/// 設計原則：
/// - `push` 出來的頁面（課程詳情、WebView、設定子頁…）由 Navigator 自己的
///   堆疊處理，不記在這裡；這樣系統返回、邊緣滑動返回與 App 返回鍵都走
///   同一套 Navigator pop，不會出現「跳過一層」或「回到已關閉頁面」。
/// - 這裡只負責分頁根頁面的「上一個實際造訪分頁」，供 Shell 在最上層
///   按返回時切回上一個分頁；push 頁面永遠先被 pop。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/layout/layout_catalog.dart';
import 'router.dart';

/// 所有分頁根路徑（與 [kDestinations] 同步，包含使用者自訂加入導覽列的分頁）。
final Set<String> _branchRoutes = {
  for (final destination in kDestinations) destination.route,
};

/// 分頁根頁面的造訪順序。
///
/// 只保留分頁根路徑；重複拜訪同一個分頁（例如首頁→成績→首頁）會保留順序，
/// 因此返回時能回到「真的上一個分頁」，而不是固定回首頁。
class BranchBackStack {
  BranchBackStack({this.maxEntries = 50});

  final int maxEntries;
  final List<String> _entries = <String>[];

  List<String> get entries => List<String>.unmodifiable(_entries);

  String? get current => _entries.isEmpty ? null : _entries.last;

  bool isBranch(String path) => _branchRoutes.contains(path);

  /// 記錄分頁根頁面；連續重複不記錄，push 頁面忽略。
  void record(String path) {
    if (path.isEmpty || !isBranch(path)) return;
    if (_entries.isNotEmpty && _entries.last == path) return;
    _entries.add(path);
    if (_entries.length > maxEntries) {
      _entries.removeRange(0, _entries.length - maxEntries);
    }
  }

  /// 取得目前分頁之前的分頁，並把目前分頁從歷史移除。
  String? previous(String currentPath) {
    while (_entries.isNotEmpty && _entries.last == currentPath) {
      _entries.removeLast();
    }
    if (_entries.isEmpty) return null;
    return _entries.removeLast();
  }

  void clear() => _entries.clear();
}

/// 把 [BranchBackStack] 接上 GoRouter：監聽導覽變化、處理分頁層返回。
class NavigationHistory {
  NavigationHistory(
    this._router, {
    this.throttle = const Duration(milliseconds: 280),
  }) {
    _router.routerDelegate.addListener(_onLocationChanged);
    _onLocationChanged();
  }

  final GoRouter _router;

  /// 快速連按返回鍵時，避免同一次導覽被觸發兩次。
  final Duration throttle;

  final BranchBackStack _stack = BranchBackStack();
  DateTime? _lastActionAt;

  /// 測試用：目前的分頁歷史。
  BranchBackStack get stack => _stack;

  String get _location => _router.routerDelegate.currentConfiguration.uri.path;

  void _onLocationChanged() {
    final path = _location;
    if (path == kRouteLogin) {
      // 登出／換帳號後不要帶著舊帳號的分頁歷史。
      _stack.clear();
      return;
    }
    _stack.record(path);
  }

  bool _isThrottled() {
    final now = DateTime.now();
    final last = _lastActionAt;
    if (last != null && now.difference(last) < throttle) return true;
    _lastActionAt = now;
    return false;
  }

  /// 返回上一層。
  ///
  /// - 有 push 頁面：先 pop（由上層 Navigator 處理）。
  /// - 在分頁根頁面：切回上一個實際造訪的分頁。
  /// - 在首頁：回傳 false，由 UI 決定是否退出 App。
  bool goBack() {
    if (_router.canPop()) {
      if (_isThrottled()) return true;
      _router.pop();
      return true;
    }

    final current = _location;
    if (current == kRouteLogin) return false;

    // 首頁是第一層，直接交給系統（UI 以「再按一次退出」處理）。
    if (current == kRouteDashboard) return false;

    if (_isThrottled()) return true;

    final previous = _stack.previous(current);
    // 冷啟動直接落在某個分頁時沒有歷史，退回首頁仍是合理的一層。
    _router.go(previous ?? kRouteDashboard);
    return true;
  }

  void dispose() => _router.routerDelegate.removeListener(_onLocationChanged);
}

/// 每個 Router 一份歷史；用參數建立，避免 Router 與 Provider 互相依賴。
final navigationHistoryProvider = Provider.family<NavigationHistory, GoRouter>((
  ref,
  router,
) {
  final history = NavigationHistory(router);
  ref.onDispose(history.dispose);
  return history;
});
