import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/app/providers.dart';
import 'package:nptu_campus/data/datasources/webforms_portal_api.dart';
import 'package:nptu_campus/features/portal/portal_quick_access.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _entry = PortalMenuEntry(
  code: 'A0207S',
  title: '個人資料查詢',
  url: 'https://webap.nptu.edu.tw/Web/A02/A0207SPage.aspx',
);

Future<ProviderContainer> _container() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(container.dispose);
  return container;
}

Iterable<String> containerCodes(ProviderContainer container) => container
    .read(portalQuickAccessProvider)
    .map((entry) => entry.code);

void main() {
  test('星號加入與移除快速存取，並寫回 SharedPreferences', () async {
    final container = await _container();
    expect(container.read(portalQuickAccessProvider), isEmpty);

    await container.read(portalQuickAccessProvider.notifier).toggle(_entry);
    expect(container.read(portalQuickAccessProvider).single.code, 'A0207S');
    final prefs = container.read(sharedPreferencesProvider);
    expect(
      prefs.getStringList(PortalQuickAccessController.storageKey),
      hasLength(1),
    );

    await container.read(portalQuickAccessProvider.notifier).toggle(_entry);
    expect(container.read(portalQuickAccessProvider), isEmpty);
    expect(
      prefs.getStringList(PortalQuickAccessController.storageKey),
      isEmpty,
    );
  });

  test('重開 App 後仍讀得已存的快速存取', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final first = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    await first.read(portalQuickAccessProvider.notifier).toggle(_entry);
    first.dispose();

    final second = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(second.dispose);
    final restored = second.read(portalQuickAccessProvider);
    expect(restored.single.title, '個人資料查詢');
    expect(restored.single.url, _entry.url);
  });

  test('調整順序後順序改變，且重開 App 仍保留', () async {
    const second = PortalMenuEntry(
      code: 'A0210S',
      title: '聯絡資訊查詢',
      url: 'https://webap.nptu.edu.tw/Web/A02/A0210SPage.aspx',
    );
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final first = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    final notifier = first.read(portalQuickAccessProvider.notifier);
    await notifier.toggle(_entry);
    await notifier.toggle(second);

    // 把第一項移到最後。
    await notifier.reorder(0, 1);
    expect(
      containerCodes(first).toList(),
      ['A0210S', 'A0207S'],
    );
    first.dispose();

    final restored = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(restored.dispose);
    expect(containerCodes(restored).toList(), ['A0210S', 'A0207S']);
  });

  test('壞掉的字串不會讓快速存取整份失效', () async {
    SharedPreferences.setMockInitialValues({
      PortalQuickAccessController.storageKey: ['not json', '{"url":""}'],
    });
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    expect(container.read(portalQuickAccessProvider), isEmpty);
  });
}
