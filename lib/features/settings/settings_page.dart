/// 設定：分組式清單，一組一張卡，不為每個項目各開一張卡。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/widgets/app_surfaces.dart';
import '../shell/app_back_button.dart';
import '../widgets/widget_bridge.dart';

const List<(ThemeMode, String, IconData)> kThemeOptions = [
  (ThemeMode.light, '淺色（Pure White）', Icons.light_mode_outlined),
  (ThemeMode.dark, '深色（OLED Black）', Icons.dark_mode_outlined),
  (ThemeMode.system, '跟隨系統', Icons.brightness_auto_outlined),
];

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _signingOut = false;

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    var warning = false;
    try {
      final serverConfirmed = await ref
          .read(authStatusProvider.notifier)
          .signOut();
      warning = !serverConfirmed;
    } catch (_) {
      warning = true;
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
    if (!mounted) return;
    try {
      await WidgetBridge.clearTimetable();
    } catch (_) {
      // 桌面小工具不是必要功能；沒有原生頻道時不影響登出。
    }
    if (!mounted) return;
    if (warning) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('此裝置已登出；校務系統未確認伺服器端登出。')));
    }
    GoRouter.of(context).go(kRouteLogin);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final account = ref.watch(currentAccountProvider);

    return Scaffold(
      appBar: AppBar(leading: const AppBackButton(), title: const Text('設定')),
      body: ListView(
        padding: AppDimensions.pageInsets,
        children: [
          const AppSectionHeader(title: '外觀'),
          const _ThemeModeCard(),

          const SizedBox(height: AppDimensions.sectionGap),
          const AppSectionHeader(title: '介面'),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.cardPadding,
              ),
              leading: const Icon(
                Icons.dashboard_customize_outlined,
                size: AppDimensions.iconMedium,
              ),
              title: Text('導覽列與常用功能', style: theme.textTheme.bodyMedium),
              subtitle: Text('調整底部順序、自訂首頁捷徑', style: theme.textTheme.bodySmall),
              trailing: Icon(
                Icons.chevron_right,
                size: AppDimensions.iconSmall,
                color: theme.colorScheme.outline,
              ),
              onTap: () => context.push(kRouteLayoutSettings),
            ),
          ),

          const SizedBox(height: AppDimensions.sectionGap),
          const AppSectionHeader(title: '帳號'),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Column(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.cardPadding,
                  ),
                  title: Text('目前帳號', style: theme.textTheme.bodyMedium),
                  subtitle: Text(
                    account ?? '未登入',
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: const Icon(
                    Icons.badge_outlined,
                    size: AppDimensions.iconMedium,
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.cardPadding,
                  ),
                  onTap: _signingOut ? null : _signOut,
                  leading: _signingOut
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          Icons.logout,
                          size: AppDimensions.iconMedium,
                          color: theme.colorScheme.error,
                        ),
                  title: Text(
                    _signingOut ? '正在登出…' : '登出',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppDimensions.sectionGap),
          const AppSectionHeader(title: '關於'),
          const _AboutCard(),
        ],
      ),
    );
  }
}

/// 外觀主題選擇（跟隨系統／淺色／深色）。
class _ThemeModeCard extends ConsumerWidget {
  const _ThemeModeCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final mode = ref.watch(themeModeProvider);
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: RadioGroup<ThemeMode>(
        groupValue: mode,
        onChanged: (value) => ref
            .read(themeModeProvider.notifier)
            .setMode(value ?? ThemeMode.system),
        child: Column(
          children: [
            for (var index = 0; index < kThemeOptions.length; index++) ...[
              if (index > 0) const Divider(height: 1),
              RadioListTile<ThemeMode>(
                value: kThemeOptions[index].$1,
                title: Text(
                  kThemeOptions[index].$2,
                  style: theme.textTheme.bodyMedium,
                ),
                secondary: Icon(
                  kThemeOptions[index].$3,
                  size: AppDimensions.iconMedium,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppDimensions.cardPadding,
                ),
                dense: true,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 「關於」卡片：開發者、版本、資料來源。
class _AboutCard extends StatelessWidget {
  const _AboutCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.cardPadding,
            ),
            title: Text('開發者', style: theme.textTheme.bodyMedium),
            subtitle: Text(
              'Shunyung Wang（王舜永）',
              style: theme.textTheme.bodySmall,
            ),
          ),
          const Divider(height: 1),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.cardPadding,
            ),
            title: Text('版本', style: theme.textTheme.bodyMedium),
            trailing: Text('2.0.1+10', style: theme.textTheme.bodySmall),
          ),
          const Divider(height: 1),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.cardPadding,
            ),
            title: Text('資料來源', style: theme.textTheme.bodyMedium),
            subtitle: Text('國立屏東大學校務系統', style: theme.textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
