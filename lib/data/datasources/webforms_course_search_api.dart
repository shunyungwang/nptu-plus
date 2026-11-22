/// 課程查詢：校務行政系統「公開資訊」的 A0428S 各種課表查詢（不需登入）。
///
/// 流程（以 Scrapling 實測，analysis/guest_a0428.py）：
/// 1. `GET /Web/Secure/default.aspx`，按「中文」（`LoginDefault:ibtLanguage`）切成中文介面。
/// 2. 按「公開資訊」（`LoginDefault:ibtLoginGuest`）取得訪客 Session，不需帳密與驗證碼。
/// 3. 從訪客選單 `MenuTree.aspx` 找到 A0428S 的 `Main.aspx?...` 連結並開啟，
///    之後 `GET /Web/A04/A0428S3Page.aspx` 就是查詢表單。
/// 4. 查詢：帶表單欄位 POST `A0425Q3:ibtQuery`；結果在 `A0425S3_dgData`，一次回傳全部（不分頁）。
/// 5. 課程大綱：在結果頁上 PostBack 該列的 `btnSUBJ_CNAME`，回傳 A0511A1 課程資訊頁。
///
/// 訪客 Session 與學生登入完全獨立（自己的 CookieJar），不會影響「同帳號只能登入一次」。
library;

import 'dart:async';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import '../../core/constants/app_constants.dart';
import '../../core/network/webforms_client.dart';
import '../../core/errors/failures.dart';
import '../../core/utils/period_format.dart';
import '../../domain/entities/semester_table.dart';
import '../parsers/webforms_parsers.dart';
import 'rwd_course_search_api.dart';

const String _entryPath = '/Web/Secure/default.aspx';
const String _menuPath = '/Web/Message/MenuTree.aspx';
const String _pagePath = '/Web/A04/A0428S3Page.aspx';
const String _form = 'A0425Q3';

class WebFormsCourseSearchApi extends RwdCourseSearchApi {
  WebFormsCourseSearchApi({Dio? dio})
    : _http = dio ?? _buildDio(),
      super(Dio());

  final Dio _http;

  /// 目前查詢表單（含 ViewState）。
  String? _formHtml;

  /// 最近一次查詢結果頁（課程大綱要從這一頁 PostBack）。
  String? _resultHtml;

  /// 校方一個 Session 只有一份頁面狀態，請求必須排隊。
  Future<void> _queue = Future.value();

  /// 與學生登入同一套 WebForms 設定（容忍校方格式錯誤的 Set-Cookie），
  /// 但用自己的記憶體 CookieJar，訪客 Session 不會碰到學生的 `.PaAuth`。
  static Dio _buildDio() => buildWebFormsDio(cookieJar: CookieJar());

  Future<T> _serial<T>(Future<T> Function() task) {
    final completer = Completer<T>();
    _queue = _queue.then((_) async {
      try {
        completer.complete(await task());
      } catch (error, stack) {
        completer.completeError(error, stack);
      }
    });
    return completer.future;
  }

  // ---------------------------------------------------------------- 公開 API

  @override
  Future<CourseSearchOptions> options({String? semester}) => _serial(() async {
    final html = await _loadForm();
    return parseCourseSearchOptions(html, semester: semester);
  });

  @override
  Future<List<SemesterOption>> departments(String semester) =>
      _serial(() async {
        final html = await _formFor(semester);
        return _selectOptions(html, '$_form:ddlDEPT_ID');
      });

