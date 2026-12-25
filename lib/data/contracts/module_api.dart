/// 校務資訊系統通用模組頁 API 介面（data 層，正式版由 WebFormsModuleApi 實作）。
library;

import '../../domain/entities/module.dart';

abstract class ModuleApi {
  /// 載入指定模組頁並解析成原生表單／表格。
  Future<ModulePage> load(String url);

  /// 把目前值與按下的按鈕送回校方，回傳新頁面。
  Future<ModulePage> submit({
    required ModulePage page,
    required Map<String, String> values,
    ModuleAction? action,
    String? eventTarget,
    String? eventArgument,
  });
}
