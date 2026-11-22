/// 單一校務功能頁：把校方 Web Forms 頁面解析成原生表單、按鈕與資料卡片。
///
/// 版面刻意做成「App 原生」而不是網頁：
/// - 資料不再是一大張表格，而是一筆一張紀錄卡，列自己的操作按鈕放在卡片裡。
/// - 勾選框改成可點選的標籤，表格內的勾選框會標出是哪一列。
/// - 主要動作固定在底部，捲到哪裡都按得到。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/errors/failures.dart';
import '../../core/network/providers.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_surfaces.dart';
import '../../data/datasources/webforms_module_api.dart';
import '../../data/parsers/field_labels.dart';

class PortalModulePage extends ConsumerStatefulWidget {
  const PortalModulePage({super.key, required this.title, required this.url});

  final String title;
  final String url;

  @override
  ConsumerState<PortalModulePage> createState() => _PortalModulePageState();
}

class _PortalModulePageState extends ConsumerState<PortalModulePage> {
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, String> _selects = {};
  final Map<String, bool> _checked = {};

  ModulePage? _page;
  String? _error;
  bool _busy = false;

  WebFormsModuleApi get _api => ref.read(moduleApiProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _controllers.clear();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      final page = await _api.load(widget.url);
      if (!mounted) return;
      _applyPage(page);
    } on Failure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (_) {
      if (mounted) setState(() => _error = '頁面載入失敗，請稍後再試。');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _applyPage(ModulePage page) {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _controllers.clear();
    _selects.clear();
    _checked.clear();
    for (final control in page.controls) {
      if (control.isRadio) {
        if (control.checked) _selects[control.name] = control.value;
      } else if (control.isCheckbox) {
        _checked[control.name] = control.checked;
      } else if (control.isSelect) {
        _selects[control.name] = control.value;
      } else {
        _controllers[control.name] = TextEditingController(text: control.value);
      }
    }
    setState(() {
      _page = page;
      _error = null;
    });
  }

  Map<String, String> _values() {
    final values = <String, String>{};
    for (final control in _page?.controls ?? const <ModuleControl>[]) {
      // 瀏覽器不會送出停用的欄位。
      if (control.disabled) continue;
      if (control.isRadio) {
        if (_selects[control.name] == control.value) {
          values[control.name] = control.value;
        }
      } else if (control.isCheckbox) {
        if (_checked[control.name] == true) {
          values[control.name] = control.value.isEmpty ? 'on' : control.value;
        }
      } else if (control.isSelect) {
        values[control.name] = _selects[control.name] ?? control.value;
      } else {
        values[control.name] =
            _controllers[control.name]?.text ?? control.value;
      }
    }
    return values;
  }

  Future<void> _submit({
    ModuleAction? action,
    String? eventTarget,
    String? eventArgument,
    String? successHint,
  }) async {
    final page = _page;
    if (page == null || _busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final next = await _api.submit(
        page: page,
        values: _values(),
        action: action,
        eventTarget: eventTarget,
        eventArgument: eventArgument,
      );
      if (!mounted) return;
      _applyPage(next);
      if (action?.isReport == true) {
        final link = next.reportUrl;
        if (link != null &&
            await launchUrl(
              Uri.parse(link),
              mode: LaunchMode.externalApplication,
            )) {
          return;
        }
        if (mounted) {
          setState(
            () => _error = next.notice.isNotEmpty
                ? next.notice
                : '校方尚未產生報表，請確認查詢條件後再試。',
          );
        }
        return;
      }
      final message = next.notice.isNotEmpty ? next.notice : successHint;
      if (message != null && message.isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } on Failure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (_) {
      if (mounted) setState(() => _error = '送出失敗，請稍後再試。');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = _page;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
        ),
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh),
            tooltip: '重新載入',
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: page == null
          ? (_error == null
                ? const AppLoadingView(message: '正在載入頁面')
                : AppErrorView(message: _error!, onRetry: _load))
          : Column(
              children: [
                if (_busy) const LinearProgressIndicator(minHeight: 2),
                Expanded(child: _content(context, page)),
                if (page.actions.isNotEmpty)
                  _ActionBar(
                    actions: page.actions,
                    busy: _busy,
                    onTap: (action) => _submit(action: action),
                  ),
              ],
            ),
    );
  }

