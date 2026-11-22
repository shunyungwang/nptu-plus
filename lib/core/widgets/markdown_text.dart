/// 極簡 Markdown 檢視：只處理校務系統頁面會出現的標題、清單、表格列與段落。
library;

import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

enum _BlockKind { heading, bullet, table, paragraph }

class _Block {
  const _Block(this.kind, this.lines, {this.level = 1});

  final _BlockKind kind;
  final List<String> lines;
  final int level;
}

final RegExp _headingPattern = RegExp(r'^(#{1,6})\s+(.*)$');
final RegExp _bulletPattern = RegExp(r'^[-*]\s+(.*)$');
final RegExp _tableSeparator = RegExp(r'^\|[\s\-:|]+\|$');

/// 將 Markdown 文字排成手機可讀的段落。
///
/// 表格列以「·」串接欄位，避免在窄螢幕上擠成無法閱讀的格線。
class MarkdownText extends StatelessWidget {
  const MarkdownText(this.data, {super.key});

  final String data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final blocks = _parse(data);
    if (blocks.isEmpty) {
      return Text('沒有可顯示的內容', style: theme.textTheme.bodySmall);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var index = 0; index < blocks.length; index++) ...[
          if (index > 0)
            SizedBox(
              height: blocks[index].kind == _BlockKind.heading
                  ? AppSpacing.m
                  : AppSpacing.s,
            ),
          _build(theme, blocks[index]),
        ],
      ],
    );
  }

  Widget _build(ThemeData theme, _Block block) {
    switch (block.kind) {
      case _BlockKind.heading:
        final base = switch (block.level) {
          1 => theme.textTheme.titleMedium,
          2 => theme.textTheme.titleSmall,
          _ => theme.textTheme.bodyLarge,
        };
        return Text(
          block.lines.join(' '),
          style: base?.copyWith(fontWeight: FontWeight.w600),
        );
      case _BlockKind.bullet:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final line in block.lines)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('•', style: theme.textTheme.bodyMedium),
                    const SizedBox(width: AppSpacing.s),
                    Expanded(
                      child: Text(line, style: theme.textTheme.bodyMedium),
                    ),
                  ],
                ),
              ),
          ],
        );
      case _BlockKind.table:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final line in block.lines)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: SelectableText(line, style: theme.textTheme.bodySmall),
              ),
          ],
        );
      case _BlockKind.paragraph:
        return SelectableText(
          block.lines.join(' '),
          style: theme.textTheme.bodyMedium,
        );
    }
  }
}

List<_Block> _parse(String data) {
  final blocks = <_Block>[];
  final lines = data.split('\n');
  var index = 0;
  while (index < lines.length) {
    final line = lines[index].trim();
    if (line.isEmpty) {
      index++;
      continue;
    }

    final heading = _headingPattern.firstMatch(line);
    if (heading != null) {
      blocks.add(
        _Block(_BlockKind.heading, [
          heading.group(2)!.trim(),
        ], level: heading.group(1)!.length),
      );
      index++;
      continue;
    }

    if (_bulletPattern.hasMatch(line)) {
      final items = <String>[];
      while (index < lines.length) {
        final match = _bulletPattern.firstMatch(lines[index].trim());
        if (match == null) break;
        items.add(match.group(1)!.trim());
        index++;
      }
      blocks.add(_Block(_BlockKind.bullet, items));
      continue;
    }

    if (line.startsWith('|') && line.endsWith('|')) {
      final rows = <String>[];
      while (index < lines.length) {
        final current = lines[index].trim();
        if (!current.startsWith('|') || !current.endsWith('|')) break;
        index++;
        if (_tableSeparator.hasMatch(current)) continue;
        final cells = current
            .substring(1, current.length - 1)
            .split('|')
            .map((cell) => cell.trim())
            .where((cell) => cell.isNotEmpty)
            .toList();
        if (cells.isEmpty) continue;
        rows.add(cells.join(' · '));
      }
      if (rows.isNotEmpty) blocks.add(_Block(_BlockKind.table, rows));
      continue;
    }

    final paragraph = <String>[];
    while (index < lines.length) {
      final current = lines[index].trim();
      if (current.isEmpty ||
          _headingPattern.hasMatch(current) ||
          _bulletPattern.hasMatch(current) ||
          (current.startsWith('|') && current.endsWith('|'))) {
        break;
      }
      paragraph.add(current);
      index++;
    }
    blocks.add(_Block(_BlockKind.paragraph, paragraph));
  }
  return blocks;
}
