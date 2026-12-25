/// 底部導航殼：分頁項目與順序由使用者自訂（最多 [kMaxNavItems] 個）。
///
/// 返回邏輯集中在這裡：
/// - push 出來的頁面（課程詳情、WebView…）由 Navigator 先 pop。
/// - 分頁根頁面由 Shell 的 [PopScope] 接住，切回上一個實際造訪的分頁。
/// - 首頁再按返回時，兩秒內按第二次才退出 App，避免誤觸。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/navigation_history.dart';
import '../layout/layout_catalog.dart';
import '../layout/layout_preferences.dart';
import 'glass_nav_bar.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  DateTime? _lastExitAttempt;

  void _handleRootBack(NavigationHistory history) {
    if (history.goBack()) return;

    // 已經在首頁：兩秒內連按兩次才離開，避免誤觸。
    final now = DateTime.now();
    final last = _lastExitAttempt;
    if (last != null && now.difference(last) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _lastExitAttempt = now;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('再按一次返回鍵即可退出 App'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    final items = destinationsForIds(ref.watch(navItemsProvider));
    if (items.isEmpty) return const SizedBox.shrink();

    // 目前分頁若不在導覽列（例如從「更多」進入），就高亮「更多」。
    final selectedId = destinationByBranch(shell.currentIndex)?.id;

    final history = ref.watch(navigationHistoryProvider(GoRouter.of(context)));

    void onSelected(int index) {
      final destination = items[index];
      shell.goBranch(
        destination.branch,
        initialLocation: destination.branch == shell.currentIndex,
      );
    }

    return PopScope(
      // 分頁根頁面不是一個「可 pop 的路由」，所以由這裡接住系統返回。
      // push 頁面在更上層，返回時不會經過這裡。
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleRootBack(history);
      },
      child: ShellScaffold(
        body: shell,
        items: items,
        selectedId: selectedId,
        onSelected: onSelected,
      ),
    );
  }
}

/// 主外殼的 Scaffold：內容延伸到導覽列後方，底部使用共用導覽列。
///
/// `MainShell` 與其他需要相同外殼版面的預覽共用，避免各自維護而產生落差。
class ShellScaffold extends StatelessWidget {
  const ShellScaffold({
    super.key,
    required this.body,
    required this.items,
    required this.selectedId,
    required this.onSelected,
  });

  final Widget body;
  final List<AppDestination> items;

  /// 目前頁面的目的地 id；不在導覽列時退回高亮「更多」。
  final String? selectedId;

  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: body,
      // 內容延伸到膠囊後方，玻璃才有東西可以模糊。
      extendBody: true,
      bottomNavigationBar: _ShellNavBarArea(
        items: items,
        selectedId: selectedId,
        onSelected: onSelected,
      ),
    );
  }
}

/// 底部導覽列外框：安全區、寬度限制與膠囊尺寸。
class _ShellNavBarArea extends StatelessWidget {
  const _ShellNavBarArea({
    required this.items,
    required this.selectedId,
    required this.onSelected,
  });

  final List<AppDestination> items;
  final String? selectedId;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    var selected = items.indexWhere((item) => item.id == selectedId);
    if (selected < 0) {
      final more = items.indexWhere((item) => item.id == 'more');
      selected = more >= 0 ? more : 0;
    }
    // 依項目數量決定膠囊寬度：比原本收緊、但保留一點呼吸空間。
    final barMaxWidth = (items.length * 58.0 + 24).clamp(240.0, 560.0);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      // 固定高度＋受限寬度：避免膠囊被撐到版面中間，選項也不會散太開。
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: barMaxWidth.toDouble()),
          child: SizedBox(
            width: double.infinity,
            height: GlassNavBar.height,
            child: GlassNavBar(
              items: [
                for (final item in items)
                  GlassNavBarItem(
                    icon: item.icon,
                    selectedIcon: item.selectedIcon,
                    label: item.tileLabel,
                  ),
              ],
              selectedIndex: selected,
              onSelected: onSelected,
            ),
          ),
        ),
      ),
    );
  }
}
