/// 全域資料 Provider：學生資料、請假、獎懲、公告、活動、行事曆與課程查詢。
///
/// 每個帳號相關 Provider 都 `watch` [sessionGenerationProvider] 與
/// [currentAccountProvider]：
/// - 換帳號時世代 +1 → 舊快取立刻作廢，不會把 A 的課表／成績留在畫面上。
/// - 舊帳號晚到的回應只會寫回已被丟棄的舊 Provider 實例，無法覆蓋新帳號資料。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/demo/demo_mode.dart';
import '../core/network/providers.dart';
import '../data/contracts/activity_api.dart';
import '../data/contracts/calendar_api.dart';
import '../data/contracts/course_search_api.dart';
import '../data/contracts/leave_api.dart';
import '../data/contracts/news_api.dart';
import '../data/contracts/record_api.dart';
import '../data/contracts/student_data_api.dart';
import '../data/datasources/nptu_activity_api.dart';
import '../data/datasources/nptu_calendar_api.dart';
import '../data/datasources/nptu_news_api.dart';
import '../data/datasources/rwd_leave_api.dart';
import '../data/datasources/rwd_record_api.dart';
import '../data/datasources/rwd_student_api.dart';
import '../data/datasources/webforms_course_search_api.dart';
import '../data/datasources/webforms_student_photo_api.dart';
import '../data/demo/demo_course_search_api.dart';
import '../data/demo/demo_leave_api.dart';
import '../data/demo/demo_record_api.dart';
import '../data/demo/demo_student_api.dart';
import '../domain/entities/course_search.dart';
import '../domain/entities/course_selection.dart';
import '../domain/entities/leave.dart';
import '../domain/entities/student_record.dart';
import 'providers.dart';

/// 學生照片（webap A0207S 的 `imgSTD_PIC`）。
///
/// 只有在校務入口已有 `.PaAuth` Session 時才載入成功；否則回傳 null，
/// 由 UI 顯示預設頭像。照片僅存在記憶體，換帳號時隨 Provider 作廢。
final _studentPhotoApiProvider = Provider<WebFormsStudentPhotoApi>(
  (ref) => WebFormsStudentPhotoApi(ref.watch(webFormsDioProvider)),
);

/// 學生資料 API（每個登入世代一個實例）。
final studentDataApiProvider = Provider<StudentDataApi>((ref) {
  _watchSession(ref);
  if (ref.watch(demoModeProvider)) {
    return DemoStudentApi(
      isMaster: isDemoMasterAccount(ref.watch(currentAccountProvider)),
    );
  }
  return RwdStudentApi(
    ref.watch(dioProvider),
    onSessionExpired: () =>
        ref.read(authStatusProvider.notifier).sessionExpired(),
    loadPhoto: ref.watch(_studentPhotoApiProvider).load,
  );
});

/// 請假 API（RWD）。
final leaveDataApiProvider = Provider<LeaveApi>((ref) {
  _watchSession(ref);
  if (ref.watch(demoModeProvider)) return DemoLeaveApi();
  return RwdLeaveApi(
    ref.watch(dioProvider),
    onSessionExpired: () =>
        ref.read(authStatusProvider.notifier).sessionExpired(),
  );
});

/// 個人紀錄 API（獎懲、學習預警）。
final recordDataApiProvider = Provider<RecordApi>((ref) {
  _watchSession(ref);
  if (ref.watch(demoModeProvider)) return DemoRecordApi();
  return RwdRecordApi(
    ref.watch(dioProvider),
    onSessionExpired: () =>
        ref.read(authStatusProvider.notifier).sessionExpired(),
  );
});

/// 個人獎懲（依學期）。
final rewardPunishProvider = FutureProvider.family<StudentRecordData, String?>((
  ref,
  semester,
) {
  _watchSession(ref);
  return ref.watch(recordDataApiProvider).rewardPunish(semester: semester);
});

/// 學習預警（依學期）。
final learningAlertProvider = FutureProvider.family<StudentRecordData, String?>(
  (ref, semester) {
    _watchSession(ref);
    return ref.watch(recordDataApiProvider).learningAlert(semester: semester);
  },
);

/// 學校公開公告（爬取公開網站，不需要校務 Session）。
final newsApiProvider = Provider<NewsApi>((ref) => NptuNewsApi());

/// 校內活動報名（公開列表，不需要校務 Session）。
final activityApiProvider = Provider<ActivityApi>((ref) => NptuActivityApi());

/// 課務組學年行事曆（公開頁面，不需要校務 Session）。
final calendarApiProvider = Provider<CalendarApi>((ref) => NptuCalendarApi());

final announcementsProvider = FutureProvider((ref) async {
  if (ref.watch(demoModeProvider)) {
    return ref.watch(studentDataApiProvider).announcements();
  }
  final page = await ref.watch(newsApiProvider).fetch();
  return page.items.map((item) => item.toMap()).toList();
});

final coursesProvider = FutureProvider((ref) {
  _watchSession(ref);
  return ref.watch(studentDataApiProvider).courses();
});

/// 選課查詢（學期 + 選課階段）。
final courseSelectionProvider =
    FutureProvider.family<
      CourseSelectionData,
      ({String? semester, int? phase})
    >((ref, query) {
      _watchSession(ref);
      return ref
          .watch(studentDataApiProvider)
          .courseSelection(semester: query.semester, phase: query.phase);
    });

final profileProvider = FutureProvider((ref) {
  _watchSession(ref);
  return ref.watch(studentDataApiProvider).profile();
});

final gradesProvider = FutureProvider.family((ref, String? semester) {
  _watchSession(ref);
  return ref.watch(studentDataApiProvider).grades(semester: semester);
});

/// 出缺勤：請假／曠課紀錄 + 課程缺曠統計。
final attendanceProvider = FutureProvider.family((ref, String? semester) {
  _watchSession(ref);
  return ref.watch(studentDataApiProvider).absenceOverview(semester: semester);
});

/// 請假頁資料（學期、假別、紀錄與可取消狀態）。
final leavePageProvider = FutureProvider<RwdLeaveData>((ref) {
  _watchSession(ref);
  return ref.watch(leaveDataApiProvider).load();
});

/// 課程查詢 API：校務行政系統「公開資訊」的 A0428S 各種課表查詢（訪客，不需登入）。
///
/// 訪客 Session 與學生帳號無關，所以不隨帳號切換重建，查詢結果也能沿用。
final courseSearchApiProvider = Provider<CourseSearchApi>((ref) {
  if (ref.watch(demoModeProvider)) return DemoCourseSearchApi();
  return WebFormsCourseSearchApi();
});

/// 課程詳細資訊（依 OPEN_ID）。
final courseDetailProvider =
    FutureProvider.family<List<CourseDetailSection>, String>((ref, openId) {
      return ref.watch(courseSearchApiProvider).detail(openId);
    });

/// 課表上某門課的課程大綱（以科目代碼到 A0428S 查詢）。
typedef CourseLookup = ({
  String code,
  String name,
  String teacher,
  String className,
});

final courseSyllabusProvider =
    FutureProvider.family<List<CourseDetailSection>, CourseLookup>((
      ref,
      lookup,
    ) {
      return ref
          .watch(courseSearchApiProvider)
          .syllabus(
            code: lookup.code,
            name: lookup.name,
            teacher: lookup.teacher,
            className: lookup.className,
          );
    });

/// 帳號相關快取的唯一失效條件：Session 世代或登入帳號改變。
void _watchSession(Ref ref) {
  ref.watch(sessionGenerationProvider);
  ref.watch(currentAccountProvider);
}
