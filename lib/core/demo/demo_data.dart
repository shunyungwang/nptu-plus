/// 測試模式的假資料（完全在本機，與校務系統無關）。
library;

import 'package:dio/dio.dart';

import '../../data/datasources/rwd_course_search_api.dart';
import '../../data/datasources/rwd_leave_api.dart';
import '../../data/datasources/rwd_record_api.dart';
import '../../data/datasources/student_data_api.dart';
import '../../domain/entities/attendance_overview.dart';
import '../../domain/entities/course_selection.dart';
import '../../domain/entities/semester_table.dart';
import '../../domain/entities/student_profile.dart';

const List<SemesterOption> _semesters = [
  SemesterOption('115-1', '115學年第1學期'),
  SemesterOption('114-2', '114學年第2學期'),
  SemesterOption('114-1', '114學年第1學期'),
];

/// 課表／選課共用的示範課程（每個節次一列）。
const List<Map<String, String>> _courseRows = [
  {
    'name': '專題討論(一)',
    'code': 'BFBZ001',
    'teacher': '歐家和',
    'room': 'VAR教學研討室',
    'class': '資工碩一',
    'courseNo': '1151000078',
    'weekday': '1',
    'period': '05',
    'credits': '1',
  },
  {
    'name': '專題討論(一)',
    'code': 'BFBZ001',
    'teacher': '歐家和',
    'room': 'VAR教學研討室',
    'class': '資工碩一',
    'courseNo': '1151000078',
    'weekday': '1',
    'period': '06',
    'credits': '1',
  },
  {
    'name': '多媒體通訊',
    'code': 'CSIE3101',
    'teacher': '陳志明',
    'room': '資訊館 302',
    'class': '資工三A',
    'courseNo': '1151000090',
    'weekday': '2',
    'period': '02',
    'credits': '3',
  },
  {
    'name': '多媒體通訊',
    'code': 'CSIE3101',
    'teacher': '陳志明',
    'room': '資訊館 302',
    'class': '資工三A',
    'courseNo': '1151000090',
    'weekday': '2',
    'period': '03',
    'credits': '3',
  },
  {
    'name': '多媒體通訊',
    'code': 'CSIE3101',
    'teacher': '陳志明',
    'room': '資訊館 302',
    'class': '資工三A',
    'courseNo': '1151000090',
    'weekday': '2',
    'period': '04',
    'credits': '3',
  },
  {
    'name': '行動計算',
    'code': 'CSIE3205',
    'teacher': '林美惠',
    'room': '資訊館 205',
    'class': '資工三A',
    'courseNo': '1151000102',
    'weekday': '3',
    'period': '05',
    'credits': '3',
  },
  {
    'name': '行動計算',
    'code': 'CSIE3205',
    'teacher': '林美惠',
    'room': '資訊館 205',
    'class': '資工三A',
    'courseNo': '1151000102',
    'weekday': '3',
    'period': '06',
    'credits': '3',
  },
  {
    'name': '行動計算',
    'code': 'CSIE3205',
    'teacher': '林美惠',
    'room': '資訊館 205',
    'class': '資工三A',
    'courseNo': '1151000102',
    'weekday': '3',
    'period': '07',
    'credits': '3',
  },
  {
    'name': '算術處理器設計與實作',
    'code': 'CSIE3301',
    'teacher': '王建民',
    'room': '資訊館 401',
    'class': '資工三A',
    'courseNo': '1151000115',
    'weekday': '4',
    'period': '02',
    'credits': '3',
  },
  {
    'name': '算術處理器設計與實作',
    'code': 'CSIE3301',
    'teacher': '王建民',
    'room': '資訊館 401',
    'class': '資工三A',
    'courseNo': '1151000115',
    'weekday': '4',
    'period': '03',
    'credits': '3',
  },
  {
    'name': '算術處理器設計與實作',
    'code': 'CSIE3301',
    'teacher': '王建民',
    'room': '資訊館 401',
    'class': '資工三A',
    'courseNo': '1151000115',
    'weekday': '4',
    'period': '04',
    'credits': '3',
  },
  {
    'name': '書報討論',
    'code': 'CSIE4001',
    'teacher': '張雅婷',
    'room': '綜合大樓 201',
    'class': '資工四A',
    'courseNo': '1151000128',
    'weekday': '5',
    'period': '07',
    'credits': '1',
  },
];

const List<Map<String, String>> demoAnnouncements = [
  {
    'title': '114 學年度第 1 學期期中考教學意見調查開始填寫',
    'date': '2026/11/02',
    'unit': '教務處課務組',
    'link': '',
  },
  {
    'title': '【測試資料】圖書館期末延長開放時間公告',
    'date': '2026/11/18',
    'unit': '圖書館',
    'link': '',
  },
  {
    'title': '【測試資料】校園網路維護通知（12/06 上午）',
    'date': '2026/11/20',
    'unit': '電子計算機中心',
    'link': '',
  },
];

