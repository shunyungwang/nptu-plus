import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/app/providers.dart';
import 'package:nptu_campus/features/layout/layout_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _container(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('舊版預設會換成新的導覽列與常用功能', () async {
    final container = await _container({
      'ui.nav_items': 'home,timetable,grades,announcements,more',
      'ui.quick_actions':
          'attendance,courseSelection,leave,profile,portal,activities',
    });

    expect(container.read(navItemsProvider), [
      'home',
      'timetable',
      'grades',
      'portal',
      'more',
    ]);
    expect(container.read(quickActionsProvider), [
      'attendance',
      'courseSelection',
      'leave',
      'profile',
      'activities',
      'calendar',
    ]);
  });

  test('上一版四個預設常用功能會補上活動報名與行事曆', () async {
    final container = await _container({
      'ui.nav_items': 'home,timetable,grades,portal,more',
      'ui.quick_actions': 'attendance,courseSelection,leave,profile',
    });

    expect(container.read(navItemsProvider), [
      'home',
      'timetable',
      'grades',
      'portal',
      'more',
    ]);
    expect(container.read(quickActionsProvider), [
      'attendance',
      'courseSelection',
      'leave',
      'profile',
      'activities',
      'calendar',
    ]);
  });

  test('上一版五個預設常用功能會補上行事曆', () async {
    final container = await _container({
      'ui.nav_items': 'home,timetable,grades,portal,more',
      'ui.quick_actions': 'attendance,courseSelection,leave,profile,activities',
    });

    expect(container.read(quickActionsProvider), [
      'attendance',
      'courseSelection',
      'leave',
      'profile',
      'activities',
      'calendar',
    ]);
  });

  test('全新安裝的預設常用功能包含行事曆', () async {
    final container = await _container({});

    expect(container.read(quickActionsProvider), [
      'attendance',
      'courseSelection',
      'leave',
      'profile',
      'activities',
      'calendar',
    ]);
  });

  test('已跑過上一版遷移的預設仍會補上行事曆', () async {
    final container = await _container({
      'ui.defaults.revision_3': true,
      'ui.quick_actions': 'attendance,courseSelection,leave,profile,activities',
    });

    expect(container.read(quickActionsProvider), [
      'attendance',
      'courseSelection',
      'leave',
      'profile',
      'activities',
      'calendar',
    ]);
  });

  test('使用者自訂的配置不會被預設值遷移覆蓋', () async {
    final container = await _container({
      'ui.nav_items': 'home,grades,more',
      'ui.quick_actions': 'grades,attendance',
    });

    expect(container.read(navItemsProvider), ['home', 'grades', 'more']);
    expect(container.read(quickActionsProvider), ['grades', 'attendance']);
  });
}
