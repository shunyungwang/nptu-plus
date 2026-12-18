/// 校務入口的「快速存取」：把常用功能固定在選單最上方。
///
/// 設定存在 SharedPreferences，重新登入或重開 App 都還在；
/// 功能以校方代碼辨識，沒有代碼時比對網址。
library;

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../data/datasources/webforms_portal_api.dart';

String _entryKey(PortalMenuEntry entry) =>
    entry.code.isNotEmpty ? entry.code : entry.url;

/// 兩筆功能是否為同一項。
bool samePortalEntry(PortalMenuEntry a, PortalMenuEntry b) =>
    _entryKey(a) == _entryKey(b);

final portalQuickAccessProvider =
    NotifierProvider<PortalQuickAccessController, List<PortalMenuEntry>>(
      PortalQuickAccessController.new,
    );

class PortalQuickAccessController extends Notifier<List<PortalMenuEntry>> {
  static const String storageKey = 'portal.quickAccess';

  @override
  List<PortalMenuEntry> build() {
    final stored =
        ref.watch(sharedPreferencesProvider).getStringList(storageKey) ??
        const <String>[];
    final entries = <PortalMenuEntry>[];
    for (final raw in stored) {
      final entry = _decode(raw);
      if (entry != null) entries.add(entry);
    }
    return entries;
  }

  bool contains(PortalMenuEntry entry) =>
      state.any((item) => samePortalEntry(item, entry));

  /// 加入或移除一項功能。
  Future<void> toggle(PortalMenuEntry entry) async {
    final next = contains(entry)
        ? [
            for (final item in state)
              if (!samePortalEntry(item, entry)) item,
          ]
        : [...state, entry];
    state = next;
    await _save(next);
  }

  /// 把第 [oldIndex] 項移到第 [newIndex] 項的位置（最後的位置）。
  Future<void> reorder(int oldIndex, int newIndex) async {
    if (oldIndex < 0 || oldIndex >= state.length) return;
    var target = newIndex;
    if (target < 0) target = 0;
    if (target >= state.length) target = state.length - 1;
    if (target == oldIndex) return;
    final next = [...state];
    final moved = next.removeAt(oldIndex);
    next.insert(target, moved);
    state = next;
    await _save(next);
  }

  Future<void> _save(List<PortalMenuEntry> items) async {
    await ref.read(sharedPreferencesProvider).setStringList(storageKey, [
      for (final item in items)
        jsonEncode({'code': item.code, 'title': item.title, 'url': item.url}),
    ]);
  }

  PortalMenuEntry? _decode(String raw) {
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return null;
      final url = map['url'];
      if (url is! String || url.isEmpty) return null;
      return PortalMenuEntry(
        code: map['code'] is String ? map['code'] as String : '',
        title: map['title'] is String ? map['title'] as String : '',
        url: url,
      );
    } catch (_) {
      return null;
    }
  }
}
