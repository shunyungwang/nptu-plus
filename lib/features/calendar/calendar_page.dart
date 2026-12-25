/// 行事曆：以原生月曆呈現課務組公開的每月活動。
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/student_data_providers.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_surfaces.dart';
import '../../domain/entities/campus_calendar.dart';
import '../widgets/widget_bridge.dart';

class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key, this.now});

  /// 固定「今天」用；正式執行時為 null，代表取系統時間。
  final DateTime? now;

  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  NptuCalendarData? _data;
  String? _error;
  bool _loading = false;

  late DateTime _month;
  DateTime? _selectedDay;
  List<NptuCalendarEvent> _events = const [];
  bool _monthLoading = false;
  String? _monthError;

  @override
  void initState() {
    super.initState();
    final now = widget.now ?? DateTime.now();
    _month = DateTime(now.year, now.month);
    _selectedDay = DateTime(now.year, now.month, now.day);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('行事曆'),
        actions: [
          IconButton(
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
            tooltip: '重新載入',
          ),
          IconButton(
            onPressed: () => _open(
              context,
              AppConstants.calendarSiteUrl,
              fallback: '已複製行事曆網址',
            ),
            icon: const Icon(Icons.open_in_new),
            tooltip: '開啟行事曆網站',
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    final data = _data;
    if (data == null) {
      return _error == null
          ? const AppLoadingView(message: '正在載入行事曆')
          : AppErrorView(message: _error!, onRetry: _load);
    }

    final today = widget.now ?? DateTime.now();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: AppDimensions.pageInsets,
        children: [
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          if (_selectedDay != null) ...[
            _DayTable(day: _selectedDay!, events: _events),
            const SizedBox(height: AppDimensions.sectionGap),
          ],
          _MonthHeader(
            month: _month,
            loading: _loading || _monthLoading,
            onPrevious: () => _changeMonth(-1),
            onNext: () => _changeMonth(1),
          ),
          const SizedBox(height: AppSpacing.s),
          _MonthGrid(
            month: _month,
            events: _events,
            today: today,
            selectedDay: _selectedDay,
            onSelect: _selectDay,
          ),
          if (_monthLoading) const LinearProgressIndicator(minHeight: 2),
          if (_monthError != null) ...[
            const SizedBox(height: AppSpacing.s),
            AppCard(
              child: Text(
                _monthError!,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ],
          const SizedBox(height: AppDimensions.sectionGap),
          Center(
            child: Text(
              '資料來自國立屏東大學課務組，以校方公告為準',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ref.read(calendarApiProvider).fetch();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
      await _loadMonth(data);
    } on Failure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (_) {
      if (mounted) setState(() => _error = '行事曆載入失敗，請稍後再試。');
    } finally {
      if (mounted && _loading) setState(() => _loading = false);
    }
  }

  Future<void> _loadMonth(NptuCalendarData data) async {
    if (!data.hasCalendar) {
      if (mounted) {
        setState(() => _monthError = '找不到互動行事曆資料來源，請稍後再試。');
      }
      return;
    }
    if (_monthLoading) return;

    setState(() {
      _monthLoading = true;
      _monthError = null;
    });
    try {
      final events = await ref
          .read(calendarApiProvider)
          .fetchMonth(
            callbackUrl: data.callbackUrl,
            referer: data.interactiveUrl,
            month: _month,
          );
      if (!mounted) return;
      setState(() => _events = events);
      final now = widget.now ?? DateTime.now();
      if (_month.year == now.year && _month.month == now.month) {
        unawaited(_saveToWidget(events));
      }
    } on Failure catch (failure) {
      if (mounted) setState(() => _monthError = failure.message);
    } catch (_) {
      if (mounted) setState(() => _monthError = '活動載入失敗，請稍後再試。');
    } finally {
      if (mounted) setState(() => _monthLoading = false);
    }
  }

  Future<void> _saveToWidget(List<NptuCalendarEvent> events) async {
    try {
      await WidgetBridge.saveCalendar(month: _month, events: events);
    } catch (_) {
      // 桌面小工具不是必要功能；沒有原生頻道時不影響行事曆頁。
    }
  }

  Future<void> _changeMonth(int delta) async {
    if (_monthLoading) return;
    final next = DateTime(_month.year, _month.month + delta);
    final now = widget.now ?? DateTime.now();
    final isCurrentMonth = next.year == now.year && next.month == now.month;
    setState(() {
      _month = next;
      _selectedDay = isCurrentMonth
          ? DateTime(now.year, now.month, now.day)
          : DateTime(next.year, next.month, 1);
      _events = const [];
      _monthError = null;
    });
    final data = _data;
    if (data != null) await _loadMonth(data);
  }

  void _selectDay(DateTime day) {
    setState(() => _selectedDay = day);
  }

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

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.month,
    required this.loading,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final bool loading;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: loading ? null : onPrevious,
          icon: const Icon(Icons.chevron_left),
          tooltip: '上個月',
        ),
        Expanded(
          child: Text(
            '${month.year} 年 ${month.month} 月',
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
        ),
        IconButton(
          onPressed: loading ? null : onNext,
          icon: const Icon(Icons.chevron_right),
          tooltip: '下個月',
        ),
      ],
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.events,
    required this.today,
    required this.selectedDay,
    required this.onSelect,
  });

  final DateTime month;
  final List<NptuCalendarEvent> events;
  final DateTime today;
  final DateTime? selectedDay;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final first = DateTime(month.year, month.month);
    final days = DateTime(month.year, month.month + 1, 0).day;
    final leading = first.weekday - 1;
    final cells = ((leading + days + 6) ~/ 7) * 7;
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: Column(
        children: [
          Row(
            children: [
              for (final weekday in weekdays)
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        weekday,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          for (var weekStart = 0; weekStart < cells; weekStart += 7)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var offset = 0; offset < 7; offset++)
                    Expanded(
                      child: _DayCell(
                        date: _dateAt(
                          month,
                          weekStart + offset - leading + 1,
                          days,
                        ),
                        events: events,
                        today: today,
                        selectedDay: selectedDay,
                        onSelect: onSelect,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.events,
    required this.today,
    required this.selectedDay,
    required this.onSelect,
  });

  final DateTime? date;
  final List<NptuCalendarEvent> events;
  final DateTime today;
  final DateTime? selectedDay;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final day = date;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isToday = day != null && _sameDay(day, today);
    final selected =
        day != null && selectedDay != null && _sameDay(selectedDay!, day);
    final dayEvents = day == null
        ? const <NptuCalendarEvent>[]
        : events.where((event) => event.occursOn(day)).toList();

    return GestureDetector(
      onTap: day == null ? null : () => onSelect(day),
      child: Container(
        constraints: const BoxConstraints(minHeight: 78),
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primaryContainer
              : isToday
              ? scheme.surfaceContainerHigh
              : scheme.surface,
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 1.5 : 0.5,
          ),
        ),
        child: day == null
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${day.day}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: selected || isToday ? scheme.primary : null,
                      fontWeight: selected || isToday ? FontWeight.w700 : null,
                    ),
                  ),
                  for (final event in dayEvents) ...[
                    const SizedBox(height: 2),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 2,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? scheme.surface
                            : scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        event.title,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          height: 1.2,
                          color: selected
                              ? scheme.primary
                              : scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

class _DayTable extends StatelessWidget {
  const _DayTable({required this.day, required this.events});

  final DateTime day;
  final List<NptuCalendarEvent> events;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final visible = events.where((event) => event.occursOn(day)).toList();
    visible.sort((a, b) => a.firstDay.compareTo(b.firstDay));
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionHeader(
          title: '${day.month}/${day.day}（${weekdays[day.weekday - 1]}）活動',
          caption: visible.isEmpty ? null : '共 ${visible.length} 筆',
        ),
        AppCard(
          key: const Key('calendar-day-table'),
          clip: true,
          padding: EdgeInsets.zero,
          child: visible.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(AppDimensions.cardPadding),
                  child: Text('這一天沒有活動。', style: theme.textTheme.bodySmall),
                )
              : Table(
                  columnWidths: const {
                    0: FlexColumnWidth(3),
                    1: FlexColumnWidth(2),
                  },
                  border: TableBorder(
                    horizontalInside: BorderSide(
                      color: scheme.outlineVariant,
                      width: 0.5,
                    ),
                  ),
                  children: [
                    TableRow(
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHigh,
                      ),
                      children: const [
                        _TableCell(text: '活動', header: true),
                        _TableCell(text: '日期', header: true),
                      ],
                    ),
                    for (final event in visible)
                      TableRow(
                        children: [
                          _TableCell(text: event.title),
                          _TableCell(text: event.dateLabel),
                        ],
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _TableCell extends StatelessWidget {
  const _TableCell({required this.text, this.header = false});

  final String text;
  final bool header;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s,
        vertical: AppSpacing.s,
      ),
      child: Text(
        text,
        style: header
            ? theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700)
            : theme.textTheme.bodySmall,
      ),
    );
  }
}

DateTime? _dateAt(DateTime month, int day, int daysInMonth) {
  if (day < 1 || day > daysInMonth) return null;
  return DateTime(month.year, month.month, day);
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
