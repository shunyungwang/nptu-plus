/// 個人紀錄（獎懲、學習預警）資料來源的共同介面。
///
/// 正式版由 RwdRecordApi 實作；測試模式由 DemoRecordApi 實作。
library;

import '../../domain/entities/student_record.dart';

abstract interface class RecordApi {
  /// 個人獎懲。
  Future<StudentRecordData> rewardPunish({String? semester});

  /// 學習預警。
  Future<StudentRecordData> learningAlert({String? semester});
}