  @override
  Future<CourseSearchResult> search({
    String name = '',
    String teacher = '',
    required String semester,
    String? department,
    String? schoolSystem,
    String? commonCourseType,
    String? week,
    List<String> lessonIds = const [],
    List<String> categoryIds = const [],
    int pageIndex = 0,
  }) => _serial(() async {
    final values = buildCourseSearchFields(
      await _formFor(semester),
      name: name,
      teacher: teacher,
      semester: semester,
      department: department,
      schoolSystem: schoolSystem,
      commonCourseType: commonCourseType,
      week: week,
      lessonIds: lessonIds,
      categoryIds: categoryIds,
    );
    final html = await _post(values);
    final alert = extractAlerts(html).firstOrNull;
    if (alert != null && alert.isNotEmpty) throw ServerFailure(detail: alert);
    // 結果頁只有「重新查詢」按鈕、沒有查詢表單，下次查詢要重新取得表單。
    _formHtml = null;
    _resultHtml = html;
    return CourseSearchResult(
      items: parseCourseSearchResults(html),
      pageIndex: 0,
      pageCount: 1,
    );
  });

  @override
  Future<List<CourseDetailSection>> detail(String openId) => _serial(() async {
    final result = _resultHtml;
    if (result == null) {
      throw ServerFailure(detail: '查詢結果已失效，請回到課程查詢重新查詢。');
    }
    final fields = formFields(result)
      ..['__EVENTTARGET'] = openId
      ..['__EVENTARGUMENT'] = '';
    final html = await _post(fields);
    final sections = parseCourseDetail(html);
    if (sections.isEmpty) {
      throw ServerFailure(detail: '讀不到課程大綱，請重新查詢後再試。');
    }
    return sections;
  });

  // ---------------------------------------------------------------- Session

  /// 指定學期的查詢表單。學期下拉有 AutoPostBack，系所清單會跟著學年度變，
  /// 所以學期不同時先送一次學期切換。
  Future<String> _formFor(String semester) async {
    var html = await _loadForm();
    final code = semesterCode(semester);
    if (code.isEmpty || _selected(html, '$_form:ddlSYSE') == code) return html;
    html = await _postForm(html, {
      '$_form:ddlSYSE': code,
      '__EVENTTARGET': '$_form\$ddlSYSE',
      '__EVENTARGUMENT': '',
    });
    if (!html.contains('$_form:ibtQuery')) {
      throw ServerFailure(detail: '切換學期失敗，請再試一次。');
    }
    _formHtml = html;
    return html;
  }

  /// 取得查詢表單；訪客 Session 不存在或逾時就重新進入。
  Future<String> _loadForm() async {
    final cached = _formHtml;
    if (cached != null) return cached;
    var html = '';
    try {
      html = await _get(_pagePath);
    } on Failure {
      // 還沒有訪客 Session（或已逾時）時，校方回登入殼頁。
    }
    if (!html.contains('$_form:ibtQuery')) {
      await _enterAsGuest();
      html = await _get(_pagePath);
    }
    if (!html.contains('$_form:ibtQuery')) {
      throw ServerFailure(detail: '課表查詢頁格式異常，校方系統可能已變更。');
    }
    _formHtml = html;
    return html;
  }

  Future<void> _enterAsGuest() async {
    var html = await _get(_entryPath);
    // 中文介面：選項與表頭才會是中文。
    html = await _postTo(_entryPath, {
      ...extractHiddenFields(html),
      'LoginDefault:ibtLanguage.x': '5',
      'LoginDefault:ibtLanguage.y': '5',
    });
    final reply = await _postTo(_entryPath, {
      ...extractHiddenFields(html),
      'LoginDefault:ibtLoginGuest.x': '20',
      'LoginDefault:ibtLoginGuest.y': '10',
    });
    if (!reply.contains('Message/default.aspx')) {
      throw ServerFailure(detail: '無法進入校務系統公開資訊，請稍後再試。');
    }
    await _get('/Web/Message/default.aspx');
    final menu = await _get(_menuPath);
    final link = guestMenuLink(menu);
    if (link == null) {
      throw ServerFailure(detail: '公開資訊選單裡找不到「各種課表查詢」。');
    }
    await _get(link);
  }

