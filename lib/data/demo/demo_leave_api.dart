/// 測試模式的請假 API：新增／取消都只改記憶體中的清單。
library;

import 'dart:typed_data';

import '../../domain/entities/leave.dart';
import '../../domain/entities/semester_table.dart';
import '../contracts/leave_api.dart';
import 'demo_fixtures.dart';

class DemoLeaveApi implements LeaveApi {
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
    semesters: kDemoSemesters,
    selected: semester ?? kDemoSemesters.first.value,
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
    Uint8List? attachment,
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
