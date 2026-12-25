/// 測試帳號使用的學生資料來源（不發出任何網路請求）。
library;

import '../../domain/entities/attendance_overview.dart';
import '../../domain/entities/course_selection.dart';
import '../../domain/entities/semester_table.dart';
import '../../domain/entities/student_profile.dart';
import '../contracts/student_data_api.dart';
import 'demo_fixtures.dart';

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

class DemoStudentApi implements StudentDataApi {
  DemoStudentApi({this.isMaster = false});

  /// `true` 為碩士班測試帳號（`test1`）。
  final bool isMaster;

  @override
  Future<List<Map<String, String>>> announcements() async => kDemoAnnouncements;

  @override
  Future<List<Map<String, String>>> courses() async => _courseRows;

  @override
  Future<CourseSelectionData> courseSelection({
    String? semester,
    int? phase,
  }) async => CourseSelectionData(
    semesters: kDemoSemesters,
    selected: semester ?? kDemoSemesters.first.value,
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
      semesters: kDemoSemesters,
      selected: semester ?? kDemoSemesters.first.value,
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
        semesters: kDemoSemesters,
        selected: semester ?? kDemoSemesters.first.value,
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
