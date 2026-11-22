// 課程欄位格式：以 A0515S 實抓值（授課教師含校內代碼、學分兩位小數、
// 節次與星期帶方括號）驗證畫面不會露出原始代碼。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/core/theme/app_theme.dart';
import 'package:nptu_campus/core/utils/course_format.dart';
import 'package:nptu_campus/domain/entities/course_selection.dart';
import 'package:nptu_campus/domain/entities/semester_table.dart';
import 'package:nptu_campus/features/course_selection/course_selection_page.dart';
import 'package:nptu_campus/features/student_data_providers.dart';

void main() {
  test('授課教師去掉校內代碼', () {
    expect(cleanTeacherName('王隆仁(227001)'), '王隆仁');
    expect(cleanTeacherName('吳國銓(300598)'), '吳國銓');
    expect(cleanTeacherName('王大明(123456)、李四(234567)'), '王大明、李四');
    expect(cleanTeacherName(' 王隆仁 (227001) '), '王隆仁');
    expect(cleanTeacherName('兼任講師'), '兼任講師');
    expect(cleanTeacherName(''), '');
  });

  test('學分格式', () {
    expect(formatCredits('3.00'), '3');
    expect(formatCredits('1.00'), '1');
    expect(formatCredits('0.50'), '0.5');
    expect(formatCredits('1.50'), '1.5');
    expect(formatCredits('3'), '3');
    expect(formatCredits(''), '');
    expect(formatCredits('不計'), '不計');
  });

  testWidgets('選課頁顯示區間節次，且不露出原始代碼', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          courseSelectionProvider.overrideWith(
            (ref, query) async => CourseSelectionData(
              semesters: const [SemesterOption('115-1', '115學年第1學期')],
              selected: '115-1',
              phase: query.phase ?? 4,
              rows: const [
                {
                  'name': '生物資訊學導論',
                  'teacher': '吳國銓(300598)',
                  'room': '一館北NB105階梯(60人)',
                  'weekday': '[3]',
                  'period': '[020304]',
                  'credits': '3.00',
                },
              ],
            ),
          ),
        ],
        child: MaterialApp(
          theme: buildLightTheme(),
          home: const CourseSelectionPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('週三 2–4 節'), findsOneWidget);
    expect(find.textContaining('020304'), findsNothing);
    expect(find.textContaining('300598'), findsNothing);
    expect(find.text('3'), findsOneWidget);
  });
}
