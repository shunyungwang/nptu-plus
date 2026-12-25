import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/data/contracts/course_search_api.dart';
import 'package:nptu_campus/domain/entities/course_search.dart';

CourseSearchItem _item(String title, String code, String teacher, String cls) =>
    CourseSearchItem(
      title: title,
      openId: 'id-$code-$teacher-$cls',
      time: '',
      code: code,
      teacher: teacher,
      className: cls,
      room: '',
      credits: '',
      enrolled: '',
    );

void main() {
  final items = [
    _item('(選)專題討論(一)', 'BFBZ001', '歐家和(300100)', '資工碩'),
    _item('(選)專題討論(一)', 'XXA0001', '王大明(100000)', '財金碩'),
    _item('(必)微積分', 'MA0001', '李老師(1)', '資工一甲'),
    _item('(必)微積分', 'MA0001', '陳老師(2)', '資工一乙'),
  ];

  test('依科目代碼挑出課程', () {
    expect(
      pickCourse(items, code: 'bfbz001', name: '專題討論(一)')?.className,
      '資工碩',
    );
  });

  test('同代碼多班時比教師與班級', () {
    expect(
      pickCourse(items, code: 'MA0001', name: '微積分', teacher: '陳老師')?.className,
      '資工一乙',
    );
    expect(
      pickCourse(
        items,
        code: 'MA0001',
        name: '微積分',
        className: '資工一甲',
      )?.teacher,
      '李老師(1)',
    );
  });

  test('沒有代碼時比對科目名稱，找不到回傳 null', () {
    expect(pickCourse(items, code: '', name: '微積分'), isNotNull);
    expect(pickCourse(items, code: 'NOPE', name: '不存在'), isNull);
  });
}