/// 測試帳號 `test`（大學部）的成績：包含 59 分（紅）與 60 分（藍）邊界。
const List<List<String>> _bachelorGradeRows = [
  ['多媒體通訊', '專業', '選', '3', '88'],
  ['行動計算', '專業', '選', '3', '60'],
  ['算術處理器設計與實作', '專業', '選', '3', '76'],
  ['專題討論(一)', '專業', '必', '1', '59'],
];

/// 測試帳號 `test1`（碩士班）的成績：包含 69 分（紅）與 70 分（藍）邊界。
const List<List<String>> _masterGradeRows = [
  ['多媒體通訊', '專業', '選', '3', '75'],
  ['行動計算', '專業', '選', '3', '70'],
  ['算術處理器設計與實作', '專業', '選', '3', '92'],
  ['專題討論(一)', '專業', '必', '1', '69'],
];

/// 測試帳號使用的學生資料來源（不發出任何網路請求）。
class DemoStudentApi implements StudentDataApi {
  DemoStudentApi({this.isMaster = false});

  /// `true` 為碩士班測試帳號（`test1`）。
  final bool isMaster;

  @override
  Future<List<Map<String, String>>> announcements() async => demoAnnouncements;

  @override
  Future<List<Map<String, String>>> courses() async => _courseRows;

  @override
  Future<CourseSelectionData> courseSelection({
    String? semester,
    int? phase,
  }) async => CourseSelectionData(
    semesters: _semesters,
    selected: semester ?? _semesters.first.value,
    phase: phase ?? 4,
    rows: _courseRows,
  );

  @override
  Future<StudentProfile> profile() async => const StudentProfile(
    name: '測試同學',
    englishName: 'Test Student',
    studentId: 'TEST001',
    academicYear: '115',
    academicTerm: '1',
    gender: '1.男',
    status: '1.在學',
    studentType: '01.一般生',
    feeType: '2.自費',
    admissionDate: '1150901',
    birthDate: '0920214',
    nationality: '中華民國',
    email: 'test001@mail.nptu.edu.tw',
    currentAddress: '屏東縣屏東市民生路 4-18 號',
    currentPhone: '08-7663800',
    mobile: '0900-000-000',
    emergencyName: '測試家長',
    emergencyPhone: '0900-111-222',
    dormRoom: '學生宿舍 A 棟 302',
  );

  @override
  Future<SemesterTable> grades({String? semester}) async {
    final rows = isMaster ? _masterGradeRows : _bachelorGradeRows;
    final passingScore = isMaster ? 70 : 60;
    return SemesterTable(
      semesters: _semesters,
      selected: semester ?? _semesters.first.value,
      headers: const ['科目', '課程名稱', '必選修', '學分', '成績'],
      summary: isMaster
          ? '學業平均：76.50  已取得累計學分：24    操行成績：88'
          : '學業平均：84.50  已取得累計學分：18    操行成績：86',
      rows: rows,
      passingScores: [for (var i = 0; i < rows.length; i++) passingScore],
    );
  }

  @override
  Future<AttendanceOverview> absenceOverview({String? semester}) async =>
      AttendanceOverview(
        semesters: _semesters,
        selected: semester ?? _semesters.first.value,
        records: const [
          AbsenceRecord(
            date: '115-10-30',
            lessons: '01,02,03,04,N',
            subject: '',
            teacher: '',
            submitter: '測試同學',
            reason: '參加 GCCE2026 國際研討會（測試資料）',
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
            teacher: '王建民',
            submitter: '測試同學',
            reason: '參加 GCCE2026 國際研討會（測試資料）',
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
            teacher: '陳志明',
            submitter: '',
            reason: '',
            type: '',
            statusCode: null,
            status: '未核定',
            isAbsence: true,
            absenceLabel: '曠課',
          ),
          AbsenceRecord(
            date: '115-09-24',
            lessons: '05,06,07',
            subject: '行動計算',
            teacher: '林美惠',
            submitter: '測試同學',
            reason: '病假（測試資料）',
            type: '病假',
            statusCode: '4',
            status: '不通過',
            isAbsence: false,
            absenceLabel: '',
          ),
        ],
        stats: const [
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
          CourseAbsenceStat(
            subject: '行動計算',
            totalHours: '54',
            absentHours: '0',
            leaveHours: '3',
            deduct: '',
          ),
          CourseAbsenceStat(
            subject: '算術處理器設計與實作',
            totalHours: '54',
            absentHours: '0',
            leaveHours: '3',
            deduct: '預警',
          ),
        ],
      );
}

