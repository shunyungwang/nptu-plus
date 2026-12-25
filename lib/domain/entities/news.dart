/// 學校公開公告的資料型別。
library;

/// 公告分類（標籤 + 校方頁面的分類編號）。
class NewsCategory {
  const NewsCategory(this.label, this.id);

  final String label;
  final String id;
}

const List<NewsCategory> kNewsCategories = [
  NewsCategory('總覽', '1044'),
  NewsCategory('一般', '1115'),
  NewsCategory('招生', '1069'),
  NewsCategory('活動', '1111'),
  NewsCategory('榮譽', '1112'),
  NewsCategory('選課', '1113'),
  NewsCategory('徵才', '1114'),
];

/// 一筆學校公告。
class NptuNewsItem {
  const NptuNewsItem({
    required this.category,
    required this.date,
    required this.title,
    required this.unit,
    required this.url,
  });

  final String category;
  final String date;
  final String title;
  final String unit;
  final String url;

  /// `2026-11-21` → `11/21`（無法解析時原樣回傳）。
  String get shortDate {
    final match = RegExp(r'(\d{2,4})[-/](\d{1,2})[-/](\d{1,2})')
        .firstMatch(date);
    if (match == null) return date;
    return '${match.group(2)!.padLeft(2, '0')}/${match.group(3)!.padLeft(2, '0')}';
  }

  /// `2026`（無法解析時空字串）。
  String get year =>
      RegExp(r'^(\d{2,4})[-/]\d{1,2}[-/]\d{1,2}').firstMatch(date)?.group(1) ??
      '';

  Map<String, String> toMap() => {
    'title': title,
    'date': date,
    'unit': unit,
    'category': category,
    'url': url,
  };
}

/// 一頁公告。
class NptuNewsPage {
  const NptuNewsPage({
    required this.items,
    required this.page,
    required this.totalPages,
  });

  final List<NptuNewsItem> items;
  final int page;
  final int totalPages;

  bool get hasMore => page < totalPages;
}