  /// 對查詢頁送出；訪客 Session 逾時就清掉快取，下次操作會自動重新進入。
  Future<String> _post(Map<String, String> fields) async {
    final html = await _postTo(_pagePath, fields);
    if (!_expired(html)) return html;
    _formHtml = null;
    _resultHtml = null;
    throw ServerFailure(detail: '查詢逾時，請再按一次查詢。');
  }

  Future<String> _postForm(String base, Map<String, String> changes) =>
      _post({...formFields(base), ...changes});

  bool _expired(String html) =>
      isRedirectShell(html) || html.contains('未檢測到您的登入資訊');

  /// 共用的 WebForms Dio 不自動轉址（登入流程需要看原始回應），
  /// 這裡自己跟隨 302，轉址後一律改用 GET（與瀏覽器相同）。
  static final Options _noThrow = Options(
    validateStatus: (status) => status != null && status < 400,
  );

  Future<String> _follow(Response<String> response) async {
    var current = response;
    for (var hop = 0; hop < 5; hop++) {
      final status = current.statusCode ?? 200;
      final location = current.headers.value('location');
      if (status < 300 || status >= 400 || location == null) break;
      final next = current.requestOptions.uri.resolve(location);
      current = await _http.getUri<String>(next, options: _noThrow);
    }
    return current.data ?? '';
  }

