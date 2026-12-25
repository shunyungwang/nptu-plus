/// 校內活動報名 API 介面（data 層，正式版由 NptuActivityApi 實作）。
library;

import '../../domain/entities/activity.dart';

abstract class ActivityApi {
  /// 取得目前活動列表。
  Future<List<NptuActivity>> fetch();
}
