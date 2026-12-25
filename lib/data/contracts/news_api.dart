/// 學校公開公告 API 介面（data 層，正式版由 NptuNewsApi 實作）。
library;

import '../../domain/entities/news.dart';

abstract class NewsApi {
  /// 取得指定分類與頁碼的公告列表。
  Future<NptuNewsPage> fetch({String categoryId = '1044', int page = 1});
}