  Future<String> _get(String path) async {
    try {
      return await _follow(await _http.get<String>(path, options: _noThrow));
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  Future<String> _postTo(String path, Map<String, String> fields) async {
    try {
      final response = await _http.post<String>(
        path,
        data: fields,
        options: _noThrow.copyWith(
          contentType: Headers.formUrlEncodedContentType,
        ),
      );
      return await _follow(response);
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  Failure _failure(DioException error) {
    if (error.error is SessionExpiredFailure) {
      // 訪客 Session 逾時：清快取，下次操作自動重新進入。
      _formHtml = null;
      _resultHtml = null;
      return ServerFailure(detail: '查詢逾時，請再操作一次。');
    }
    if (error.error is Failure) return error.error as Failure;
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

// ------------------------------------------------------------------ 解析（純函式，方便測試）

/// App 內學期格式 `115-1` ↔ 校方 `1151`（暑期為 `1153`）。
String semesterCode(String semester) => semester.replaceAll('-', '');

String semesterKey(String code) => code.length >= 2
    ? '${code.substring(0, code.length - 1)}-${code.substring(code.length - 1)}'
    : code;

/// 訪客選單裡 A0428S 的連結（`Main.aspx?...&URL=../A04/A0428S3Page.aspx`）。
String? guestMenuLink(String menuHtml) {
  final document = html_parser.parse(menuHtml);
  for (final anchor in document.querySelectorAll('a.univ-menu-item')) {
    final href = anchor.attributes['href'] ?? '';
    if (!href.contains('A0428S')) continue;
    return Uri.parse('${AppConstants.baseUrl}$_menuPath')
        .resolve(href)
        .toString();
  }
  return null;
}

String? _selected(String html, String name) {
  final select = html_parser.parse(html).querySelector('select[name="$name"]');
  if (select == null) return null;
  final options = select.querySelectorAll('option');
  final chosen = options.where((o) => o.attributes.containsKey('selected'));
  return (chosen.isNotEmpty ? chosen.first : options.firstOrNull)
      ?.attributes['value'];
}

List<SemesterOption> _selectOptions(String html, String name) => [
  for (final option
      in html_parser
          .parse(html)
          .querySelectorAll('select[name="$name"] option'))
    if ((option.attributes['value'] ?? '').isNotEmpty)
      SemesterOption(option.attributes['value']!, option.text.trim()),
];

/// 勾選框清單（節次 `cblLESSON`、課程類別 `cblCOURSE_CATEGORY`）：值 → 中文標籤。
List<SemesterOption> _checkOptions(Document document, String list) {
  final result = <SemesterOption>[];
  for (final input in document.querySelectorAll(
    'input[type="checkbox"][name^="$_form:$list:"]',
  )) {
    final label = document
        .querySelector('label[for="${input.id}"]')
        ?.text
        .trim();
    result.add(
      SemesterOption(input.attributes['value'] ?? '', label ?? input.id),
    );
  }
  return result;
}

/// 查詢表單的下拉選項。系所另由 [WebFormsCourseSearchApi.departments] 取得。
CourseSearchOptions parseCourseSearchOptions(String html, {String? semester}) {
  final semesters = [
    for (final option in _selectOptions(html, '$_form:ddlSYSE'))
      SemesterOption(semesterKey(option.value), option.label),
  ];
  final current = _selected(html, '$_form:ddlSYSE');
  return CourseSearchOptions(
    semesters: semesters,
    selected: semester != null && semester.isNotEmpty
        ? semester
        : (current == null || current.isEmpty
              ? (semesters.firstOrNull?.value ?? '')
              : semesterKey(current)),
    schoolSystems: _selectOptions(html, '$_form:ddlSCH_SYS_M'),
    commonCourseTypes: _selectOptions(html, '$_form:ddlCOMMON_ID'),
    weeks: _selectOptions(html, '$_form:ddlWEEK_ID'),
    lessons: _checkOptions(html_parser.parse(html), 'cblLESSON'),
    categories: _checkOptions(html_parser.parse(html), 'cblCOURSE_CATEGORY'),
  );
}

/// 課程類別（全英授課、遠距教學、AI 課程…）。
List<SemesterOption> parseCourseCategories(String html) =>
    _checkOptions(html_parser.parse(html), 'cblCOURSE_CATEGORY');

/// 瀏覽器送出這張表單時的欄位（隱藏欄位 + 目前值；未勾選的勾選框不送）。
Map<String, String> formFields(String html) {
  final document = html_parser.parse(html);
  final fields = <String, String>{};
  for (final input in document.querySelectorAll('input[name]')) {
    final name = input.attributes['name']!;
    final type = (input.attributes['type'] ?? 'text').toLowerCase();
    if (name.startsWith('CommonHeader:')) continue;
    if (const {'submit', 'image', 'button', 'reset', 'file'}.contains(type)) {
      continue;
    }
    if ((type == 'checkbox' || type == 'radio') &&
        !input.attributes.containsKey('checked')) {
      continue;
    }
    if (input.attributes.containsKey('disabled')) continue;
    fields[name] = input.attributes['value'] ?? '';
  }
  for (final select in document.querySelectorAll('select[name]')) {
    final name = select.attributes['name']!;
    if (name.startsWith('CommonHeader:')) continue;
    fields[name] = _selected(html, name) ?? '';
  }
  return fields;
}

/// 組出按「查詢」時要送的欄位。
Map<String, String> buildCourseSearchFields(
  String formHtml, {
  String name = '',
  String teacher = '',
  required String semester,
  String? department,
  String? schoolSystem,
  String? commonCourseType,
  String? week,
  List<String> lessonIds = const [],
  List<String> categoryIds = const [],
}) {
  final document = html_parser.parse(formHtml);
  final fields = formFields(formHtml)
    ..removeWhere(
      (key, _) =>
          key.startsWith('$_form:cblLESSON:') ||
          key.startsWith('$_form:cblCOURSE_CATEGORY:'),
    );
  fields.addAll({
    '__EVENTTARGET': '',
    '__EVENTARGUMENT': '',
    '$_form:ddlSYSE': semesterCode(semester),
    '$_form:ddlDEPT_ID': department ?? '',
    '$_form:ddlSCH_SYS_M': schoolSystem ?? '',
    '$_form:ddlCOMMON_ID': commonCourseType ?? '',
    '$_form:ddlWEEK_ID': week ?? '',
    '$_form:txtSUBJ_CNAME': name.trim(),
    '$_form:txtEMP_CNAME': teacher.trim(),
    '$_form:ibtQuery.x': '5',
    '$_form:ibtQuery.y': '5',
  });
  void check(String list, List<String> values) {
    for (final input in document.querySelectorAll(
      'input[type="checkbox"][name^="$_form:$list:"]',
    )) {
      final value = input.attributes['value'] ?? '';
      if (values.contains(value)) fields[input.attributes['name']!] = value;
    }
  }

  check('cblLESSON', lessonIds);
  check('cblCOURSE_CATEGORY', categoryIds);
  return fields;
}

const List<String> _weekNames = ['一', '二', '三', '四', '五', '六', '日'];

/// `[4]` + `[020304]` → `星期四 2–4 節`；多個時段以「、」分隔。
String formatCourseTime(String days, String periods) {
  List<String> groups(String raw) =>
      RegExp(r'\[([^\]]*)\]')
          .allMatches(raw)
          .map((m) => m.group(1)!.trim())
          .toList();
  final dayList = groups(days);
  final periodList = groups(periods);
  final parts = <String>[];
  final count = dayList.length > periodList.length
      ? dayList.length
      : periodList.length;
  for (var i = 0; i < count; i++) {
    final day = i < dayList.length ? dayList[i] : '';
    final period = i < periodList.length ? periodList[i] : '';
    final index = int.tryParse(day);
    final dayText = index != null && index >= 1 && index <= 7
        ? '星期${_weekNames[index - 1]}'
        : day;
    final periodText = period.isEmpty ? '' : formatPeriodRange(period);
    parts.add([dayText, periodText].where((t) => t.isNotEmpty).join(' '));
  }
  return parts.where((t) => t.isNotEmpty).join('、');
}

/// 查詢結果表格 `A0425S3_dgData`（欄位依表頭名稱對應，不靠欄位順序）。
List<CourseSearchItem> parseCourseSearchResults(String html) {
  final document = html_parser.parse(html);
  final table = document.querySelector('table[id\$="S3_dgData"]');
  if (table == null) return const [];
  final rows = table.querySelectorAll('tr');
  if (rows.isEmpty) return const [];
  final headers = rows.first
      .querySelectorAll('td,th')
      .map((cell) => cell.text.trim())
      .toList();
  int column(String name) => headers.indexOf(name);
  final items = <CourseSearchItem>[];
  for (final row in rows.skip(1)) {
    final cells = row.querySelectorAll('td');
    if (cells.length < headers.length ~/ 2) continue;
    String at(String name) {
      final index = column(name);
      return index >= 0 && index < cells.length
          ? cells[index].text.replaceAll(RegExp(r'\s+'), ' ').trim()
          : '';
    }

    final titleCell = column('科目') >= 0 && column('科目') < cells.length
        ? cells[column('科目')]
        : null;
    final anchor = titleCell?.querySelector('a');
    final target = RegExp(r"__doPostBack\('([^']+)'")
        .firstMatch(anchor?.attributes['href'] ?? '')
        ?.group(1);
    final name = (anchor?.text ?? at('科目')).trim();
    if (name.isEmpty) continue;
    final kind = at('選修別');
    final limit = at('限額');
    final taken = at('已選人數');
    items.add(
      CourseSearchItem(
        title: kind.isEmpty ? name : '($kind)$name',
        openId: target ?? '',
        time: formatCourseTime(at('星期'), at('節次')),
        code: at('科目代碼'),
        teacher: at('授課教師'),
        className: at('系所'),
        room: at('上課地點'),
        credits: at('開課學分').isEmpty ? at('總學分') : at('開課學分'),
        enrolled: taken.isEmpty && limit.isEmpty ? '' : '$taken/$limit',
      ),
    );
  }
  return items;
}

/// 保留 `<br>` 換行的文字。
String _multiline(Element? element) {
  if (element == null) return '';
  final html = element.innerHtml.replaceAll(
    RegExp(r'<br\s*/?>', caseSensitive: false),
    '\n',
  );
  return html_parser
      .parseFragment(html)
      .text!
      .split('\n')
      .map((line) => line.replaceAll(RegExp(r'[ \t\u00a0]+'), ' ').trim())
      .where((line) => line.isNotEmpty)
      .join('\n');
}

/// 課程大綱頁（A0511A1）→ App 課程資訊頁的區塊。
List<CourseDetailSection> parseCourseDetail(String html) {
  final document = html_parser.parse(html);
  String span(String id) => _multiline(document.querySelector('#A0511A1_$id'));
  if (document.querySelector('#A0511A1_lblQSUBJ_CNAME') == null) {
    return const [];
  }

  final english = span('lblQSUBJ_ENAME');
  final info = <String>[
    '科目名稱: ${span('lblQSUBJ_CNAME')}',
    if (english.isNotEmpty) '英文名稱: $english',
    '學年期: ${span('lblTerm')}',
    '班級: ${span('lblQSHOW_CLASS')}',
    '開課學程: ${span('lblQDIVS_CNAMES')}',
    '授課教師: ${span('lblQEMP_CNAMES')}',
    '學分: ${span('lblQCREDITS')}',
    '授課時數: ${span('lblQHOURS')}',
    '選修別: ${span('lblQMUST_TXT')}',
  ].where((line) => !line.endsWith(': ')).join('\n');

  String rows(String tableId, String Function(List<String>) format) {
    final table = document.querySelector('#A0511A1_$tableId');
    if (table == null) return '';
    return table
        .querySelectorAll('tr')
        .skip(1)
        .map(
          (row) => row
              .querySelectorAll('td')
              .map((cell) => cell.text.replaceAll(RegExp(r'\s+'), ' ').trim())
              .toList(),
        )
        .map(format)
        .where((line) => line.isNotEmpty)
        .join('\n');
  }

  final abilities = rows(
    'dgData',
    (c) => c.length >= 3 && c[1].isNotEmpty ? '${c[0]}. ${c[1]}（${c[2]}%）' : '',
  );
  final flexible = rows(
    'dgSCHEDULE',
    (c) => c.length >= 2 && c[1].isNotEmpty
        ? '${c[0]}：${c[1]} 小時${c.length > 2 && c[2].isNotEmpty ? '（${c[2]}）' : ''}'
        : '',
  );
  final languages = <String>[
    for (final (label, id) in const [
      ('第一語言', 'lblLANGUAGE1'),
      ('第二語言', 'lblLANGUAGE2'),
      ('第三語言', 'lblLANGUAGE3'),
      ('全外語授課', 'lblAll_Foreign_YN'),
    ])
      if (span(id).isNotEmpty) '$label: ${span(id)}',
  ].join('\n');

  return [
    CourseDetailSection(title: '課程資訊', content: info),
    if (abilities.isNotEmpty)
      CourseDetailSection(title: '核心能力', content: abilities),
    for (final (title, id) in const [
      ('主要教學型態', 'lblTCHTYPE'),
      ('教學目標', 'lblTARGET_ML'),
    ])
      if (span(id).isNotEmpty)
        CourseDetailSection(title: title, content: span(id)),
    if (languages.isNotEmpty)
      CourseDetailSection(title: '授課語言', content: languages),
    for (final (title, id) in const [
      ('預期學習成果', 'lblOUTCOMES_ML'),
      ('每週課程內容及教學方法', 'lblSYLLABUS_ML'),
      ('多元評量方式', 'lblSCORE_WAY_ML'),
      ('主要讀本', 'lblMASTREAD'),
      ('參考書目', 'lblREFERENCE_ML'),
      ('其他事項', 'lblOTHERMM'),
    ])
      if (span(id).isNotEmpty)
        CourseDetailSection(title: title, content: span(id)),
    if (flexible.isNotEmpty)
      CourseDetailSection(title: '彈性週次規劃', content: flexible),
  ];
}
