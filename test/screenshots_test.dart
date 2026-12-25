// 版面驗收用截圖：以 Light / Dark 兩主題渲染主要頁面。
//
// 產生方式：flutter test --update-goldens test/screenshots_test.dart
// 輸出：docs/screenshots/<page>_<light|dark>.png
//
// 這個 harness 同時是 overflow 檢查：任何 RenderFlex overflow 都會讓測試失敗。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/app/providers.dart';
import 'package:nptu_campus/app/student_data_providers.dart';
import 'package:nptu_campus/core/theme/app_dimensions.dart';
import 'package:nptu_campus/core/theme/app_theme.dart';
import 'package:nptu_campus/data/contracts/course_search_api.dart';
import 'package:nptu_campus/data/contracts/news_api.dart';
import 'package:nptu_campus/data/parsers/student_profile_parser.dart';
import 'package:nptu_campus/domain/entities/attendance_overview.dart';
import 'package:nptu_campus/domain/entities/course_search.dart';
import 'package:nptu_campus/domain/entities/course_selection.dart';
import 'package:nptu_campus/domain/entities/news.dart';
import 'package:nptu_campus/domain/entities/semester_table.dart';
import 'package:nptu_campus/domain/entities/student_record.dart';
import 'package:nptu_campus/features/announcements/announcements_page.dart';
import 'package:nptu_campus/features/attendance/attendance_page.dart';
import 'package:nptu_campus/features/auth/login_page.dart';
import 'package:nptu_campus/features/course_search/course_detail_page.dart';
import 'package:nptu_campus/features/course_search/course_search_page.dart';
import 'package:nptu_campus/features/course_selection/course_selection_page.dart';
import 'package:nptu_campus/features/dashboard/dashboard_page.dart';
import 'package:nptu_campus/features/grades/grades_page.dart';
import 'package:nptu_campus/features/layout/layout_catalog.dart';
import 'package:nptu_campus/features/layout/layout_settings_page.dart';
import 'package:nptu_campus/features/learning_alert/learning_alert_page.dart';
import 'package:nptu_campus/features/profile/profile_page.dart';
import 'package:nptu_campus/features/reward/reward_punish_page.dart';
import 'package:nptu_campus/features/settings/settings_page.dart';
import 'package:nptu_campus/features/shell/main_shell.dart';
import 'package:nptu_campus/features/timetable/timetable_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth.dart';

const _fontPath = r'C:\Windows\Fonts\kaiu.ttf';
const _screenshotDir = 'docs/screenshots';

late SharedPreferences _prefs;

/// 固定「今天」（2026-11-04，星期三），否則截圖會隨執行日期變動。
final _fixedNow = DateTime(2026, 11, 4, 9, 30);
final _today = _fixedNow.weekday;

final _profile = parseStudentProfile(
  File('test/fixtures/a0207s_profile.html').readAsStringSync(),
).profile;

final _courses = <Map<String, String>>[
  {
    'name': '專題討論（一）',
    'teacher': '陳志明',
    'room': '資訊館 302',
    'weekday': '$_today',
    'period': '05',
    'credits': '1',
    'class': '資工三甲',
  },
  {
    'name': '作業系統與實作',
    'teacher': '林美惠',
    'room': '資訊館 205',
    'weekday': '$_today',
    'period': '0607',
    'credits': '3',
    'class': '資工三甲',
  },
  {
    'name': '資料庫系統專題研究與實務應用',
    'teacher': '王建民',
    'room': '共同教學大樓 B1 電腦教室',
    'weekday': '${_today % 7 + 1}',
    'period': '02',
    'credits': '3',
    'class': '資工三甲',
  },
];

final _announcements = <Map<String, String>>[
  {
    'date': '2026/11/02',
    'title': '114 學年度第 1 學期期中教學意見調查開始填寫',
    'category': '教務',
    'unit': '教務處課務組',
  },
  {
    'date': '2026/10/30',
    'title': '圖書館自動化系統維護公告（11/5 22:00 至 11/6 06:00 暫停服務）',
    'category': '系統',
    'unit': '圖書資訊處',
  },
  {
    'date': '2026/10/28',
    'title': '學生宿舍 114 學年度第 2 學期續住申請',
    'category': '學務',
    'unit': '學務處生活輔導組',
  },
];

final _grades = SemesterTable(
  semesters: const [
    SemesterOption('1141', '114 學年度 第 1 學期'),
    SemesterOption('1132', '113 學年度 第 2 學期'),
  ],
  selected: '1141',
  headers: const ['科目名稱', '學分', '成績'],
  rows: const [
    ['專題討論（一）', '1', '90'],
    ['作業系統與實作', '3', '86'],
    ['資料庫系統', '3', '91'],
    ['計算機網路', '3', '78'],
    ['演算法', '3', '84'],
    ['通識：台灣社會變遷', '2', '88'],
  ],
);

