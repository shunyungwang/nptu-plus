// 實際連線校務系統「公開資訊」A0428S 的唯讀測試（只查詢，不送出任何申請）。
// 預設略過；要執行時：flutter test test/live_course_search_test.dart --dart-define=LIVE=true
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/data/datasources/webforms_course_search_api.dart';

const bool _live = bool.fromEnvironment('LIVE');

void main() {
  test('訪客進入 A0428S、查詢、看兩筆課程大綱', () async {
    if (!_live) return markTestSkipped('未設定 --dart-define=LIVE=true');
    final api = WebFormsCourseSearchApi();

    final options = await api.options();
    expect(options.semesters, isNotEmpty);
    expect(options.selected, matches(RegExp(r'^\d+-\d$')));
    expect(options.semesters.first.label, contains('學年度'));
    expect(options.lessons.map((l) => l.label), containsAll(['M', '01', 'N']));
    expect(options.categories.map((c) => c.label), contains('AI課程'));

    final departments = await api.departments(options.selected);
    expect(departments.length, greaterThan(20));

    final result = await api.search(name: '資料', semester: options.selected);
    expect(result.items, isNotEmpty);
    final first = result.items.first;
    expect(first.openId, contains('btnSUBJ_CNAME'));
    expect(first.time, contains('星期'));
    expect(first.teacher, isNotEmpty);
    // ignore: avoid_print
    print(
      '查到 ${result.items.length} 筆；第一筆 ${first.title} ${first.time} '
      '${first.room} ${first.enrolled}',
    );

    final detail = await api.detail(first.openId);
    expect(detail.first.title, '課程資訊');
    expect(detail.first.content, contains('科目名稱'));
    final second = await api.detail(result.items[1].openId);
    expect(
      second.first.content,
      contains(result.items[1].title.replaceFirst(RegExp(r'^\(.\)'), '')),
    );
    // ignore: avoid_print
    print('大綱區塊：${detail.map((s) => s.title).join('、')}');

    final byDept = await api.search(
      semester: options.selected,
      department: departments.first.value,
      lessonIds: [options.lessons[2].value],
    );
    // ignore: avoid_print
    print('系所＋節次查到 ${byDept.items.length} 筆');

    await expectLater(
      api.search(semester: options.selected, week: '1'),
      throwsA(anything),
    );
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('課表的課程以科目代碼找到課程大綱', () async {
    if (!_live) return markTestSkipped('未設定 --dart-define=LIVE=true');
    final api = WebFormsCourseSearchApi();
    final courses = (jsonDecode(
      File('analysis/rwd_api/timetable.json').readAsStringSync(),
    ) as List).cast<Map>();
    final seen = <String>{};
    for (final c in courses) {
      final code = '${c['SUBJ_ID']}';
      if (!seen.add(code)) continue;
      final sections = await api.syllabus(
        code: code,
        name: '${c['SUBJ_CNAME']}',
        teacher: '${c['EMP_CNAMES']}',
        className: '${c['DIVS_CNAME']}',
      );
      final info = sections.first.content;
      // ignore: avoid_print
      print('$code ${c['SUBJ_CNAME']} -> ${info.split('\n').first}');
      expect(info, contains('${c['SUBJ_CNAME']}'));
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
