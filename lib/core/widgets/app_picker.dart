/// 單選欄位：與「課程查詢」相同的樣式。
///
/// 外觀是帶浮動標籤的輸入框＋向下箭頭，點一下從底部彈出選項清單，
/// 已選項目以主色與勾號標示。學期、選課階段等下拉選單都用這個元件。
library;

import 'package:flutter/material.dart';

import '../theme/app_dimensions.dart';
import '../theme/app_spacing.dart';

/// 一個選項。
class AppPickerOption<T> {
  const AppPickerOption(this.value, this.label);

  final T value;
  final String label;
}

class AppPickerField<T> extends StatelessWidget {
  const AppPickerField({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.sheetTitle,
    this.enabled = true,
  });

  final String label;
  final List<AppPickerOption<T>> options;
  final T? value;
  final ValueChanged<T> onChanged;

  /// 底部選單的標題；預設與 [label] 相同。
  final String? sheetTitle;
  final bool enabled;

  String get _currentLabel {
    for (final option in options) {
      if (option.value == value) return option.label.trim();
    }
    return options.isEmpty ? '' : options.first.label.trim();
  }

  Future<void> _pick(BuildContext context) async {
    if (options.isEmpty) return;
    final picked = await showModalBottomSheet<AppPickerOption<T>>(
      context: context,
      showDragHandle: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.6,
      ),
      builder: (context) => _PickerSheet<T>(
        title: sheetTitle ?? label,
        options: options,
        value: value,
      ),
    );
    if (picked != null && picked.value != value) onChanged(picked.value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: '$label：$_currentLabel',
      child: InkWell(
        onTap: enabled ? () => _pick(context) : null,
        borderRadius: BorderRadius.circular(8),
        child: InputDecorator(
          decoration: InputDecoration(labelText: label, enabled: enabled),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _currentLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              Icon(
                Icons.expand_more,
                size: AppDimensions.iconSmall,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickerSheet<T> extends StatelessWidget {
  const _PickerSheet({
    required this.title,
    required this.options,
    required this.value,
  });

  final String title;
  final List<AppPickerOption<T>> options;
  final T? value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.cardPadding,
              0,
              AppDimensions.cardPadding,
              AppSpacing.s,
            ),
            child: Text(title, style: theme.textTheme.titleSmall),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: [
                for (final option in options)
                  _PickerTile(
                    label: option.label.trim(),
                    selected: option.value == value,
                    onTap: () => Navigator.pop(context, option),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      dense: true,
      selected: selected,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.cardPadding,
      ),
      title: Text(
        label,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: selected ? theme.colorScheme.primary : null,
          fontWeight: selected ? FontWeight.w600 : null,
        ),
      ),
      trailing: selected
          ? const Icon(Icons.check, size: AppDimensions.iconSmall)
          : null,
      onTap: onTap,
    );
  }
}
