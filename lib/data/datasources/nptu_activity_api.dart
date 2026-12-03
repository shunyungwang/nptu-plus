/// 校內活動報名系統的爬蟲。
///
/// 來源：`https://webap.nptu.edu.tw/aes/aes/aee0010.aspx`
/// 這是公開的 ASP.NET 頁面，不需要校務帳密；活動列表在 `#GridView1`，
/// 報名中的活動會有一個 `AEE0010.aspx?ASSN=...` 的報名連結。
library;

import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;

import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/network/api_error_mapper.dart';

/// 一筆校內活動。
class NptuActivity {
  const NptuActivity({
    required this.id,
    required this.title,
    required this.target,
    required this.organizer,
    required this.admitted,
    required this.capacity,
    required this.waiting,
    required this.waitingCapacity,
    required this.activityStart,
    required this.activityEnd,
    required this.registerStart,
    required this.registerEnd,
    required this.status,
    required this.detailUrl,
    required this.signupUrl,
  });

  final String id;
  final String title;

  /// 報名對象。
  final String target;

  /// 主辦單位。
  final String organizer;

  /// 目前已錄取人數；校方未顯示時為 null（視為 0）。
  final int? admitted;

  /// 錄取名額。
  final int capacity;

  /// 目前備取人數；校方未顯示時為 null（視為 0）。
  final int? waiting;

  /// 備取名額。
  final int waitingCapacity;

  final String activityStart;
  final String activityEnd;
  final String registerStart;
  final String registerEnd;

  /// `報名中`、`已截止` 或 `已額滿`。
  final String status;

  final String detailUrl;
  final String signupUrl;

  bool get canRegister => signupUrl.isNotEmpty;

  /// 活動開始日期，例：`12/07`。
  String get shortDate => _shortDate(activityStart);

  /// 活動年份，例：`2026`。
  String get year =>
      RegExp(r'^(\d{4})[-/]').firstMatch(activityStart)?.group(1) ?? '';

  /// 報名截止日期，例：`12/01`。
  String get registrationDeadline => _shortDate(registerEnd);

  /// 例：`錄取 85 / 200 人`。
  String get admittedLabel => '錄取 ${admitted ?? 0} / $capacity 人';

  /// 例：`備取 0 / 10 人`。
  String get waitingLabel => '備取 ${waiting ?? 0} / $waitingCapacity 人';

  /// 活動起迄，含星期；例：`2026/12/07 15:40:00 (一)`。
  String get activityRange {
    if (activityStart.isEmpty) return '';
    if (activityEnd.isEmpty) return _withWeekday(activityStart);
    return '${_withWeekday(activityStart)}\n～ ${_withWeekday(activityEnd)}';
  }

  /// 報名起迄，含星期。
  String get registrationRange {
    if (registerStart.isEmpty) return '';
    if (registerEnd.isEmpty) return _withWeekday(registerStart);
    return '${_withWeekday(registerStart)}\n～ ${_withWeekday(registerEnd)}';
  }
}

class NptuActivityApi {
  NptuActivityApi({Dio? dio}) : _dio = dio ?? _buildDio();

  final Dio _dio;