ThemeData _themeFor(bool dark) {
  final base = dark ? buildDarkTheme() : buildLightTheme();
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'ShotFont'),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'ShotFont'),
  );
}

/// 用實際的 ShellScaffold 包住頁面，讓截圖看到真實的底部導覽列。
Widget _withShell(String pageId, Widget page) => ShellScaffold(
  body: page,
  items: destinationsForIds(kDefaultNavItems),
  selectedId: pageId,
  onSelected: (_) {},
);

/// 公告頁改為爬取公開網站；截圖測試以固定資料取代網路請求。
class _FakeNewsApi implements NewsApi {
  @override
  Future<NptuNewsPage> fetch({
    String categoryId = '1044',
    int page = 1,
  }) async => NptuNewsPage(
    items: [
      for (final item in _announcements)
        NptuNewsItem(
          category: item['category'] ?? '',
          date: item['date'] ?? '',
          title: item['title'] ?? '',
          unit: item['unit'] ?? '',
          url: 'https://www.nptu.edu.tw/',
        ),
    ],
    page: 1,
    totalPages: 1,
  );
}

/// 課程查詢／詳細資訊的固定資料（不連校務 API）。
class _FakeCourseApi with CourseSearchBase implements CourseSearchApi {
  static const _options = CourseSearchOptions(
    semesters: [
      SemesterOption('115-1', '115學年第1學期'),
      SemesterOption('114-2', '114學年第2學期'),
    ],
    selected: '115-1',
    schoolSystems: [SemesterOption('1', '日間學士班'), SemesterOption('2', '日間碩士班')],
    commonCourseTypes: [SemesterOption('ZZ001', '全校共選Ａ')],
    weeks: [SemesterOption('1', '星期一'), SemesterOption('3', '星期三')],
    lessons: [
      SemesterOption('2', '02'),
      SemesterOption('3', '03'),
      SemesterOption('4', '04'),
    ],
  );

  @override
  Future<CourseSearchOptions> options({String? semester}) async => _options;

  @override
  Future<List<SemesterOption>> departments(String semester) async => const [
    SemesterOption('46', '46:資訊工程學系'),
    SemesterOption('38', '38:財務金融學系'),
  ];

  @override
  Future<CourseSearchResult> search({
    String name = '',
    String teacher = '',
    required String semester,
    String? department,
    String? schoolSystem,
    String? commonCourseType,
    String? week,
    List<String> lessonIds = const [],
    List<String> categoryIds = const [],
    int pageIndex = 0,
  }) async => const CourseSearchResult(
    items: [
      CourseSearchItem(
        title: '(選)巨量資料分析[AI]',
        openId: '1151001107',
        time: '星期[4] - [020304]節',
        code: 'ATBZ036',
        teacher: '林秀怡',
        className: '財金碩',
        room: '一館南S1105(56人)',
        credits: '3/總共3',
        enrolled: '17/50',
      ),
      CourseSearchItem(
        title: '(必)作業系統',
        openId: '1151002045',
        time: '星期[3] - [050607]節',
        code: 'CSIE201',
        teacher: '王建民',
        className: '資工二A',
        room: '資訊館 205',
        credits: '3/總共3',
        enrolled: '48/60',
      ),
    ],
    pageIndex: 0,
    pageCount: 2,
  );

  @override
  Future<List<CourseDetailSection>> detail(String openId) async => const [
    CourseDetailSection(
      title: '課程資訊',
      content:
          '班級:財金碩\n學分:3\n授課時數:3\n選修別: 選\n科目名稱: 巨量資料分析\n'
          '科目英文名稱: Big Data Analytics\n任課教師: 林秀怡',
    ),
    CourseDetailSection(title: '教學目標', content: '培養巨量資料分析與金融科技實作能力。'),
  ];
}

StudentRecordData _fakeRecords(
  String semesterLabel,
  List<StudentRecordEntry> entries,
) => StudentRecordData(
  semesters: [
    const SemesterOption('115-1', '115學年第1學期'),
    const SemesterOption('115-2', '115學年第2學期'),
  ],
  selected: '115-1',
  entries: entries,
);

