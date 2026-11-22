/// 公告：爬取學校公開公告網站（校務 API 沒有公告資料）。
///
/// 依校方網站的分類：總覽、一般、招生、活動、榮譽、選課、徵才。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_surfaces.dart';
import '../../data/datasources/nptu_news_api.dart';
import '../student_data_providers.dart';

class AnnouncementsPage extends ConsumerStatefulWidget {
  const AnnouncementsPage({super.key});

  @override
  ConsumerState<AnnouncementsPage> createState() => _AnnouncementsPageState();
}

/// 單一分類已載入的內容。
class _CategoryData {
  _CategoryData({
    required this.items,
    required this.page,
    required this.totalPages,
  });

  final List<NptuNewsItem> items;
  final int page;
  final int totalPages;
}

class _AnnouncementsPageState extends ConsumerState<AnnouncementsPage> {
  static const String _defaultCategory = '1044';

  String _categoryId = _defaultCategory;
  final Map<String, _CategoryData> _cache = {};
  String? _error;
  bool _loading = false;
  bool _loadingMore = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  _CategoryData? get _current => _cache[_categoryId];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('公告'),
        actions: [
          IconButton(
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
            tooltip: '重新載入',
          ),
          IconButton(
            onPressed: () => _open(
              context,
              AppConstants.publicNewsUrlForPage(1, categoryId: _categoryId),
              fallback: '已複製公告網址',
            ),
            icon: const Icon(Icons.open_in_new),
            tooltip: '開啟公告網站',
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    final current = _current;
    if (_loading && current == null) {
      return Column(
        children: [
          _CategoryBar(categoryId: _categoryId, onPick: _pickCategory),
          const Expanded(child: AppLoadingView(message: '正在載入公告')),
        ],
      );
    }
    if (_error != null && current == null) {
      return Column(
        children: [
          _CategoryBar(categoryId: _categoryId, onPick: _pickCategory),
          Expanded(
            child: AppErrorView(message: _error!, onRetry: _load),
          ),
        ],
      );
    }
    final items = current?.items ?? const <NptuNewsItem>[];
    return Column(
      children: [
        _CategoryBar(categoryId: _categoryId, onPick: _pickCategory),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: items.isEmpty && !_loading
                ? ListView(
                    children: const [
                      SizedBox(height: 80),
                      AppEmptyView(
                        icon: Icons.campaign_outlined,
                        title: '此分類目前沒有公告',
                        message: '可切換其他分類，或下拉重新整理。',
                      ),
                    ],
                  )
                : ListView(
                    padding: AppDimensions.pageInsets,
                    children: [
                      AppSectionHeader(
                        title: _categoryLabel(_categoryId),
                        caption: current == null || current.totalPages <= 1
                            ? (items.isEmpty ? null : '${items.length} 則')
                            : '第 ${current.page}/${current.totalPages} 頁',
                      ),
                      AppCard(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xs,
                        ),
                        child: Column(
                          children: [
                            for (
                              var index = 0;
                              index < items.length;
                              index++
                            ) ...[
                              if (index > 0) const Divider(height: 1),
                              _NewsRow(
                                item: items[index],
                                showCategory: _categoryId == _defaultCategory,
                                onTap: () => _open(context, items[index].url),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppDimensions.sectionGap),
                      if (current != null && current.page < current.totalPages)
                        Center(
                          child: OutlinedButton.icon(
                            onPressed: _loadingMore ? null : _loadMore,
                            icon: _loadingMore
                                ? const SizedBox.square(
                                    dimension: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.expand_more),
                            label: Text(_loadingMore ? '載入中…' : '載入更多'),
                          ),
                        ),
                      if (_error != null) ...[
                        const SizedBox(height: AppSpacing.s),
                        Center(
                          child: Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Future<void> _pickCategory(String id) async {
    if (id == _categoryId) return;
    setState(() {
      _categoryId = id;
      _error = null;
    });
    if (_cache.containsKey(id)) return;
    await _load();
  }

  Future<void> _load() async {
    final id = _categoryId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref.read(newsApiProvider).fetch(categoryId: id);
      if (!mounted) return;
      setState(() {
        _cache[id] = _CategoryData(
          items: page.items,
          page: page.page,
          totalPages: page.totalPages,
        );
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    final id = _categoryId;
    final current = _cache[id];
    if (current == null) return;
    setState(() {
      _loadingMore = true;
      _error = null;
    });
    try {
      final page = await ref
          .read(newsApiProvider)
          .fetch(categoryId: id, page: current.page + 1);
      if (!mounted) return;
      setState(() {
        _cache[id] = _CategoryData(
          items: [...current.items, ...page.items],
          page: page.page,
          totalPages: page.totalPages,
        );
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  String _categoryLabel(String id) {
    for (final category in kNewsCategories) {
      if (category.id == id) return '${category.label}公告';
    }
    return '公告';
  }

  String _message(Object error) =>
      error is Failure ? error.message : '公告載入失敗，請稍後再試。';

  Future<void> _open(
    BuildContext context,
    String url, {
    String fallback = '無法開啟連結，已複製網址',
  }) async {
    final uri = Uri.tryParse(url);
    var opened = false;
    if (uri != null) {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        opened = false;
      }
    }
    if (opened || !context.mounted) return;
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$fallback：$url')));
  }
}

/// 分類選擇列（總覽／一般／招生／活動／榮譽／選課／徵才）。
class _CategoryBar extends StatelessWidget {
  const _CategoryBar({required this.categoryId, required this.onPick});

  final String categoryId;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.l),
        children: [
          for (final category in kNewsCategories)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: Center(
                child: ChoiceChip(
                  label: Text(category.label),
                  selected: category.id == categoryId,
                  showCheckmark: false,
                  onSelected: (_) => onPick(category.id),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NewsRow extends StatelessWidget {
  const _NewsRow({
    required this.item,
    required this.onTap,
    this.showCategory = false,
  });

  final NptuNewsItem item;
  final VoidCallback onTap;
  final bool showCategory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasDate = item.shortDate.isNotEmpty;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.cardPadding,
          vertical: AppSpacing.m,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasDate) ...[
              SizedBox(
                width: 52,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.shortDate,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (item.year.isNotEmpty)
                      Text(item.year, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (showCategory && item.category.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.s,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: Text(
                            item.category,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                      ],
                      Expanded(
                        child: Text(
                          item.unit,
                          style: theme.textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Icon(
              Icons.chevron_right,
              size: AppDimensions.iconSmall,
              color: theme.colorScheme.outline,
            ),
          ],
        ),
      ),
    );
  }
}