/// 測試模式的請假 API：新增／取消都只改記憶體中的清單。
class DemoLeaveApi extends RwdLeaveApi {
  DemoLeaveApi() : super(Dio());

  final List<RwdLeaveRecord> _records = [
    RwdLeaveRecord(
      excuseId: 'F',
      dateValue: '1151029',
      dateLabel: '115-10-29',
      lessons: '02,03,04',
      lessonsLabel: '02、03、04',
      type: '公假',
      reason: '參加 GCCE2026 國際研討會（測試資料）',
      status: '已核定',
      cancellable: true,
      revokeDate: '20261029',
      filePk: '',
    ),
  ];

  @override
  Future<RwdLeaveData> load({String? semester}) async => RwdLeaveData(
    semesters: _semesters,
    selected: semester ?? _semesters.first.value,
    types: const [
      SemesterOption('B', '事假'),
      SemesterOption('C', '病假'),
      SemesterOption('I', '產假'),
      SemesterOption('J', '生理假'),
      SemesterOption('L', '疫苗假'),
    ],
    records: List<RwdLeaveRecord>.unmodifiable(_records),
  );

  @override
  Future<void> apply({
    required DateTime date,
    required List<String> lessons,
    required String type,
    required String reason,
    dynamic attachment,
    String? attachmentName,
  }) async {
    final roc =
        '${date.year - 1911}'
        '${date.month.toString().padLeft(2, '0')}'
        '${date.day.toString().padLeft(2, '0')}';
    _records.insert(
      0,
      RwdLeaveRecord(
        excuseId: 'T',
        dateValue: roc,
        dateLabel:
            '${date.year - 1911}-${date.month.toString().padLeft(2, '0')}-'
            '${date.day.toString().padLeft(2, '0')}',
        lessons: lessons.join(','),
        lessonsLabel: lessons.join('、'),
        type: type,
        reason: reason,
        status: '未核定',
        cancellable: true,
        revokeDate:
            '${date.year}${date.month.toString().padLeft(2, '0')}'
            '${date.day.toString().padLeft(2, '0')}',
        filePk: '',
      ),
    );
  }

  @override
  Future<void> revoke(RwdLeaveRecord record) async {
    _records.removeWhere((item) => item.dateValue == record.dateValue);
  }
}

/// 測試模式的獎懲／預警資料。
class DemoRecordApi extends RwdRecordApi {
  DemoRecordApi() : super(Dio());

  @override
  Future<StudentRecordData> rewardPunish({String? semester}) async =>
      StudentRecordData(
        semesters: _semesters,
        selected: semester ?? _semesters.first.value,
        entries: const [
          StudentRecordEntry(
            time: '115-09-15',
            content: '記小功一次：擔任班級幹部認真負責（測試資料）。',
          ),
          StudentRecordEntry(time: '115-10-02', content: '記嘉獎二次：協助系上活動（測試資料）。'),
        ],
      );

  @override
  Future<StudentRecordData> learningAlert({String? semester}) async =>
      StudentRecordData(
        semesters: _semesters,
        selected: semester ?? _semesters.first.value,
        entries: const [
          StudentRecordEntry(
            time: '115-10-20',
            content: '微積分（一）第一次期中考成績未達預警標準（測試資料）。',
          ),
          StudentRecordEntry(
            time: '115-11-05',
            content: '程式設計缺席時數偏高，建議與授課教師聯繫（測試資料）。',
          ),
        ],
      );
}

/// 測試模式的課程查詢：從固定的示範課表篩選。
class DemoCourseSearchApi extends RwdCourseSearchApi {
  DemoCourseSearchApi() : super(Dio());

  static const CourseSearchOptions _options = CourseSearchOptions(
    semesters: _semesters,
    selected: '115-1',
    schoolSystems: [SemesterOption('1', '日間學士班'), SemesterOption('2', '日間碩士班')],
    commonCourseTypes: [SemesterOption('ZZ001', '全校共選Ａ')],
    weeks: [
      SemesterOption('1', '星期一'),
      SemesterOption('2', '星期二'),
      SemesterOption('3', '星期三'),
      SemesterOption('4', '星期四'),
      SemesterOption('5', '星期五'),
    ],
    lessons: [
      SemesterOption('2', '02'),
      SemesterOption('3', '03'),
      SemesterOption('4', '04'),
      SemesterOption('5', '05'),
      SemesterOption('6', '06'),
      SemesterOption('7', '07'),
    ],
  );

