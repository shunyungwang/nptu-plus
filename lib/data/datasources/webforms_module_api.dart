/// 校務資訊系統模組頁的通用解析與送出（ASP.NET Web Forms）。
///
/// 校方 101 個功能都是由同一種頁面組成：隱藏欄位（VIEWSTATE）、輸入欄位、
/// 動作按鈕、資料表格。這裡把它們抽成 UI 可以原生呈現的模型，
/// 並負責把使用者填好的值用原本的 PostBack 協定送回校方。
library;

import 'package:dio/dio.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import '../../core/errors/failures.dart';
import '../parsers/field_labels.dart';
import '../parsers/webforms_parsers.dart';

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

class WebFormsModuleApi {
  WebFormsModuleApi(this._dio);

  final Dio _dio;

  Future<ModulePage> load(String url) async {
    final html = await _get(url);
    _ensureLoggedIn(html);
    return parseModulePage(html, url);
  }

  /// 把目前值與按下的按鈕送回校方，回傳新頁面。
  Future<ModulePage> submit({
    required ModulePage page,
    required Map<String, String> values,
    ModuleAction? action,
    String? eventTarget,
    String? eventArgument,
  }) async {
    final fields = Map<String, String>.from(page.hiddenFields);
    for (final entry in values.entries) {
      if (entry.value.isEmpty &&
          page.controls
              .where((control) => control.name == entry.key)
              .any((control) => control.isCheckbox)) {
        continue;
      }
      fields[entry.key] = entry.value;
    }
    fields['__EVENTTARGET'] = eventTarget ?? '';
    fields['__EVENTARGUMENT'] = eventArgument ?? '';
    if (action != null) _applyAction(fields, action);

    final html = await _post(page.url, fields);
    _ensureLoggedIn(html);
    return parseModulePage(html, page.url);
  }

  void _ensureLoggedIn(String html) {
    if (isRedirectShell(html) || html.contains('未檢測到您的登入資訊')) {
      throw SessionExpiredFailure();
    }
    if (isServerErrorPage(html)) {
      throw ServerFailure(detail: '校方系統回應「執行結果出現異常」，請回到上一頁重試。');
    }
  }

  static void _applyAction(Map<String, String> fields, ModuleAction action) {
    if (action.eventTarget != null && action.eventTarget!.isNotEmpty) {
      fields['__EVENTTARGET'] = action.eventTarget!;
      fields['__EVENTARGUMENT'] = action.eventArgument;
      return;
    }
    if (action.imageButton && action.name.isNotEmpty) {
      fields['${action.name}.x'] = '0';
      fields['${action.name}.y'] = '0';
    } else if (action.name.isNotEmpty) {
      fields[action.name] = action.value;
    }
  }

