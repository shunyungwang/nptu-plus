/// 請假資料來源的共同介面。
///
/// 正式版由 RwdLeaveApi 實作；測試模式由 DemoLeaveApi 實作。
library;

import 'dart:typed_data';

import '../../domain/entities/leave.dart';

abstract interface class LeaveApi {
  Future<RwdLeaveData> load({String? semester});

  Future<void> apply({
    required DateTime date,
    required List<String> lessons,
    required String type,
    required String reason,
    Uint8List? attachment,
    String? attachmentName,
  });

  Future<void> revoke(RwdLeaveRecord record);
}
