/// 可自訂的介面項目：底部導覽分頁與首頁「常用功能」共用同一份目錄。
library;

import 'package:flutter/material.dart';

import '../../app/router.dart';

/// 底部導覽最多幾個（超過就必须先移除一個）。
const int kMaxNavItems = 5;

/// 一個可放進底部導覽或首頁常用功能的目的地。
///
/// [branch] 是 `StatefulShellRoute` 的分支編號，必須與 `app.dart` 的分支順序一致。
class AppDestination {
  const AppDestination({
    required this.id,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.branch,
    required this.route,
    this.shortLabel,
  });

  final String id;
  final String label;

  /// 首頁常用功能用的短標籤（沒有就沿用 [label]）。
  final String? shortLabel;
  final IconData icon;
  final IconData selectedIcon;
  final int branch;
  final String route;

  String get tileLabel => shortLabel ?? label;
}

/// 完整目的地清單（順序 = 分支順序 = 預設顯示順序）。
const List<AppDestination> kDestinations = [
  AppDestination(
    id: 'home',
    label: '首頁',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home,
    branch: 0,
    route: kRouteDashboard,
  ),
  AppDestination(
    id: 'timetable',
    label: '課表',
    icon: Icons.calendar_month_outlined,
    selectedIcon: Icons.calendar_month,
    branch: 1,
    route: kRouteTimetable,
  ),
  AppDestination(
    id: 'grades',
    label: '成績',
    icon: Icons.grade_outlined,
    selectedIcon: Icons.grade,
    branch: 2,
    route: kRouteGrades,
  ),
  AppDestination(
    id: 'announcements',
    label: '公告',
    icon: Icons.campaign_outlined,
    selectedIcon: Icons.campaign,
    branch: 3,
    route: kRouteAnnouncements,
  ),
  AppDestination(
    id: 'more',
    label: '更多',
    icon: Icons.menu_open_outlined,
    selectedIcon: Icons.menu_open,
    branch: 4,
    route: kRouteMore,
  ),
  AppDestination(
    id: 'attendance',
    label: '出缺勤',
    icon: Icons.event_available_outlined,
    selectedIcon: Icons.event_available,
    branch: 5,
    route: kRouteAttendance,
  ),
  AppDestination(
    id: 'courseSelection',
    label: '選課結果查詢',
    icon: Icons.class_outlined,
    selectedIcon: Icons.class_,
    branch: 6,
    route: kRouteCourseSelection,
  ),
  AppDestination(
    id: 'leave',
    label: '請假申請',
    shortLabel: '請假',
    icon: Icons.event_busy_outlined,
    selectedIcon: Icons.event_busy,
    branch: 7,
    route: kRouteLeaveApplication,
  ),
  AppDestination(
    id: 'profile',
    label: '個人資料',
    shortLabel: '個人',
    icon: Icons.badge_outlined,
    selectedIcon: Icons.badge,
    branch: 8,
    route: kRouteProfile,
  ),
  AppDestination(
    id: 'courseSearch',
    label: '課程查詢',
    icon: Icons.search,
    selectedIcon: Icons.search,
    branch: 9,
    route: kRouteCourseSearch,
  ),
  AppDestination(
    id: 'settings',
    label: '設定',
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
    branch: 10,
    route: kRouteSettings,
  ),
  AppDestination(
    id: 'rewardPunish',
    label: '個人獎懲',
    shortLabel: '獎懲',
    icon: Icons.military_tech_outlined,
    selectedIcon: Icons.military_tech,
    branch: 11,
    route: kRouteRewardPunish,
  ),
  AppDestination(
    id: 'learningAlert',
    label: '學習預警',
    shortLabel: '預警',
    icon: Icons.notification_important_outlined,
    selectedIcon: Icons.notification_important,
    branch: 12,
    route: kRouteLearningAlert,
  ),
  AppDestination(
    id: 'portal',
    label: '校務資訊系統',
    shortLabel: '校務',
    icon: Icons.language_outlined,
    selectedIcon: Icons.language,
    branch: 13,
    route: kRoutePortal,
  ),
  AppDestination(
    id: 'activities',
    label: '活動報名',
    icon: Icons.how_to_reg_outlined,
    selectedIcon: Icons.how_to_reg,
    branch: 14,
    route: kRouteActivities,
  ),
  AppDestination(
    id: 'calendar',
    label: '行事曆',
    icon: Icons.calendar_today_outlined,
    selectedIcon: Icons.calendar_today,
    branch: 15,
    route: kRouteCalendar,
  ),
];

/// 預設的底部導覽（五個分頁）。
const List<String> kDefaultNavItems = [
  'home',
  'timetable',
  'grades',
  'portal',
  'more',
];

/// 預設的首頁常用功能。
const List<String> kDefaultQuickActionIds = [
  'attendance',
  'courseSelection',
  'leave',
  'profile',
  'activities',
  'calendar',
];

AppDestination? destinationById(String id) {
  for (final item in kDestinations) {
    if (item.id == id) return item;
  }
  return null;
}

/// 依 id 順序取出有效目的地，忽略不存在的 id。
List<AppDestination> destinationsForIds(Iterable<String> ids) {
  final result = <AppDestination>[];
  for (final id in ids) {
    final destination = destinationById(id);
    if (destination != null) result.add(destination);
  }
  return result;
}

AppDestination? destinationByBranch(int branch) {
  for (final item in kDestinations) {
    if (item.branch == branch) return item;
  }
  return null;
}
