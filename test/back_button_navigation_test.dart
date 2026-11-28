import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nptu_campus/app/navigation_history.dart';
import 'package:nptu_campus/features/shell/app_back_button.dart';

/// 與 App 相同的結構：底部導覽殼 + 每個分頁一條分支 + Shell 層 PopScope。
GoRouter _buildRouter() {
  return GoRouter(
    initialLocation: '/dashboard',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => _TestShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/dashboard',
                builder: (_, _) => const Text('dashboard'),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/more', builder: (_, _) => const _MorePage()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/attendance',
                builder: (_, _) => const Text('attendance'),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

class _MorePage extends StatelessWidget {
  const _MorePage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(leading: const AppBackButton(), title: const Text('more')),
    );
  }
}

class _TestShell extends ConsumerWidget {
  const _TestShell({required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(navigationHistoryProvider(GoRouter.of(context)));
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) history.goBack();
      },
      child: Scaffold(body: shell),
    );
  }
}

String _location(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.toString();

Widget _app(GoRouter router, {NavigationHistory? history}) {
  return ProviderScope(
    overrides: [
      if (history != null)
        navigationHistoryProvider(router).overrideWithValue(history),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

void main() {
  testWidgets('切換分頁後，系統返回鍵回到上一個實際造訪的分頁', (tester) async {
    final router = _buildRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(_app(router));
    await tester.pumpAndSettle();

    router.go('/more');
    await tester.pumpAndSettle();
    router.go('/attendance');
    await tester.pumpAndSettle();
    expect(_location(router), '/attendance');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(_location(router), '/more');
  });

  testWidgets('分頁內 push 的頁面（例如 WebView），返回鍵先關掉它', (tester) async {
    final router = _buildRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(_app(router));
    await tester.pumpAndSettle();

    router.go('/more');
    await tester.pumpAndSettle();

    Navigator.of(tester.element(find.text('more')))
        .push(MaterialPageRoute<void>(builder: (_) => const Text('webview')));
    await tester.pumpAndSettle();
    expect(find.text('webview'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('webview'), findsNothing);
    expect(_location(router), '/more');
  });

  testWidgets('Dialog 開啟時，返回鍵先關閉 Dialog，不離開頁面', (tester) async {
    final router = _buildRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(_app(router));
    await tester.pumpAndSettle();

    router.go('/more');
    await tester.pumpAndSettle();

    showDialog<void>(
      context: tester.element(find.text('more')),
      builder: (_) => const AlertDialog(title: Text('dialog')),
    );
    await tester.pumpAndSettle();
    expect(find.text('dialog'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('dialog'), findsNothing);
    expect(_location(router), '/more');
  });

  testWidgets('快速連按返回鍵不會一次跳過多個分頁', (tester) async {
    final router = _buildRouter();
    final history = NavigationHistory(
      router,
      throttle: const Duration(seconds: 5),
    );
    addTearDown(history.dispose);
    addTearDown(router.dispose);
    await tester.pumpWidget(_app(router, history: history));
    await tester.pumpAndSettle();

    router.go('/more');
    await tester.pumpAndSettle();
    router.go('/attendance');
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // 第二次在節流時間內，應被忽略；不會直接退到 dashboard。
    expect(_location(router), '/more');
  });

  testWidgets('App 內返回鍵與系統返回鍵結果一致', (tester) async {
    final router = _buildRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(_app(router));
    await tester.pumpAndSettle();

    router.go('/more');
    await tester.pumpAndSettle();
    expect(_location(router), '/more');

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    expect(_location(router), '/dashboard');
  });

  testWidgets('在首頁按返回不會再切換分頁', (tester) async {
    final router = _buildRouter();
    final history = NavigationHistory(router);
    addTearDown(history.dispose);
    addTearDown(router.dispose);
    await tester.pumpWidget(_app(router, history: history));
    await tester.pumpAndSettle();

    router.go('/more');
    await tester.pumpAndSettle();
    router.go('/dashboard');
    await tester.pumpAndSettle();

    // 首頁是第一層：goBack 回傳 false，交由 UI 決定是否退出 App。
    expect(history.goBack(), isFalse);
    expect(_location(router), '/dashboard');
  });
}
