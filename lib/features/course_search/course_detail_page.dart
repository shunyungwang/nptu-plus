/// 課程大綱：對應 A0428S 查詢結果點科目名稱後的 A0511A1 課程資訊頁。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_surfaces.dart';
import '../../data/datasources/rwd_course_search_api.dart';
import '../shell/app_back_button.dart';
import '../student_data_providers.dart';

class CourseDetailPage extends ConsumerWidget {
  const CourseDetailPage({
    super.key,
    required this.openId,
    this.title = '',
    this.code = '',
    this.teacher = '',
    this.className = '',
  });

  /// 課程查詢結果帶來的識別值；從課表進來時為空，改用 [code] 查詢。
  final String openId;
  final String title;
  final String code;
  final String teacher;
  final String className;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CourseLookup lookup = (
      code: code,
      name: title,
      teacher: teacher,
      className: className,
    );
    final byLookup = openId.isEmpty;
    final provider = byLookup
        ? courseSyllabusProvider(lookup)
        : courseDetailProvider(openId);
    final detail = ref.watch(provider);
    void reload() => ref.invalidate(provider);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('課程大綱'),
        leading: const AppBackButton(),
        actions: [
          IconButton(
            onPressed: reload,
            icon: const Icon(Icons.refresh),
            tooltip: '重新載入',
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: detail.when(
        loading: () =>
            AppLoadingView(message: byLookup ? '正在查詢課程大綱' : '正在載入課程資訊'),
        error: (error, _) => AppErrorView(message: '$error', onRetry: reload),
        data: (sections) {
          if (sections.isEmpty) {
            return const AppEmptyView(
              icon: Icons.info_outline,
              title: '此課程沒有任何資料',
            );
          }
          return ListView(
            padding: AppDimensions.pageInsets,
            children: [
              if (title.isNotEmpty) ...[
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.m),
              ],
              for (final section in sections) ...[
                _SectionCard(section: section),
                const SizedBox(height: AppSpacing.m),
              ],
              Center(
                child: Text(
                  '資料來自校務行政系統公開資訊，實際異動以學校公告為準',
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.section});

  final CourseDetailSection section;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: EdgeInsets.zero,
      clip: true,
      child: ExpansionTile(
        key: PageStorageKey<String>('course-section-${section.title}'),
        // 只有「課程資訊」預設展開，其餘欄位收折。
        initiallyExpanded: section.title == '課程資訊',
        maintainState: true,
        tilePadding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.cardPadding,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(
          AppDimensions.cardPadding,
          0,
          AppDimensions.cardPadding,
          AppDimensions.cardPadding,
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        backgroundColor: Colors.transparent,
        collapsedBackgroundColor: Colors.transparent,
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: theme.colorScheme.onSurfaceVariant,
        collapsedIconColor: theme.colorScheme.onSurfaceVariant,
        title: Text(
          section.title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        children: [_content(theme)],
      ),
    );
  }

  Widget _content(ThemeData theme) {
    final content = section.content.replaceAll('\r\n', '\n').trim();
    final fields = _isKeyValueSection(section.title)
        ? _parseFields(content)
        : null;
    if (content.isEmpty) {
      return Text('沒有資訊', style: theme.textTheme.bodySmall);
    }
    if (fields == null) {
      return SelectableText(
        content,
        style: theme.textTheme.bodyMedium?.copyWith(height: 1.6),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in fields)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 96,
                  child: Text(entry.key, style: theme.textTheme.bodySmall),
                ),
                const SizedBox(width: AppSpacing.s),
                Expanded(
                  child: SelectableText(
                    entry.value,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  bool _isKeyValueSection(String title) => title == '課程資訊' || title == '授課語言';

  /// `課程資訊` 是「標籤: 值」逐行排列的內容。
  List<MapEntry<String, String>> _parseFields(String content) {
    final entries = <MapEntry<String, String>>[];
    for (final line in content.split('\n')) {
      final text = line.trim();
      if (text.isEmpty) continue;
      final index = text.indexOf(':');
      if (index <= 0 || index == text.length - 1) {
        entries.add(MapEntry('', text));
        continue;
      }
      entries.add(
        MapEntry(
          text.substring(0, index).trim(),
          text.substring(index + 1).trim(),
        ),
      );
    }
    return entries;
  }
}
