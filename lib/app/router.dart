/// 全站路由路徑常數。
///
/// 實際的 GoRouter 設定在 `app.dart`（`routerProvider`）——那裡同時處理
/// 登入導向與 StatefulShellRoute 分支。這裡只集中路徑字串，避免各頁面
/// 自己硬寫路徑而產生第二套導覽設定。
library;

const String kRouteLogin = '/login';
const String kRouteDashboard = '/dashboard';
const String kRouteTimetable = '/timetable';
const String kRouteGrades = '/grades';
const String kRouteAnnouncements = '/announcements';
const String kRouteMore = '/more';
const String kRouteCourseSelection = '/course-selection';
const String kRouteCourseSearch = '/course-search';
const String kRouteCourseDetail = '/course-detail';
const String kRouteAttendance = '/attendance';
const String kRouteLeaveApplication = '/leave-application';
const String kRouteProfile = '/profile';
const String kRouteSettings = '/settings';
const String kRouteLayoutSettings = '/layout-settings';
const String kRouteRewardPunish = '/reward-punish';
const String kRouteLearningAlert = '/learning-alert';
const String kRoutePortal = '/portal';
const String kRouteActivities = '/activities';
const String kRouteCalendar = '/calendar';