  Future<String> _get(String url) async {
    try {
      final response = await _dio.get<String>(
        url,
        options: Options(responseType: ResponseType.plain),
      );
      return response.data ?? '';
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  Future<String> _post(String url, Map<String, String> fields) async {
    try {
      final response = await _dio.post<String>(
        url,
        data: fields,
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          responseType: ResponseType.plain,
        ),
      );
      return response.data ?? '';
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  Failure _failure(DioException error) {
    final cause = error.error;
    if (cause is Failure) return cause;
    final type = error.type;
    if (type == DioExceptionType.connectionError ||
        type == DioExceptionType.connectionTimeout ||
        type == DioExceptionType.receiveTimeout ||
        type == DioExceptionType.sendTimeout) {
      return NetworkFailure(cause: error);
    }
    return ServerFailure(detail: error.message ?? '無法連線校務系統', cause: error);
  }
}

/// 校方頁面固定出現的導覽按鈕，App 自己有對應功能，不需要重複顯示。
const Set<String> _chromeLabels = {
  '隱藏選單',
  '顯示選單',
  '回主選單',
  '修改密碼',
  '下載專區',
  '登出',
  '回上層',
  'Back to menu',
};

bool _isChrome(String label) =>
    _chromeLabels.any((chrome) => chrome.toLowerCase() == label.toLowerCase());

/// 校方英文介面的按鈕名稱 → 繁體中文。
const Map<String, String> _englishActions = {
  'inquiry': '查詢',
  'advance search': '進階查詢',
  'checklist of selected courses': '已選課程清單',
  'timetable of selected courses': '已選課程課表',
  'inquiry of courses not enrolled': '未選課程查詢',
  'inquiry for class timetable': '班級課表查詢',
  'inquiry for classroom timetable': '教室課表查詢',
  'inquiry for teacher timetable': '教師課表查詢',
};

final RegExp _reportLabels = RegExp(
  r'列印|下載|匯出|報表|PDF|print|export|excel',
  caseSensitive: false,
);
final RegExp _reportNames = RegExp(
  r'btPrint|ibtExcel|ibtExport|ibtDownload|ibtPdf',
  caseSensitive: false,
);

/// 校方把 PostBack 寫在 `href` 或 `onclick`，共兩種寫法：
/// `javascript:__doPostBack('X$lbt1','')`
/// 與 `javascript:WebForm_DoPostBackWithOptions(new WebForm_PostBackOptions("X:lbt1", ""))`。
final RegExp _postBackPattern = RegExp(
  r"""__doPostBack\(\s*\\?['"]([^'"\\]+)\\?['"]\s*,\s*\\?['"]([^'"\\]*)\\?['"]\s*\)""",
);
final RegExp _postBackOptionsPattern = RegExp(
  r"""WebForm_PostBackOptions\(\s*["']([^"']+)["']\s*,\s*["']([^"']*)["']""",
);

(String, String)? _postBackTarget(String raw) {
  if (raw.isEmpty) return null;
  final direct = _postBackPattern.firstMatch(raw);
  if (direct != null) return (direct.group(1)!, direct.group(2) ?? '');
  final options = _postBackOptionsPattern.firstMatch(raw);
  if (options != null) return (options.group(1)!, options.group(2) ?? '');
  return null;
}

bool _isDataTable(Element table) =>
    table.classes.contains('DgTable') ||
    table.id.endsWith('dgData') ||
    table.id.endsWith('Grid');

bool _insideDataTable(Element element) {
  for (var parent = element.parent; parent != null; parent = parent.parent) {
    if (parent.localName == 'table' && _isDataTable(parent)) return true;
  }
  return false;
}

String _actionLabel(Element element) {
  final text = element.text.trim();
  if (text.isNotEmpty) return text.replaceAll(RegExp(r'\s+'), ' ');
  final value = element.attributes['value']?.trim() ?? '';
  if (value.isNotEmpty) return value;
  final alt = element.attributes['alt'] ?? element.attributes['title'] ?? '';
  return alt.trim();
}

ModulePage parseModulePage(String html, String url) {
  final document = html_parser.parse(html);
  final title = document.querySelector('title')?.text.trim() ?? '';
  final notice = extractAlerts(html).take(3).join('\n');

  final controls = <ModuleControl>[];
  for (final element in document.querySelectorAll(
    'input[name],select[name],textarea[name]',
  )) {
    final type = (element.attributes['type'] ?? element.localName ?? 'text')
        .toLowerCase();
    if (type == 'hidden' ||
        type == 'submit' ||
        type == 'image' ||
        type == 'button' ||
        type == 'reset' ||
        type == 'file') {
      continue;
    }
    final name = element.attributes['name'] ?? '';
    if (name.isEmpty || name.startsWith('CommonHeader:')) continue;

    final rawLabel = _labelFor(document, element, type);
    final label = resolveFieldLabel(
      name,
      rawLabel,
      inGrid: _insideDataTable(element),
      isChoice: type == 'checkbox' || type == 'radio',
    );
    final onchange = element.attributes['onchange'] ?? '';
    final match = _postBackTarget(onchange);
    final options = element.localName == 'select'
        ? element
              .querySelectorAll('option')
              .map(
                (option) => ModuleOption(
                  option.attributes['value'] ?? '',
                  option.text.trim(),
                ),
              )
              .toList()
        : const <ModuleOption>[];

    controls.add(
      ModuleControl(
        name: name,
        label: label,
        type: element.localName == 'select' ? 'select' : type,
        value: switch (element.localName) {
          'select' =>
            element.querySelector('option[selected]')?.attributes['value'] ??
                options.firstOrNull?.value ??
                '',
          'textarea' => element.text.trim(),
          _ => element.attributes['value'] ?? '',
        },
        options: options,
        required:
            element.attributes.containsKey('required') ||
            rawLabel.contains('*') ||
            (element.id.isNotEmpty &&
                document.querySelector('[controltovalidate="${element.id}"]') !=
                    null),
        readOnly: element.attributes.containsKey('readonly'),
        disabled: element.attributes.containsKey('disabled'),
        checked:
            (type == 'checkbox' || type == 'radio') &&
            element.attributes.containsKey('checked'),
        postbackTarget: match?.$1,
        eventArgument: match?.$2 ?? '',
        inGrid: _insideDataTable(element),
      ),
    );
  }

  final actions = <ModuleAction>[];
  var hasReportActions = false;
  for (final element in document.querySelectorAll(
    'input[type="submit"],input[type="image"],input[type="button"],button,a',
  )) {
    final type = (element.attributes['type'] ?? element.localName ?? '')
        .toLowerCase();
    final name = element.attributes['name'] ?? '';
    if (name.startsWith('CommonHeader:')) continue;
    final value = element.attributes['value'] ?? '';
    final label = _actionLabel(element);
    if (label.isEmpty || _isChrome(label)) continue;
    // 表格每一列自己的按鈕交給 ModuleTable.rowActions。
    if (_insideDataTable(element)) continue;

    final postback = _postBackTarget(
      '${element.attributes['href'] ?? ''} ${element.attributes['onclick'] ?? ''}',
    );
    final isAction =
        type == 'submit' ||
        type == 'image' ||
        type == 'button' ||
        postback != null;
    if (!isAction) continue;
    final report = _reportLabels.hasMatch(label) || _reportNames.hasMatch(name);
    if (report) hasReportActions = true;
    final asciiOnly = RegExp(r'^[\x00-\x7F\s]+$').hasMatch(label);
    final shown =
        _englishActions[label.toLowerCase()] ??
        (report && asciiOnly
            ? (label.toLowerCase().contains('excel') ? '匯出 Excel' : '列印報表（PDF）')
            : label);
    // 校方在表單上下各放一組相同按鈕（ibtAddUp／ibtAddDown），只留一個。
    if (actions.any((existing) => existing.label == shown)) continue;
    actions.add(
      ModuleAction(
        label: shown,
        name: name,
        value: value,
        eventTarget: postback?.$1,
        eventArgument: postback?.$2 ?? '',
        imageButton: type == 'image',
        isReport: report,
      ),
    );
  }

  final tables = _tables(document);
  final fallback = controls.isEmpty && tables.isEmpty
      ? _fallbackText(document)
      : '';

  return ModulePage(
    url: url,
    title: title,
    notice: notice,
    hiddenFields: extractHiddenFields(html),
    controls: controls,
    actions: actions,
    tables: tables,
    fallbackMarkdown: fallback,
    hasReportActions: hasReportActions,
    reportUrl: _reportUrl(document, url),
  );
}

/// 欄位前方緊貼的說明文字（校方常把「初審：」直接寫在欄位前的文字節點）。
String _inlineLabel(Element element) {
  final parent = element.parent;
  if (parent == null) return '';
  final nodes = parent.nodes;
  for (var i = nodes.indexOf(element) - 1; i >= 0; i--) {
    final node = nodes[i];
    String text;
    if (node is Element) {
      final tag = node.localName;
      if (tag == 'br') continue;
      if (node.querySelector('input,select,textarea') != null ||
          tag == 'input' ||
          tag == 'select' ||
          tag == 'textarea' ||
          tag == 'table') {
        return '';
      }
      text = node.text;
    } else {
      text = node.text ?? '';
    }
    text = text.replaceAll('\u00a0', ' ').trim();
    if (text.isEmpty) continue;
    if (!RegExp(r'[：:]\s*$').hasMatch(text)) return '';
    final line = text
        .split(RegExp(r'[\r\n]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .last;
    return line.length > 30 ? '' : line;
  }
  return '';
}

String _labelFor(Document document, Element element, String type) {
  final id = element.id;
  if (id.isNotEmpty) {
    final label = document.querySelector('label[for="$id"]')?.text.trim();
    if (label != null && label.isNotEmpty) {
      return label.replaceAll(RegExp(r'[:：*\s]+$'), '');
    }
  }
  if (type != 'checkbox' && type != 'radio') {
    final inline = _inlineLabel(element);
    if (inline.isNotEmpty) return inline.replaceAll(RegExp(r'[:：*\s]+$'), '');
  }
  // 表格內的勾選框，用該列第一格當名稱（例如「選取 微積分」）。
  if (_insideDataTable(element)) {
    final row = _ancestor(element, 'tr');
    for (final cell in row?.querySelectorAll('th,td') ?? const <Element>[]) {
      final text = cell.text.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (text.isEmpty) continue;
      return '選取 ${text.length > 16 ? text.substring(0, 16) : text}';
    }
  }
  final cell = _ancestor(element, 'td');
  if (cell != null) {
    final cells = cell.parent?.querySelectorAll('td') ?? const <Element>[];
    final index = cells.indexOf(cell);
    if (index > 0) {
      final previous = cells[index - 1].text.trim();
      if (previous.isNotEmpty && previous.length <= 24) return previous;
    }
  }
  final aria = element.attributes['aria-label'] ?? element.attributes['title'];
  if (aria != null && aria.trim().isNotEmpty) return aria.trim();
  return '';
}

Element? _ancestor(Element element, String localName) {
  for (var parent = element.parent; parent != null; parent = parent.parent) {
    if (parent.localName == localName) return parent;
  }
  return null;
}

List<ModuleTable> _tables(Document document) {
  final tables = <ModuleTable>[];
  for (final table in document.querySelectorAll('table').where(_isDataTable)) {
    final allRows = table
        .querySelectorAll('tr')
        .where((row) => _ancestor(row, 'table') == table)
        .toList();
    if (allRows.isEmpty) continue;

    final headerCells = allRows.first.querySelectorAll('th,td').toList();
    final headers = headerCells.map(_cellText).toList();
    if (headers.every((header) => header.isEmpty)) continue;
    // 第一列若沒有 th，且欄位全像資料（純數字/日期），仍當表頭較易讀。
    final rows = <List<String>>[];
    final rowActions = <List<ModuleAction>>[];
    for (final row in allRows.skip(1)) {
      final cells = row.querySelectorAll('th,td').map(_cellText).toList();
      if (cells.every((cell) => cell.isEmpty)) continue;
      rows.add(cells);
      rowActions.add(_rowActions(row));
    }
    if (rows.isEmpty && headers.length < 2) continue;
    final isSchedule =
        headers.any((header) => header.contains('節次')) &&
        headers.any(
          (header) =>
              const {'一', '二', '三', '四', '五', '六', '日'}.contains(header),
        );
    tables.add(
      ModuleTable(
        headers: headers,
        rows: rows,
        rowActions: rowActions,
        isSchedule: isSchedule,
      ),
    );
  }
  return tables;
}

/// 表格每一列自己的連結／按鈕（修改、刪除、明細…）。
List<ModuleAction> _rowActions(Element row) {
  final result = <ModuleAction>[];
  final seen = <String>{};
  for (final element in row.querySelectorAll(
    'a,input[type="submit"],input[type="image"],input[type="button"],button',
  )) {
    final name = element.attributes['name'] ?? '';
    if (name.startsWith('CommonHeader:')) continue;
    final match = _postBackTarget(
      '${element.attributes['href'] ?? ''} ${element.attributes['onclick'] ?? ''}',
    );
    if (match == null) continue;
    final label = _actionLabel(element);
    if (label.isEmpty || label == '...' || _isChrome(label)) {
      continue;
    }
    if (!seen.add(label)) continue;
    result.add(
      ModuleAction(
        label: label,
        name: name,
        value: element.attributes['value'] ?? '',
        eventTarget: match.$1,
        eventArgument: match.$2,
        imageButton: (element.attributes['type'] ?? '') == 'image',
      ),
    );
    if (result.length >= 6) break;
  }
  return result;
}

/// 表格儲存格可能有下拉或輸入控制項，`text` 讀不到它們的值。
String _cellText(Element cell) {
  final select = cell.querySelector('select');
  if (select != null) {
    final option =
        select.querySelector('option[selected]') ??
        select.querySelector('option');
    if (option != null) {
      return option.text.trim().isNotEmpty
          ? option.text.trim()
          : option.attributes['value'] ?? '';
    }
  }
  final inputValues = cell
      .querySelectorAll('input[type="text"],input[type="date"]')
      .map((input) => input.attributes['value']?.trim() ?? '')
      .where((value) => value.isNotEmpty)
      .toList();
  if (inputValues.isNotEmpty) return inputValues.join(' / ');
  return cell.text.trim().replaceAll(RegExp(r'\s+'), ' ');
}

/// 報表產生後頁面上的下載連結（`..._hylPrint` 或 Crystal Reports 網址）。
String? _reportUrl(Document document, String pageUrl) {
  for (final link in document.querySelectorAll('a[href]')) {
    final href = (link.attributes['href'] ?? '').trim();
    if (href.isEmpty) continue;
    final isReport =
        link.id.endsWith('hylPrint') ||
        link.id.endsWith('hylDownload') ||
        href.contains('/crystal') ||
        RegExp(r'\.(pdf|xls|xlsx)(\?|$)', caseSensitive: false).hasMatch(href);
    if (!isReport) continue;
    final resolved = Uri.tryParse(pageUrl)?.resolve(href) ?? Uri.tryParse(href);
    if (resolved != null && resolved.hasScheme) return resolved.toString();
    return href;
  }
  return null;
}

/// 校方在非開放期間用 JavaScript 動態寫入訊息（例如「目前非選課期間」），
/// 一般 DOM 讀不到，從 `innerHTML = "..."` 取出第一個中文訊息。
String _scriptMessage(Document document) {
  final assignment = RegExp(r'innerHTML\s*=\s*"((?:[^"\\]|\\.)*)"');
  for (final script in document.querySelectorAll('script')) {
    for (final match in assignment.allMatches(script.text)) {
      var text = match
          .group(1)!
          .replaceAll(RegExp(r'<[^>]+>'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (!RegExp(r'[\u4e00-\u9fff]').hasMatch(text)) continue;
      final cut = text.indexOf(RegExp(r'[，。]'));
      if (cut > 0 && text.contains('等待')) text = text.substring(0, cut);
      return text;
    }
  }
  return '';
}

/// 無法結構化時，退而顯示頁面純文字（避免整頁空白）。
String _fallbackText(Document document) {
  final body = document.body;
  if (body == null) return '';
  final buffer = StringBuffer();
  final scripted = _scriptMessage(document);
  if (scripted.isNotEmpty) buffer.writeln(scripted);
  for (final node in body.querySelectorAll('td,th,p,li,h1,h2,h3')) {
    if (node.querySelector('td,th,p,li,h1,h2,h3') != null) continue;
    final text = node.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (text.length < 2) continue;
    buffer.writeln(text);
  }
  return buffer.toString().trim();
}
