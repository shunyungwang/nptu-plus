import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/app/navigation_history.dart';

void main() {
  test('只記錄分頁根頁面，push 頁面不進歷史', () {
    final stack = BranchBackStack()
      ..record('/dashboard')
      ..record('/course-detail')
      ..record('/grades')
      ..record('/layout-settings');

    expect(stack.entries, ['/dashboard', '/grades']);
    expect(stack.current, '/grades');
  });

  test('連續重複的分頁不重複記錄', () {
    final stack = BranchBackStack()
      ..record('/dashboard')
      ..record('/dashboard')
      ..record('/more')
      ..record('/more');

    expect(stack.entries, ['/dashboard', '/more']);
  });

  test('重新造訪分頁會保留順序（首頁→成績→首頁）', () {
    final stack = BranchBackStack()
      ..record('/dashboard')
      ..record('/grades')
      ..record('/dashboard');

    expect(stack.entries, ['/dashboard', '/grades', '/dashboard']);
  });

  test('previous 依實際造訪順序回上一個分頁', () {
    final stack = BranchBackStack()
      ..record('/dashboard')
      ..record('/more')
      ..record('/attendance');

    expect(stack.previous('/attendance'), '/more');
    // previous 會一併取出上一個分頁；實際 go 回該分頁時會重新記錄。
    expect(stack.entries, ['/dashboard']);
  });

  test('previous 在沒有上一頁時回傳 null', () {
    final stack = BranchBackStack()..record('/dashboard');

    expect(stack.previous('/dashboard'), isNull);
    expect(stack.entries, isEmpty);
  });

  test('空路徑與非分頁路徑不記錄', () {
    final stack = BranchBackStack()
      ..record('')
      ..record('/login')
      ..record('/course-detail');

    expect(stack.entries, isEmpty);
  });

  test('clear 清空歷史（登出用）', () {
    final stack = BranchBackStack()
      ..record('/dashboard')
      ..record('/grades')
      ..clear();

    expect(stack.entries, isEmpty);
    expect(stack.previous('/grades'), isNull);
  });

  test('歷史長度有上限，避免無限成長', () {
    final stack = BranchBackStack(maxEntries: 3)
      ..record('/dashboard')
      ..record('/grades')
      ..record('/more')
      ..record('/attendance')
      ..record('/course-search');

    expect(stack.entries, ['/more', '/attendance', '/course-search']);
  });
}