  static Dio _buildDio() => Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      responseType: ResponseType.plain,
      headers: const {
        'Accept': 'text/html,application/xhtml+xml',
        'User-Agent':
            'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 '
            '(KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36',
      },
    ),
  );

  Future<List<NptuActivity>> fetch() async {
    final String body;
    try {
      final response = await _dio.get<String>(AppConstants.activityListUrl);
      final data = response.data;
      if (data == null || data.isEmpty) {
        throw ServerFailure(detail: '活動報名系統沒有回應內容');
      }
      body = data;
    } on DioException catch (error) {
      logApiFailure(error);
      throw failureFrom(error);
    }

    final document = html_parser.parse(body);
    final table = document.querySelector('#GridView1');
    if (table == null) {
      throw DataParseFailure(detail: '找不到活動列表，網站格式可能已變更');
    }

    final items = <NptuActivity>[];
    for (final row in table.querySelectorAll('tr')) {
      final cells = row.querySelectorAll('td');
      if (cells.length < 7) continue;

      final titleCell = cells[0];
      final title = _clean(
        titleCell.querySelector('span')?.text ?? titleCell.text,
      );
      if (title.isEmpty) continue;

      final titleAnchor = titleCell.querySelector('a');
      final detailMatch = RegExp(
        r'AEE0010_1\.aspx\?AsSN=(\d+)',
        caseSensitive: false,
      ).firstMatch(titleAnchor?.attributes['onclick'] ?? '');
      final signupAnchor = cells[6].querySelector('a');
      final signupMatch = RegExp(
        r'AEE0010\.aspx\?ASSN=(\d+)',
        caseSensitive: false,
      ).firstMatch(signupAnchor?.attributes['href'] ?? '');
      final id = detailMatch?.group(1) ?? signupMatch?.group(1) ?? '';

      final activityDates = _dates(cells[4].text);
      final registerDates = _dates(cells[5].text);
      final status = _clean(cells[6].text);
      final quota = _parseQuota(cells[3].text);

      items.add(
        NptuActivity(
          id: id,
          title: title,
          target: _clean(cells[1].text),
          organizer: _clean(cells[2].text),
          admitted: quota.admitted,
          capacity: quota.capacity,
          waiting: quota.waiting,
          waitingCapacity: quota.waitingCapacity,
          activityStart: activityDates.isNotEmpty ? activityDates[0] : '',
          activityEnd: activityDates.length > 1 ? activityDates[1] : '',
          registerStart: registerDates.isNotEmpty ? registerDates[0] : '',
          registerEnd: registerDates.length > 1 ? registerDates[1] : '',
          status: signupMatch == null ? status : '報名中',
          detailUrl: id.isEmpty ? '' : AppConstants.activityDetailUrl(id),
          signupUrl: signupMatch == null
              ? ''
              : AppConstants.activitySignupUrl(id),
        ),
      );
    }

    return items;
  }
}

final RegExp _datePattern = RegExp(
  r'\d{4}/\d{1,2}/\d{1,2}\s+\d{1,2}:\d{2}(?::\d{2})?',
);

List<String> _dates(String raw) => _datePattern
    .allMatches(raw)
    .map((match) => match.group(0)!.trim())
    .toList();

({int? admitted, int capacity, int? waiting, int waitingCapacity}) _parseQuota(
  String raw,
) {
  final admittedMatch = RegExp(r'錄取[：:]\s*(\d*)\s*/\s*(\d+)').firstMatch(raw);
  final waitingMatch = RegExp(r'備取[：:]\s*(\d*)\s*/\s*(\d+)').firstMatch(raw);
  final numbers = RegExp(r'/\s*(\d+)')
      .allMatches(raw)
      .map((match) => int.parse(match.group(1)!))
      .toList();
  return (
    admitted: admittedMatch == null || admittedMatch.group(1)!.isEmpty
        ? null
        : int.tryParse(admittedMatch.group(1)!),
    capacity: admittedMatch != null
        ? int.parse(admittedMatch.group(2)!)
        : (numbers.isNotEmpty ? numbers[0] : 0),
    waiting: waitingMatch == null || waitingMatch.group(1)!.isEmpty
        ? null
        : int.tryParse(waitingMatch.group(1)!),
    waitingCapacity: waitingMatch != null
        ? int.parse(waitingMatch.group(2)!)
        : (numbers.length > 1 ? numbers[1] : 0),
  );
}

String _withWeekday(String raw) {
  if (raw.isEmpty) return '';
  final match = RegExp(r'(\d{4})/(\d{1,2})/(\d{1,2})').firstMatch(raw);
  if (match == null) return raw;
  final date = DateTime.tryParse(
    '${match.group(1)}-${match.group(2)!.padLeft(2, '0')}-'
    '${match.group(3)!.padLeft(2, '0')}',
  );
  if (date == null) return raw;
  const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
  return '$raw (${weekdays[date.weekday - 1]})';
}

String _shortDate(String raw) {
  final match = RegExp(r'\d{4}[-/](\d{1,2})[-/](\d{1,2})').firstMatch(raw);
  if (match == null) return '';
  return '${match.group(1)!.padLeft(2, '0')}/'
      '${match.group(2)!.padLeft(2, '0')}';
}

String _clean(String raw) => raw.replaceAll(RegExp(r'\s+'), ' ').trim();
