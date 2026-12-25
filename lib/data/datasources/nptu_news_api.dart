/// 學校公開公告網站的爬蟲（校務 API 沒有公告資料）。
///
/// 來源：`https://www.nptu.edu.tw/p/422-1000-{分類}.php?Lang=zh-tw`
/// 分類：總覽 1044、一般 1115、招生 1069、活動 1111、榮譽 1112、選課 1113、
/// 徵才 1114。每頁 10 筆，第 N 頁為 `.../p/422-1000-{分類}-N.php`（頁碼在
/// 頁面 JavaScript 的 `totalPage` 裡）。
library;

import 'package:dio/dio.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/network/api_error_mapper.dart';
import '../../domain/entities/news.dart';
import '../contracts/news_api.dart';

class NptuNewsApi implements NewsApi {
  NptuNewsApi({Dio? dio}) : _dio = dio ?? _buildDio();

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
  Future<NptuNewsPage> fetch({String categoryId = '1044', int page = 1}) async {
    final String body;
    try {
      final response = await _dio.get<String>(
        AppConstants.publicNewsUrlForPage(page, categoryId: categoryId),
      );
      final data = response.data;
      if (data == null || data.isEmpty) {
        throw ServerFailure(detail: '公告網站沒有回應內容');
      }
      body = data;
    } on DioException catch (error) {
      logApiFailure(error);
      throw failureFrom(error);
    }

    final document = html_parser.parse(body);
    final table =
        document.querySelector('table.listTB') ??
        document.querySelector('#pageptlist table');
    if (table == null) {
      throw DataParseFailure(detail: '找不到公告列表，網站格式可能已變更');
    }

    final categoryLabel = _labelOf(categoryId);
    final items = <NptuNewsItem>[];
    for (final row in table.querySelectorAll('tbody tr')) {
      final cells = row.querySelectorAll('td');
      if (cells.isEmpty) continue;
      // 分類頁是「日期／標題／單位」三欄，總覽是「類別／日期／標題／單位」。
      final byField = <String, Element>{};
      for (final cell in cells) {
        final field = cell.attributes['data-th'];
        if (field != null) byField[field] = cell;
      }
      final titleCell =
          byField['標題'] ?? (cells.length >= 4 ? cells[2] : cells[1]);
      final anchor = titleCell.querySelector('a');
      final title = _clean(
        anchor?.attributes['title'] ?? anchor?.text ?? titleCell.text,
      );
      if (title.isEmpty) continue;
      // 總覽頁有自己的「類別」欄，分類頁就用目前選的分類。
      final categoryCell = byField['類別'];
      final category = categoryCell == null
          ? categoryLabel
          : _clean(categoryCell.text).replaceAll(RegExp(r'^【|】$'), '');
      items.add(
        NptuNewsItem(
          category: category.isEmpty ? categoryLabel : category,
          date: _clean(
            (byField['日期'] ?? cells[cells.length >= 4 ? 1 : 0]).text,
          ),
          title: title,
          unit: _clean((byField['公告單位'] ?? cells.last).text)
              .replaceAll(RegExp(r'^\[|\]$'), ''),
          url: _absolute(anchor?.attributes['href'] ?? ''),
        ),
      );
    }

    final total = int.tryParse(
      RegExp(r'totalPage\s*:\s*(\d+)').firstMatch(body)?.group(1) ?? '',
    );
    return NptuNewsPage(items: items, page: page, totalPages: total ?? page);
  }

  String _labelOf(String categoryId) {
    for (final category in kNewsCategories) {
      if (category.id == categoryId) return category.label;
    }
    return '公告';
  }

  String _absolute(String href) {
    if (href.isEmpty) return AppConstants.publicNewsUrl;
    if (href.startsWith('http')) return href;
    if (href.startsWith('/')) return '${AppConstants.publicSiteHost}$href';
    return '${AppConstants.publicSiteHost}/$href';
  }
}

String _clean(String raw) => raw.replaceAll(RegExp(r'\s+'), ' ').trim();
