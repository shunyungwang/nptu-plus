/// 底部導航殼：分頁項目與順序由使用者自訂（最多 [kMaxNavItems] 個）。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../layout/layout_catalog.dart';
import '../layout/layout_preferences.dart';

class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = [
      for (final id in ref.watch(navItemsProvider))
        if (destinationById(id) != null) destinationById(id)!,
    ];
    if (items.isEmpty) return const SizedBox.shrink();

    // 目前分頁若不在導覽列（例如從「更多」進入），就高亮「更多」。
    var selected = items.indexWhere(
      (item) => item.branch == shell.currentIndex,
    );
    if (selected < 0) {
      final more = items.indexWhere((item) => item.id == 'more');
      selected = more >= 0 ? more : 0;
    }

    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
              width: 1,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: selected,
          onDestinationSelected: (index) {
            final destination = items[index];
            shell.goBranch(
              destination.branch,
              initialLocation: destination.branch == shell.currentIndex,
            );
          },
          destinations: [
            for (final item in items)
              NavigationDestination(
                icon: Icon(item.icon),
                selectedIcon: Icon(item.selectedIcon),
                // 超過 4 個字（例如「校務資訊系統」）會擠壞導覽列，改用短名稱。
                label: item.label.length > 4 ? item.tileLabel : item.label,
              ),
          ],
        ),
      ),
    );
  }
}
