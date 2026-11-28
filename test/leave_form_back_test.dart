import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/data/datasources/rwd_leave_api.dart';
import 'package:nptu_campus/features/leave/leave_application_page.dart';
import 'package:nptu_campus/features/student_data_providers.dart';

void main() {
  testWidgets('請假表單有未送出內容時，返回先詢問是否放棄', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          leavePageProvider.overrideWith(
            (ref) async => const RwdLeaveData(
              semesters: [],
              selected: '',
              types: [],
              records: [],
            ),
          ),
        ],
        child: const MaterialApp(home: LeaveApplicationPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, '家裡有事');
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('放棄未送出的請假內容？'), findsOneWidget);

    await tester.tap(find.text('繼續編輯'));
    await tester.pumpAndSettle();

    expect(find.text('放棄未送出的請假內容？'), findsNothing);
    expect(find.byType(LeaveApplicationPage), findsOneWidget);
  });

  testWidgets('請假表單沒有未送出內容時，返回不顯示提醒', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          leavePageProvider.overrideWith(
            (ref) async => const RwdLeaveData(
              semesters: [],
              selected: '',
              types: [],
              records: [],
            ),
          ),
        ],
        child: const MaterialApp(home: LeaveApplicationPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('放棄未送出的請假內容？'), findsNothing);
  });
}