Widget _app(Widget page, {required bool dark}) => ProviderScope(
  overrides: [
    sharedPreferencesProvider.overrideWithValue(_prefs),
    authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
    newsApiProvider.overrideWithValue(_FakeNewsApi()),
    courseSearchApiProvider.overrideWithValue(_FakeCourseApi()),
    courseSelectionProvider.overrideWith((ref, query) async {
      return CourseSelectionData(
        semesters: const [
          SemesterOption('115-1', '115學年第1學期'),
          SemesterOption('115-2', '115學年第2學期'),
        ],
        selected: '115-1',
        phase: query.phase ?? 4,
        rows: const [
          {
            'name': '專題討論(一)',
            'teacher': '歐家和',
            'room': 'VAR教學研討室(55人)',
            'class': '資工碩',
            'courseNo': '1151000078',
            'weekday': '1',
            'period': '05',
            'credits': '1',
          },
          {
            'name': '專題討論(一)',
            'teacher': '歐家和',
            'room': 'VAR教學研討室(55人)',
            'class': '資工碩',
            'courseNo': '1151000078',
            'weekday': '1',
            'period': '06',
            'credits': '1',
          },
          {
            'name': '計算機結構',
            'teacher': '林秀怡',
            'room': '資訊館 205',
            'class': '資工碩',
            'courseNo': '1151000090',
            'weekday': '3',
            'period': '02',
            'credits': '3',
          },
        ],
      );
    }),
    rewardPunishProvider.overrideWith(
      (ref, semester) async => _fakeRecords('115學年第1學期', const [
        StudentRecordEntry(time: '115-09-15', content: '記小功一次：擔任班級幹部認真負責。'),
        StudentRecordEntry(time: '115-10-02', content: '記嘉獎二次：協助系上活動。'),
      ]),
    ),
    learningAlertProvider.overrideWith(
      (ref, semester) async => _fakeRecords('115學年第1學期', const [
        StudentRecordEntry(
          time: '115-10-20',
          content: '微積分（一）第一次期中考成績未達預警標準，請多加留意。',
        ),
        StudentRecordEntry(time: '115-11-05', content: '程式設計缺席時數偏高，建議與授課教師聯繫。'),
      ]),
    ),
    attendanceProvider.overrideWith(
      (ref, semester) async => const AttendanceOverview(
        semesters: [
          SemesterOption('115-1', '115學年第1學期'),
          SemesterOption('115-2', '115學年第2學期'),
        ],
        selected: '115-1',
        records: [
          AbsenceRecord(
            date: '115-10-30',
            lessons: '01,02,03,04,N,05,06,07,08,09',
            subject: '',
            teacher: '',
            submitter: '曾埛謹',
            reason: '參加IEEE第15屆全球消費電子大會(GCCE2026)，地點:日本神戶',
            type: '公假',
            statusCode: '1',
            status: '已核定',
            isAbsence: false,
            absenceLabel: '',
          ),
          AbsenceRecord(
            date: '115-10-29',
            lessons: '02,03,04',
            subject: '算術處理器設計與實作',
            teacher: '陳志明',
            submitter: '曾埛謹',
            reason: '參加IEEE第15屆全球消費電子大會(GCCE2026)',
            type: '公假',
            statusCode: '1',
            status: '已核定',
            isAbsence: false,
            absenceLabel: '',
          ),
          AbsenceRecord(
            date: '115-10-15',
            lessons: '05,06',
            subject: '多媒體通訊',
            teacher: '',
            submitter: '',
            reason: '',
            type: '',
            statusCode: null,
            status: '未核定',
            isAbsence: true,
            absenceLabel: '曠課',
          ),
        ],
        stats: [
          CourseAbsenceStat(
            subject: '專題討論(一)',
            totalHours: '36',
            absentHours: '0',
            leaveHours: '2',
            deduct: '',
          ),
          CourseAbsenceStat(
            subject: '多媒體通訊',
            totalHours: '54',
            absentHours: '2',
            leaveHours: '3',
            deduct: '',
          ),
        ],
      ),
    ),
    profileProvider.overrideWith((ref) async => _profile),
    coursesProvider.overrideWith((ref) async => _courses),
    announcementsProvider.overrideWith((ref) async => _announcements),
    gradesProvider.overrideWith((ref, semester) async => _grades),
  ],
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: _themeFor(dark),
    home: page,
  ),
);

