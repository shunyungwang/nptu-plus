/// 介面配置的保存與讀取（底部導覽項目、首頁常用功能）。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/providers.dart' show sharedPreferencesProvider;
import 'layout_catalog.dart';

const String _navItemsKey = 'ui.nav_items';
const String _quickActionsKey = 'ui.quick_actions';

/// 一次性預設值遷移：只在使用者仍沿用舊預設時換成新預設，
/// 自訂過的導覽列或常用功能不會被覆蓋。
const String _defaultsRevisionKey = 'ui.defaults.revision_4';

const List<String> _previousNavDefaults = [
  'home',
  'timetable',
  'grades',
  'announcements',
  'more',
];

const List<List<String>> _previousQuickDefaults = [
  ['attendance', 'courseSelection', 'leave', 'profile'],
  ['attendance', 'courseSelection', 'leave', 'profile', 'portal'],
  ['attendance', 'courseSelection', 'leave', 'profile', 'portal', 'activities'],
  ['attendance', 'courseSelection', 'leave', 'profile', 'activities'],
];

/// 底部導覽目前顯示的項目 id（最多 [kMaxNavItems] 個，順序即顯示順序）。
final navItemsProvider = NotifierProvider<NavItemsController, List<String>>(
  NavItemsController.new,
);

class NavItemsController extends Notifier<List<String>> {
  @override
  List<String> build() {
    final prefs = ref.read(sharedPreferencesProvider);
    _migrateLayoutDefaults(prefs);
    return _loadIds(
      prefs,
      _navItemsKey,
      kDefaultNavItems,
      maxCount: kMaxNavItems,
    );
  }

  /// 儲存導覽列項目；超過上限或重複時不變更。
  bool save(List<String> ids) {
    final valid = _normalize(ids, maxCount: kMaxNavItems);
    if (valid == null || valid.isEmpty) return false;
    state = List<String>.unmodifiable(valid);
    ref
        .read(sharedPreferencesProvider)
        .setString(_navItemsKey, valid.join(','));
    return true;
  }

  /// 加入一個項目；已達上限時回傳 false（呼叫端顯示提示）。
  bool add(String id) {
    if (state.length >= kMaxNavItems) return false;
    if (state.contains(id)) return false;
    return save([...state, id]);
  }

  bool remove(String id) {
    final next = state.where((item) => item != id).toList();
    if (next.isEmpty) return false;
    return save(next);
  }

  void reset() => save(kDefaultNavItems);
}

/// 首頁「常用功能」的項目 id（依顯示順序，可為空）。
final quickActionsProvider =
    NotifierProvider<QuickActionsController, List<String>>(
      QuickActionsController.new,
    );

class QuickActionsController extends Notifier<List<String>> {
  @override
  List<String> build() {
    final prefs = ref.read(sharedPreferencesProvider);
    _migrateLayoutDefaults(prefs);
    return _loadIds(prefs, _quickActionsKey, kDefaultQuickActionIds);
  }

  void save(List<String> ids) {
    final valid = _normalize(ids) ?? const <String>[];
    state = List<String>.unmodifiable(valid);
    ref
        .read(sharedPreferencesProvider)
        .setString(_quickActionsKey, valid.join(','));
  }

  void reset() => save(kDefaultQuickActionIds);
}

/// 舊版預設值只在「完全等於舊預設」時才更新，避免蓋掉使用者的自訂配置。
void _migrateLayoutDefaults(SharedPreferences prefs) {
  if (prefs.getBool(_defaultsRevisionKey) ?? false) return;

  final nav = prefs.getString(_navItemsKey);
  if (nav != null && _sameIds(nav, _previousNavDefaults)) {
    prefs.setString(_navItemsKey, kDefaultNavItems.join(','));
  }

  final quick = prefs.getString(_quickActionsKey);
  if (quick != null &&
      _previousQuickDefaults.any((ids) => _sameIds(quick, ids))) {
    prefs.setString(_quickActionsKey, kDefaultQuickActionIds.join(','));
  }

  prefs.setBool(_defaultsRevisionKey, true);
}

bool _sameIds(String raw, List<String> ids) {
  final parsed = raw
      .split(',')
      .map((value) => value.trim())
      .where((value) => value.isNotEmpty)
      .toList();
  if (parsed.length != ids.length) return false;
  for (var index = 0; index < ids.length; index++) {
    if (parsed[index] != ids[index]) return false;
  }
  return true;
}

/// 過濾未知 id、去重；`maxCount` 不為 null 且超過上限時回傳 null。
List<String>? _normalize(List<String> ids, {int? maxCount}) {
  final result = <String>[];
  for (final id in ids) {
    if (destinationById(id) == null || result.contains(id)) continue;
    result.add(id);
  }
  if (maxCount != null && result.length > maxCount) return null;
  return result;
}

List<String> _loadIds(
  SharedPreferences prefs,
  String key,
  List<String> fallback, {
  int? maxCount,
}) {
  final raw = prefs.getString(key);
  if (raw == null) return fallback;
  final ids = raw.split(',').map((value) => value.trim()).toList();
  final valid = _normalize(ids, maxCount: maxCount);
  if (valid == null || valid.isEmpty) return fallback;
  return List<String>.unmodifiable(valid);
}
