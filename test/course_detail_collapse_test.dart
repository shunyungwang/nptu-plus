import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/data/datasources/rwd_course_search_api.dart';
import 'package:nptu_campus/features/course_search/course_detail_page.dart';
import 'package:nptu_campus/features/student_data_providers.dart';

void main() {
  testWidgets('課程資訊預設展開，其他欄位預設收折且可展開', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          courseDetailProvider.overrideWith(
            (ref, openId) async => const [
              CourseDetailSection(title: '課程資訊', content: '學分: 3\n教師: 王小明'),
              CourseDetailSection(title: '教學目標', content: '培養分析能力'),
            ],
          ),
        ],
        child: const MaterialApp(home: CourseDetailPage(openId: 'x')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('學分'), findsOneWidget);
    expect(find.text('教學目標'), findsOneWidget);
    expect(find.text('培養分析能力'), findsNothing);

    await tester.tap(find.text('教學目標'));
    await tester.pumpAndSettle();

    expect(find.text('培養分析能力'), findsOneWidget);
  });
}
