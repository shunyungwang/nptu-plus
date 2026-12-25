/// 課務組公開行事曆的爬蟲。
///
/// 來源：`https://cud.nptu.edu.tw/p/412-1065-4687.php?Lang=zh-tw`
/// 學年公告在 `.module-ptlist .d-item`；互動行事曆是 Google Apps Script
/// iframe。App 不嵌入 iframe，而是直接呼叫它的 `callback` 取得每月事件 JSON。
library;

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;

import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/network/api_error_mapper.dart';
import '../../domain/entities/campus_calendar.dart';
import '../contracts/calendar_api.dart';

class NptuCalendarApi implements CalendarApi {
  NptuCalendarApi({Dio? dio}) : _dio = dio ?? _buildDio();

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

  @override
  Future<NptuCalendarData> fetch() async {
    final String body;
    try {
      final response = await _dio.get<String>(AppConstants.calendarSiteUrl);
      final data = response.data;
      if (data == null || data.isEmpty) {
        throw ServerFailure(detail: '行事曆網站沒有回應內容');
      }
      body = data;
    } on DioException catch (error) {
      logApiFailure(error);
      throw failureFrom(error);
    }

    final document = html_parser.parse(body);
    final list =
        document.querySelector('.module-ptlist') ??
        document.querySelector('#pageptlist');
    if (list == null) {
      throw DataParseFailure(detail: '找不到行事曆列表，網站格式可能已變更');
    }

    final entries = <NptuCalendarEntry>[];
    for (final item in list.querySelectorAll('.d-item')) {
      final anchor = item.querySelector('.mtitle a');
      if (anchor == null) continue;
      final title = _clean(anchor.text);
      if (title.isEmpty) continue;
      final href = anchor.attributes['href'] ?? '';
      entries.add(
        NptuCalendarEntry(
          title: title,
          date: _clean(item.querySelector('.mdate')?.text ?? ''),
          url: _absolute(href),
        ),
      );
    }
    if (entries.isEmpty) {
      throw DataParseFailure(detail: '找不到行事曆項目，網站格式可能已變更');
    }

    final iframe =
        document.querySelector('.module-um iframe') ??
        document.querySelector('iframe[src*="script.google.com"]');
    final interactiveUrl = iframe?.attributes['src']?.trim() ?? '';
    return NptuCalendarData(
      entries: entries,
      interactiveUrl: interactiveUrl,
      callbackUrl: _callbackUrlFor(interactiveUrl),
    );
  }

  /// 取得指定月份的事件。
  @override
  Future<List<NptuCalendarEvent>> fetchMonth({
    required String callbackUrl,
    required String referer,
    required DateTime month,
  }) async {
    if (callbackUrl.isEmpty) {
      throw DataParseFailure(detail: '找不到互動行事曆資料來源');
    }

    final monthKey = '${month.year}-${month.month.toString().padLeft(2, '0')}';
    final request = jsonEncode([
      'loadMonth',
      jsonEncode([monthKey, 'zh-TW']),
      null,
      [0],
      null,
      null,
      null,
      0,
    ]);
    final String body;
    try {
      final response = await _dio.post<String>(
        callbackUrl,
        data: 'request=${Uri.encodeQueryComponent(request)}',
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {
            'Origin': 'https://script.google.com',
            'Referer': referer.isEmpty ? AppConstants.calendarSiteUrl : referer,
            'x-same-domain': '1',
            'Accept': '*/*',
          },
        ),
      );
      final data = response.data;
      if (data == null || data.isEmpty) {
        throw ServerFailure(detail: '行事曆沒有回應活動資料');
      }
      body = data;
    } on DioException catch (error) {
      logApiFailure(error);
      if (error.response?.statusCode == 400) {
        throw DataParseFailure(detail: '行事曆活動載入失敗，請稍後再試。');
      }
      throw failureFrom(error);
    }

    return _parseEvents(body);
  }
}

List<NptuCalendarEvent> _parseEvents(String body) {
  final start = body.indexOf('[');
  if (start < 0) {
    throw DataParseFailure(detail: '行事曆活動格式無法解析');
  }

  dynamic envelope;
  try {
    envelope = jsonDecode(body.substring(start));
  } catch (_) {
    throw DataParseFailure(detail: '行事曆活動格式無法解析');
  }

  String? payload;
  if (envelope is List) {
    for (final item in envelope) {
      if (item is! List || item.length < 2 || item[0] != 'op.exec') continue;
      final args = item[1];
      if (args is List) {
        for (final value in args) {
          if (value is String) {
            payload = value;
            break;
          }
        }
      }
      if (payload != null) break;
    }
  }
  if (payload == null) {
    throw DataParseFailure(detail: '找不到行事曆活動資料');
  }

  dynamic events;
  try {
    events = jsonDecode(payload);
  } catch (_) {
    throw DataParseFailure(detail: '行事曆活動格式無法解析');
  }
  if (events is! List) {
    throw DataParseFailure(detail: '行事曆活動格式無法解析');
  }

  return [
    for (final raw in events)
      if (raw is Map)
        NptuCalendarEvent(
          title: _string(raw, 'title', fallback: _string(raw, 'original')),
          description: _plainText(_string(raw, 'description')),
          firstDay: _string(raw, 'firstDay'),
          lastDay: _string(raw, 'lastDay'),
          start: _string(raw, 'start'),
          end: _string(raw, 'end'),
          allDay: raw['allDay'] == true,
        ),
  ];
}

String _callbackUrlFor(String interactiveUrl) {
  final uri = Uri.tryParse(interactiveUrl);
  if (uri == null || !uri.path.endsWith('/exec')) return '';
  final path = uri.path.replaceFirst(RegExp(r'/exec$'), '/callback');
  return uri
      .replace(path: path, queryParameters: {'nocache_id': '1'})
      .toString();
}

String _string(Map raw, String key, {String fallback = ''}) {
  final value = raw[key];
  if (value == null) return fallback;
  final text = value.toString().trim();
  return text.isEmpty ? fallback : text;
}

String _plainText(String raw) {
  if (raw.isEmpty) return '';
  return _clean(html_parser.parseFragment(raw).text ?? '');
}

String _absolute(String href) {
  final text = href.trim();
  if (text.isEmpty) return AppConstants.calendarSiteUrl;
  final parsed = Uri.tryParse(text);
  if (parsed != null && parsed.hasScheme) return text;
  return Uri.parse(AppConstants.calendarSiteUrl).resolve(text).toString();
}

String _clean(String raw) => raw.replaceAll(RegExp(r'\s+'), ' ').trim();