Future<void> _registerFont(String family, String path) async {
  if (!File(path).existsSync()) return;
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

/// Flutter 測試環境預設字型不含 CJK，因此把系統中文字型也註冊成預設字族；
/// 否則截圖上的中文會變成方框。MaterialIcons 同樣需要手動載入。
Future<void> _loadFont() async {
  await _registerFont('ShotFont', _fontPath);
  await _registerFont('Roboto', _fontPath);
  final iconFont = _findMaterialIcons();
  if (iconFont != null) await _registerFont('MaterialIcons', iconFont);
}

/// 從 Flutter SDK 快取找出 MaterialIcons 字型檔。
String? _findMaterialIcons() {
  var dir = File(Platform.resolvedExecutable).parent;
  for (var depth = 0; depth < 8; depth++) {
    final candidate = File(
      '${dir.path}/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (candidate.existsSync()) return candidate.path;
    if (dir.parent.path == dir.path) break;
    dir = dir.parent;
  }
  return null;
}

Future<void> _capture(
  WidgetTester tester,
  String name,
  Widget page, {
  required bool dark,
  Future<void> Function(WidgetTester tester)? beforeShot,
}) async {
  // 每張截圖都重建整個 App，避免上一張留下的彈窗路由蓋到下一頁。
  await tester.pumpWidget(
    KeyedSubtree(
      key: ValueKey('$name-${dark ? 'dark' : 'light'}'),
      child: _app(page, dark: dark),
    ),
  );
  await tester.pumpAndSettle();
  // 校徽是 asset 圖片，測試環境要先解碼，否則截圖會是空的圓角框。
  await tester.runAsync(() async {
    await precacheImage(
      const AssetImage('assets/branding/nptu_emblem.png'),
      tester.element(find.byType(MaterialApp)),
    );
  });
  await tester.pumpAndSettle();
  if (beforeShot != null) {
    await beforeShot(tester);
    await tester.pumpAndSettle();
  }
  expect(tester.takeException(), isNull);
  // matchesGoldenFile 的相對路徑以 test/ 為基準，所以加 ../ 指向專案根目錄。
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile(
      '../$_screenshotDir/${name}_${dark ? 'dark' : 'light'}.png',
    ),
  );
}

void main() {
  setUpAll(() async {
    await _loadFont();
    SharedPreferences.setMockInitialValues({});
    _prefs = await SharedPreferences.getInstance();
    Directory(_screenshotDir).createSync(recursive: true);
  });

  for (final dark in [false, true]) {
    final label = dark ? 'dark' : 'light';

    testWidgets('$_screenshotDir 主要頁面（$label）', (tester) async {
      tester.view.physicalSize = const Size(824, 1830);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      expect(
        tester.view.physicalSize.width / tester.view.devicePixelRatio,
        closeTo(412, 0.1),
      );

      await _capture(tester, 'login', const LoginPage(), dark: dark);
      await _capture(
        tester,
        'dashboard',
        _withShell('home', DashboardPage(now: _fixedNow)),
        dark: dark,
      );
      await _capture(
        tester,
        'timetable',
        _withShell('timetable', TimetablePage(now: _fixedNow)),
        dark: dark,
      );
      await _capture(
        tester,
        'grades',
        _withShell('grades', const GradesPage()),
        dark: dark,
      );
      await _capture(
        tester,
        'attendance',
        _withShell('attendance', const AttendancePage()),
        dark: dark,
      );
      await _capture(
        tester,
        'attendance_stats',
        _withShell('attendance', const AttendancePage()),
        dark: dark,
        beforeShot: (tester) => tester.tap(find.text('課程缺曠統計')),
      );
      await _capture(
        tester,
        'announcements',
        _withShell('announcements', const AnnouncementsPage()),
        dark: dark,
      );
      await _capture(
        tester,
        'course_selection',
        _withShell('courseSelection', const CourseSelectionPage()),
        dark: dark,
      );
      await _capture(
        tester,
        'course_search',
        _withShell('courseSearch', const CourseSearchPage()),
        dark: dark,
      );
      await _capture(
        tester,
        'course_search_filter',
        _withShell('courseSearch', const CourseSearchPage()),
        dark: dark,
        beforeShot: (tester) => tester.tap(find.text('全部系所')),
      );
      await _capture(
        tester,
        'course_detail',
        const CourseDetailPage(openId: '1151001107', title: '(選)巨量資料分析[AI]'),
        dark: dark,
      );
      await _capture(
        tester,
        'profile',
        _withShell('profile', const ProfilePage()),
        dark: dark,
      );
      await _capture(
        tester,
        'settings',
        _withShell('settings', const SettingsPage()),
        dark: dark,
      );
      await _capture(
        tester,
        'layout_settings',
        const LayoutSettingsPage(),
        dark: dark,
      );
      await _capture(
        tester,
        'reward_punish',
        _withShell('rewardPunish', const RewardPunishPage()),
        dark: dark,
      );
      await _capture(
        tester,
        'learning_alert',
        _withShell('learningAlert', const LearningAlertPage()),
        dark: dark,
      );
    });
  }

  testWidgets('大字體（1.3x）不溢位', (tester) async {
    tester.view.physicalSize = const Size(824, 1830);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(_app(DashboardPage(now: _fixedNow), dark: false));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄螢幕（320dp）不溢位', (tester) async {
    tester.view.physicalSize = const Size(320 * 2, 640 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(TimetablePage(now: _fixedNow), dark: true));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(AppDimensions.pagePadding, 20);
  });
}
