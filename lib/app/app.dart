/// App 根 Widget 與 Router Provider：Material 3 + Light/Dark/System 主題。
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/theme_provider.dart';
import 'providers.dart';
import 'router.dart';
import '../features/activities/activities_page.dart';
import '../features/announcements/announcements_page.dart';
import '../features/attendance/attendance_page.dart';
import '../features/auth/login_page.dart';
import '../features/calendar/calendar_page.dart';
import '../features/course_search/course_detail_page.dart';
import '../features/course_search/course_search_page.dart';
import '../features/course_selection/course_selection_page.dart';
import '../features/dashboard/dashboard_page.dart';
import '../features/grades/grades_page.dart';
import '../features/layout/layout_settings_page.dart';
import '../features/learning_alert/learning_alert_page.dart';
import '../features/leave/leave_application_page.dart';
import '../features/more/more_page.dart';
import '../features/portal/portal_page.dart';
import '../features/profile/profile_page.dart';
import '../features/reward/reward_punish_page.dart';
import '../features/settings/settings_page.dart';
import '../features/shell/main_shell.dart';
import '../features/timetable/timetable_page.dart';

/// 全域 Router：以 [refreshListenable] 反映登入狀態變化。
final routerProvider = Provider<GoRouter>((ref) {
  // 監聽登入狀態；變化時觸發 GoRouter 重新評估 redirect。
  final notifier = ValueNotifier(0);
  ref.listen(authStatusProvider, (_, _) => notifier.value++);
  ref.onDispose(notifier.dispose);

  return GoRouter(
    refreshListenable: notifier,
    initialLocation: kRouteDashboard,
    redirect: (context, state) {
      final logged = ref.read(authStatusProvider) == AuthStatus.loggedIn;
      final isLogin = state.uri.path == kRouteLogin;
      if (!logged && !isLogin) return kRouteLogin;
      if (logged && isLogin) return kRouteDashboard;
      return null;
    },
    routes: [
      GoRoute(
        path: kRouteLogin,
        builder: (context, state) => const LoginPage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => MainShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: kRouteDashboard,
                builder: (_, _) => const DashboardPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: kRouteTimetable,
                builder: (_, _) => const TimetablePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: kRouteGrades,
                builder: (_, _) => const GradesPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: kRouteAnnouncements,
                builder: (_, _) => const AnnouncementsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: kRouteMore, builder: (_, _) => const MorePage()),
            ],
          ),
          // 以下分頁預設不放進底部導覽，使用者可在設定中自行加入。
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: kRouteAttendance,
                builder: (_, _) => const AttendancePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: kRouteCourseSelection,
                builder: (_, _) => const CourseSelectionPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: kRouteLeaveApplication,
                builder: (_, _) => const LeaveApplicationPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: kRouteProfile,
                builder: (_, _) => const ProfilePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: kRouteCourseSearch,
                builder: (_, _) => const CourseSearchPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: kRouteSettings,
                builder: (_, _) => const SettingsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: kRouteRewardPunish,
                builder: (_, _) => const RewardPunishPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: kRouteLearningAlert,
                builder: (_, _) => const LearningAlertPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: kRoutePortal,
                builder: (_, _) => const PortalPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: kRouteActivities,
                builder: (_, _) => const ActivitiesPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: kRouteCalendar,
                builder: (_, _) => const CalendarPage(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: kRouteCourseDetail,
        builder: (_, state) => CourseDetailPage(
          openId: state.uri.queryParameters['openId'] ?? '',
          title: state.uri.queryParameters['title'] ?? '',
          code: state.uri.queryParameters['code'] ?? '',
          teacher: state.uri.queryParameters['teacher'] ?? '',
          className: state.uri.queryParameters['class'] ?? '',
        ),
      ),
      GoRoute(
        path: kRouteLayoutSettings,
        builder: (_, _) => const LayoutSettingsPage(),
      ),
    ],
  );
});

class NptuCampusApp extends ConsumerWidget {
  const NptuCampusApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp.router(
      title: 'NPTU+',
      debugShowCheckedModeBanner: false,
      // 日期選擇器等 Material 內建文字使用繁體中文（台灣）。
      locale: const Locale.fromSubtags(
        languageCode: 'zh',
        scriptCode: 'Hant',
        countryCode: 'TW',
      ),
      supportedLocales: const [
        Locale.fromSubtags(
          languageCode: 'zh',
          scriptCode: 'Hant',
          countryCode: 'TW',
        ),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: ref.watch(routerProvider),
      themeMode: themeMode,
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
    );
  }
}
