/// 校務資訊系統通用模組頁的資料型別。
library;

class ModuleOption {
  const ModuleOption(this.value, this.label);

  final String value;
  final String label;
}

/// 一個可編輯欄位。
class ModuleControl {
  const ModuleControl({
    required this.name,
    required this.label,
    required this.type,
    required this.value,
    this.options = const [],
    this.required = false,
    this.readOnly = false,
    this.disabled = false,
    this.checked = false,
    this.postbackTarget,
    this.eventArgument = '',
    this.inGrid = false,
  });

  final String name;
  final String label;

  /// `text`／`password`／`select`／`checkbox`／`radio`／`textarea`／`date`…
  final String type;
  final String value;
  final List<ModuleOption> options;
  final bool required;
  final bool readOnly;
  final bool disabled;
  final bool checked;

  /// 下拉選單自帶 AutoPostBack 時，變更後要送出的 `__EVENTTARGET`。
  final String? postbackTarget;
  final String eventArgument;

  /// 位於資料表格內（例如勾選要刪除的那一列）。
  final bool inGrid;

  bool get isSelect => type == 'select';
  bool get isRadio => type == 'radio';
  bool get isCheckbox => type == 'checkbox' || type == 'radio';
  bool get isTextArea => type == 'textarea';
  bool get isPassword => type == 'password';
}

/// 頁面上的動作按鈕（送出、查詢、新增…）。
class ModuleAction {
  const ModuleAction({
    required this.label,
    required this.name,
    required this.value,
    this.eventTarget,
    this.eventArgument = '',
    this.imageButton = false,
    this.isReport = false,
  });

  final String label;
  final String name;
  final String value;
  final String? eventTarget;
  final String eventArgument;
  final bool imageButton;

  /// 列印／匯出報表：送出後校方回傳報表下載連結（[ModulePage.reportUrl]）。
  final bool isReport;
}

/// 資料表格（成績、缺曠、獎懲…）。
class ModuleTable {
  const ModuleTable({
    required this.headers,
    required this.rows,
    this.rowActions = const [],
    this.isSchedule = false,
  });

  final List<String> headers;
  final List<List<String>> rows;

  /// 每一列自己的動作（修改、刪除、明細…），索引與 [rows] 對齊。
  final List<List<ModuleAction>> rowActions;

  /// 課表格狀資料（節次 × 星期），列不是一筆紀錄。
  final bool isSchedule;

  bool get isEmpty => rows.isEmpty;

  List<ModuleAction> actionsAt(int index) =>
      index < rowActions.length ? rowActions[index] : const [];
}

/// 解析後的一頁。
class ModulePage {
  const ModulePage({
    required this.url,
    required this.title,
    required this.notice,
    required this.hiddenFields,
    required this.controls,
    required this.actions,
    required this.tables,
    required this.fallbackMarkdown,
    required this.hasReportActions,
    this.reportUrl,
  });

  final String url;
  final String title;
  final String notice;
  final Map<String, String> hiddenFields;
  final List<ModuleControl> controls;
  final List<ModuleAction> actions;
  final List<ModuleTable> tables;

  /// 解析不出欄位/表格時，至少把內容轉成文字顯示。
  final String fallbackMarkdown;

  /// 頁面只有「列印／下載」報表：App 內無法產生 PDF。
  final bool hasReportActions;

  /// 報表產生後，校方回傳的檔案連結（Crystal Reports PDF）。
  final String? reportUrl;

  bool get isForm => controls.isNotEmpty || actions.isNotEmpty;
}
