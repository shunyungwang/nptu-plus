import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nptu_campus/app/providers.dart';
import 'package:nptu_campus/app/student_data_providers.dart';
import 'package:nptu_campus/core/demo/demo_mode.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  ProviderContainer container() => ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );

  test('test/test 登入後使用本機資料，不呼叫校務系統', () async {
    final c = container();
    addTearDown(c.dispose);

    await c
        .read(authStatusProvider.notifier)
        .signIn(account: 'test', password: 'test');

    expect(c.read(authStatusProvider), AuthStatus.loggedIn);
    expect(c.read(demoModeProvider), isTrue);
    expect(c.read(currentAccountProvider), kDemoAccount);

    expect(await c.read(coursesProvider.future), isNotEmpty);
    expect(await c.read(profileProvider.future), isNotNull);
    expect((await c.read(gradesProvider(null).future)).rows, isNotEmpty);
    expect((await c.read(attendanceProvider(null).future)).records, isNotEmpty);
    expect(await c.read(announcementsProvider.future), isNotEmpty);

    final leave = await c.read(leavePageProvider.future);
    expect(leave.records, isNotEmpty);
  });

  test('test/test 為大學部（60 分）、test1/test1 為碩士班（70 分）測試帳號', () async {
    final bachelor = container();
    addTearDown(bachelor.dispose);
    await bachelor
        .read(authStatusProvider.notifier)
        .signIn(account: 'test', password: 'test');
    expect(bachelor.read(currentAccountProvider), 'test');
    final bachelorGrades = await bachelor.read(gradesProvider(null).future);
    expect(bachelorGrades.passingScores, everyElement(60));
    expect(
      bachelorGrades.rows.map((row) => row.last),
      containsAll(['59', '60']),
    );

    final master = container();
    addTearDown(master.dispose);
    await master
        .read(authStatusProvider.notifier)
        .signIn(account: 'test1', password: 'test1');
    expect(master.read(demoModeProvider), isTrue);
    expect(master.read(currentAccountProvider), 'test1');
    final masterGrades = await master.read(gradesProvider(null).future);
    expect(masterGrades.passingScores, everyElement(70));
    expect(masterGrades.rows.map((row) => row.last), containsAll(['69', '70']));
  });

  test('測試帳號的請假與課程查詢走本機資料', () async {
    final c = container();
    addTearDown(c.dispose);

    await c
        .read(authStatusProvider.notifier)
        .signIn(account: 'test', password: 'test');

    final leave = c.read(leaveDataApiProvider);
    final before = (await leave.load()).records.length;
    await leave.apply(
      date: DateTime(2026, 12, 1),
      lessons: const ['2', '3'],
      type: 'B',
      reason: '測試送單',
    );
    expect((await leave.load()).records.length, before + 1);

    final searchApi = c.read(courseSearchApiProvider);
    final result = await searchApi.search(
      name: '',
      teacher: '',
      semester: '115-1',
      department: '34',
    );
    expect(result.items, isNotEmpty);
    expect((await searchApi.detail(result.items.first.openId)), isNotEmpty);
    expect(
      await searchApi.syllabus(code: 'CSIE3101', name: '多媒體通訊'),
      isNotEmpty,
    );
  });

  test('登出測試帳號會關閉本機模式', () async {
    final c = container();
    addTearDown(c.dispose);

    await c
        .read(authStatusProvider.notifier)
        .signIn(account: 'test', password: 'test');
    await c.read(authStatusProvider.notifier).signOut();

    expect(c.read(authStatusProvider), AuthStatus.loggedOut);
    expect(c.read(demoModeProvider), isFalse);
    expect(c.read(currentAccountProvider), isNull);
  });
}