  Widget _content(BuildContext context, ModulePage page) {
    final theme = Theme.of(context);
    final enabled = page.controls.where((control) => !control.disabled);
    final fields = enabled.where((control) => !control.isCheckbox).toList();
    final checks = enabled
        .where((control) => control.isCheckbox && !control.isRadio)
        .toList();
    final radioGroups = <String, List<ModuleControl>>{};
    for (final control in enabled.where((control) => control.isRadio)) {
      radioGroups.putIfAbsent(control.name, () => []).add(control);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.pagePadding,
        AppSpacing.m,
        AppDimensions.pagePadding,
        AppSpacing.xl,
      ),
      children: [
        if (_error != null) ...[
          _Banner(
            icon: Icons.error_outline,
            text: _error!,
            color: theme.colorScheme.error,
          ),
          const SizedBox(height: AppSpacing.m),
        ],
        if (page.notice.isNotEmpty) ...[
          _Banner(
            icon: Icons.check_circle_outline,
            text: page.notice,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: AppSpacing.m),
        ],
        for (final table in page.tables) ...[
          if (table.isSchedule) ...[
            const AppSectionHeader(title: '上課時間表'),
            _ScheduleCard(table: table),
          ] else ...[
            AppSectionHeader(
              title: page.tables.length > 1 ? '資料' : '查詢結果',
              caption: table.isEmpty ? null : '${table.rows.length} 筆',
            ),
            if (table.isEmpty)
              const AppCard(
                child: AppEmptyView(
                  icon: Icons.inbox_outlined,
                  title: '目前沒有資料',
                  message: '變更條件後按下方按鈕重新查詢。',
                ),
              )
            else
              for (var index = 0; index < table.rows.length; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s),
                  child: _RecordCard(
                    table: table,
                    values: table.rows[index],
                    actions: table.actionsAt(index),
                    onAction: (action) => _submit(
                      action: action,
                      successHint: '已送出「${action.label}」',
                    ),
                  ),
                ),
          ],
          const SizedBox(height: AppDimensions.sectionGap),
        ],
        if (checks.isNotEmpty) ...[
          const AppSectionHeader(title: '勾選項目'),
          AppCard(
            child: Wrap(
              spacing: AppSpacing.s,
              runSpacing: AppSpacing.xs,
              children: [
                for (final control in checks)
                  FilterChip(
                    label: Text(control.label),
                    selected: _checked[control.name] ?? false,
                    onSelected: _busy
                        ? null
                        : (selected) =>
                              setState(() => _checked[control.name] = selected),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.sectionGap),
        ],
        for (final group in radioGroups.entries) ...[
          AppSectionHeader(title: resolveFieldLabel(group.key, '')),
          AppCard(
            child: Wrap(
              spacing: AppSpacing.s,
              runSpacing: AppSpacing.xs,
              children: [
                for (final option in group.value)
                  ChoiceChip(
                    label: Text(option.label),
                    selected: _selects[group.key] == option.value,
                    onSelected: _busy
                        ? null
                        : (_) => setState(
                            () => _selects[group.key] = option.value,
                          ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.sectionGap),
        ],
        if (fields.isNotEmpty) ...[
          const AppSectionHeader(title: '填寫欄位'),
          AppCard(
            child: Column(
              children: [
                for (var index = 0; index < fields.length; index++) ...[
                  _controlField(fields[index]),
                  if (index < fields.length - 1)
                    const SizedBox(height: AppSpacing.m),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.sectionGap),
        ],
        if (page.hasReportActions)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.m),
            child: Text(
              '報表列印（PDF）會由校方產生後，以系統預設程式開啟。',
              style: theme.textTheme.bodySmall,
            ),
          ),
        if (page.fallbackMarkdown.isNotEmpty)
          AppCard(child: Text(page.fallbackMarkdown)),
        const SizedBox(height: AppSpacing.m),
        Center(child: Text('內容來自校務資訊系統', style: theme.textTheme.bodySmall)),
      ],
    );
  }

  Widget _controlField(ModuleControl control) {
    final theme = Theme.of(context);
    if (control.isSelect) {
      final options = control.options
          .where((option) => option.label.isNotEmpty || option.value.isNotEmpty)
          .toList();
      final current = _selects[control.name];
      final hasCurrent = options.any((option) => option.value == current);
      return DropdownButtonFormField<String>(
        initialValue: hasCurrent ? current : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: control.label, isDense: true),
        hint: const Text('請選擇'),
        items: [
          for (final option in options)
            DropdownMenuItem(
              value: option.value,
              child: Text(
                option.label.isEmpty ? option.value : option.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: _busy
            ? null
            : (value) {
                if (value == null) return;
                setState(() => _selects[control.name] = value);
                final target = control.postbackTarget;
                if (target != null && target.isNotEmpty) {
                  _submit(
                    eventTarget: target,
                    eventArgument: control.eventArgument,
                  );
                }
              },
      );
    }

    if (control.readOnly && !_looksLikeDate(control)) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(control.label, style: theme.textTheme.bodySmall),
          ),
          Expanded(
            child: SelectableText(
              control.value.isEmpty ? '—' : control.value,
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      );
    }

    return TextField(
      controller: _controllers[control.name],
      enabled: !_busy,
      obscureText: control.isPassword,
      maxLines: control.isTextArea ? 3 : 1,
      keyboardType: switch (control.type) {
        'date' => TextInputType.datetime,
        'number' => TextInputType.number,
        _ => TextInputType.text,
      },
      decoration: InputDecoration(
        labelText: control.required ? '${control.label} *' : control.label,
        hintText: control.type == 'date' ? '格式 YYYY/MM/DD' : null,
        isDense: true,
      ),
    );
  }
}

bool _looksLikeDate(ModuleControl control) =>
    control.type == 'date' ||
    RegExp(r'日期|時間|生日').hasMatch(control.label) ||
    RegExp(r'^\d{4}[/-]\d{1,2}[/-]\d{1,2}').hasMatch(control.value);

bool _primaryAction(String label) =>
    RegExp(r'查詢|送出|儲存|存檔|確定|申請|新增|計算|登入|上傳|投票|填寫').hasMatch(label);

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.text, required this.color});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: AppDimensions.iconSmall, color: color),
          const SizedBox(width: AppSpacing.s),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// 一筆資料：第一欄當標題，其餘以「欄位／值」列出，列自己的動作放在卡片內。
class _RecordCard extends StatelessWidget {
  const _RecordCard({
    required this.table,
    required this.values,
    required this.actions,
    required this.onAction,
  });

  final ModuleTable table;
  final List<String> values;
  final List<ModuleAction> actions;
  final ValueChanged<ModuleAction> onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final headers = table.headers;
    String valueAt(int index) => index < values.length ? values[index] : '';

    var titleIndex = 0;
    for (var index = 0; index < values.length; index++) {
      if (values[index].isNotEmpty) {
        titleIndex = index;
        break;
      }
    }
    final title = valueAt(titleIndex);
    final details = <(String, String)>[];
    for (var index = 0; index < values.length; index++) {
      if (index == titleIndex) continue;
      final value = values[index];
      if (value.isEmpty) continue;
      final label = index < headers.length && headers[index].isNotEmpty
          ? headers[index]
          : '欄位 ${index + 1}';
      details.add((label, value));
    }

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.cardPadding,
        vertical: AppSpacing.m,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title.isEmpty ? '—' : title, style: theme.textTheme.titleSmall),
          if (details.isNotEmpty) const SizedBox(height: AppSpacing.xs),
          for (final detail in details)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 76,
                    child: Text(
                      detail.$1,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    child: SelectableText(
                      detail.$2,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          if (actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Wrap(
                spacing: AppSpacing.xs,
                children: [
                  for (final action in actions)
                    TextButton(
                      onPressed: () => onAction(action),
                      child: Text(action.label),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 節次 × 星期的課表格（不是一筆一筆的紀錄，用表格呈現才看得懂）。
class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({required this.table});

  final ModuleTable table;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall;
    return AppCard(
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 36,
          dataRowMinHeight: 32,
          dataRowMaxHeight: 40,
          horizontalMargin: AppDimensions.cardPadding,
          columnSpacing: AppSpacing.m,
          columns: [
            for (final header in table.headers)
              DataColumn(
                label: Text(
                  header,
                  style: style?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
          ],
          rows: [
            for (final row in table.rows)
              DataRow(
                cells: [
                  for (var index = 0; index < table.headers.length; index++)
                    DataCell(
                      Text(index < row.length ? row[index] : '', style: style),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.actions,
    required this.busy,
    required this.onTap,
  });

  final List<ModuleAction> actions;
  final bool busy;
  final ValueChanged<ModuleAction> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.pagePadding,
            vertical: AppSpacing.s,
          ),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: AppSpacing.s,
                  runSpacing: AppSpacing.s,
                  children: [
                    for (final action in actions)
                      _primaryAction(action.label)
                          ? FilledButton(
                              onPressed: busy ? null : () => onTap(action),
                              child: Text(action.label),
                            )
                          : OutlinedButton(
                              onPressed: busy ? null : () => onTap(action),
                              child: Text(action.label),
                            ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