  static const List<SemesterOption> _departments = [
    SemesterOption('34', '34:電腦科學與人工智慧學系'),
    SemesterOption('38', '38:財務金融學系'),
    SemesterOption('10', '10:幼兒教育學系'),
  ];

  @override
  Future<CourseSearchOptions> options({String? semester}) async => _options;

  @override
  Future<List<SemesterOption>> departments(String semester) async =>
      _departments;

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
  }) async {
    final all = <CourseSearchItem>[
      const CourseSearchItem(
        title: '(選)多媒體通訊',
        openId: '1151000090',
        time: '星期[2] - [020304]節',
        code: 'CSIE3101',
        teacher: '陳志明',
        className: '資工三A',
        room: '資訊館 302(50人)',
        credits: '3/總共3',
        enrolled: '42/50',
      ),
      const CourseSearchItem(
        title: '(選)行動計算',
        openId: '1151000102',
        time: '星期[3] - [050607]節',
        code: 'CSIE3205',
        teacher: '林美惠',
        className: '資工三A',
        room: '資訊館 205(45人)',
        credits: '3/總共3',
        enrolled: '38/45',
      ),
      const CourseSearchItem(
        title: '(必)算術處理器設計與實作',
        openId: '1151000115',
        time: '星期[4] - [020304]節',
        code: 'CSIE3301',
        teacher: '王建民',
        className: '資工三A',
        room: '資訊館 401(40人)',
        credits: '3/總共3',
        enrolled: '35/40',
      ),
      const CourseSearchItem(
        title: '(選)巨量資料分析[AI]',
        openId: '1151001107',
        time: '星期[4] - [020304]節',
        code: 'ATBZ036',
        teacher: '林秀怡',
        className: '財金碩',
        room: '一館南 S1105(56人)',
        credits: '3/總共3',
        enrolled: '17/50',
      ),
      const CourseSearchItem(
        title: '(必)幼兒發展',
        openId: '1151002201',
        time: '星期[1] - [0506]節',
        code: 'ECE2101',
        teacher: '劉豫鳳',
        className: '幼教系一A',
        room: '五育樓 308(49人)',
        credits: '2/總共2',
        enrolled: '44/49',
      ),
      const CourseSearchItem(
        title: '(選)專題討論(一)',
        openId: '1151000078',
        time: '星期[1] - [0506]節',
        code: 'BFBZ001',
        teacher: '歐家和',
        className: '資工碩一',
        room: 'VAR 教學研討室(55人)',
        credits: '1/總共1',
        enrolled: '12/55',
      ),
    ];
    final filtered = all.where((item) {
      if (name.isNotEmpty && !item.title.contains(name)) return false;
      if (teacher.isNotEmpty && !item.teacher.contains(teacher)) {
        return false;
      }
      if (department != null) {
        // 示範資料只有資工、財金、幼教三個系所。
        final match = switch (department) {
          '34' => item.code.startsWith('CSIE') || item.code == 'BFBZ001',
          '38' => item.code.startsWith('ATBZ'),
          '10' => item.code.startsWith('ECE'),
          _ => true,
        };
        if (!match) return false;
      }
      if (schoolSystem != null) {
        final master =
            item.className.contains('碩') || item.className.contains('博');
        if (schoolSystem == '2' && !master) return false;
        if (schoolSystem == '1' && master) return false;
      }
      if (week != null && !item.time.contains('[$week]')) return false;
      if (lessonIds.isNotEmpty &&
          !lessonIds.any((id) => item.time.contains(id))) {
        return false;
      }
      return true;
    }).toList();

    const pageSize = 4;
    final start = pageIndex * pageSize;
    final page = start >= filtered.length
        ? const <CourseSearchItem>[]
        : filtered.sublist(start, (start + pageSize).clamp(0, filtered.length));
    return CourseSearchResult(
      items: page,
      pageIndex: pageIndex,
      pageCount: (filtered.length / pageSize).ceil(),
    );
  }

  @override
  Future<List<CourseDetailSection>> detail(String openId) async => const [
    CourseDetailSection(
      title: '課程資訊',
      content:
          '班級:資工三A\n學分:3\n授課時數:3\n選修別: 選\n科目名稱: 多媒體通訊\n'
          '科目英文名稱: Multimedia Communications\n任課教師: 陳志明',
    ),
    CourseDetailSection(
      title: '教學目標',
      content: '（測試資料）認識多媒體訊號壓縮、串流與網路傳輸的基本原理。',
    ),
    CourseDetailSection(
      title: '每週課程內容',
      content: '第 1 週 課程說明\n第 2 週 影像壓縮\n第 3 週 音訊壓縮\n第 4 週 串流協定',
    ),
  ];
}
