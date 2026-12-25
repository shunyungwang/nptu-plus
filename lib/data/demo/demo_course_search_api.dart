/// 測試模式的課程查詢：從固定的示範課表篩選。
library;

import '../../domain/entities/course_search.dart';
import '../../domain/entities/semester_table.dart';
import '../contracts/course_search_api.dart';
import 'demo_fixtures.dart';

class DemoCourseSearchApi with CourseSearchBase implements CourseSearchApi {
  static const CourseSearchOptions _options = CourseSearchOptions(
    semesters: kDemoSemesters,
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
