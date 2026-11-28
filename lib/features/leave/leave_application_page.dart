/// 請假：RWD 校務 API 的申請與紀錄。
///
/// 申請：`POST /user/leave-application/apply`（multipart，`jsonData` 內含
/// 日期、節次、假別、原因；附件選填）。
/// 取消：`POST /user/leave-application/revoke`（需與可取消清單相符的
/// `EXCUSE_ID` / `EXCUSE_DT` / `LESSON_CNAME`）。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/navigation_history.dart';
import '../../core/errors/failures.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_surfaces.dart';
import '../../data/datasources/rwd_leave_api.dart';
import '../shell/app_back_button.dart';
import '../student_data_providers.dart';

const _filePicker = MethodChannel('tw.edu.nptu.campus/file_picker');

class LeaveApplicationPage extends ConsumerWidget {
  const LeaveApplicationPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('請假'),
        leading: const AppBackButton(),
        actions: [
          IconButton(
            onPressed: () => ref.invalidate(leavePageProvider),
            icon: const Icon(Icons.refresh),
            tooltip: '重新載入',
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
        bottom: const TabBar(
          tabs: [
            Tab(text: '新增請假', icon: Icon(Icons.post_add_outlined)),
            Tab(text: '請假紀錄', icon: Icon(Icons.history_edu_outlined)),
          ],
        ),
      ),
      body: const TabBarView(
        children: [_LeaveRequestTab(), _LeaveRecordsTab()],
      ),
    ),
  );
}

class _LeaveRequestTab extends ConsumerStatefulWidget {
  const _LeaveRequestTab();

  @override
  ConsumerState<_LeaveRequestTab> createState() => _LeaveRequestTabState();
}

class _LeaveRequestTabState extends ConsumerState<_LeaveRequestTab> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();

  DateTime _date = DateTime.now();
  final _selectedLessons = <String>{};
  String? _leaveType;
  String? _initialLeaveType;
  Uint8List? _attachmentBytes;
  String? _attachmentName;
  bool _submitting = false;

  /// 是否有未送出的變更（用來提示是否放棄）。
  bool get _hasUnsavedChanges {
    final today = DateTime.now();
    return _selectedLessons.isNotEmpty ||
        _leaveType != _initialLeaveType ||
        _reasonController.text.trim().isNotEmpty ||
        _attachmentBytes != null ||
        _date.year != today.year ||
        _date.month != today.month ||
        _date.day != today.day;
  }

  @override
  void initState() {
    super.initState();
    // 原因欄位不會觸發 setState；內容一改變要立即更新 PopScope 的 canPop。
    _reasonController.addListener(_syncDirtyState);
  }

  @override
  void dispose() {
    _reasonController.removeListener(_syncDirtyState);
    _reasonController.dispose();
    super.dispose();
  }

  void _syncDirtyState() {
    if (mounted) setState(() {});
  }

  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('放棄未送出的請假內容？'),
        content: const Text('日期、節次、原因或附件尚未送出，離開後不會保留。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('繼續編輯'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('放棄變更'),
          ),
        ],
      ),
    );
    if (discard != true || !mounted) return;
    // 分頁狀態會被保留，所以「放棄」要真的清掉表單內容。
    setState(() {
      _date = DateTime.now();
      _leaveType = _initialLeaveType;
      _selectedLessons.clear();
      _reasonController.clear();
      _attachmentBytes = null;
      _attachmentName = null;
    });
    // 表單在分頁根頁面：交給共用的分頁返回邏輯，不要直接 pop 根路由。
    final history = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(navigationHistoryProvider(GoRouter.of(context)));
    history.goBack();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = ref.watch(leavePageProvider);
    return data.when(
      loading: () => const AppLoadingView(message: '正在載入請假資料'),
      error: (error, _) => AppErrorView(
        message: '請假資料載入失敗：$error',
        onRetry: () => ref.invalidate(leavePageProvider),
      ),
      data: (leave) {
        _leaveType ??= leave.types.isEmpty ? null : leave.types.first.value;
        _initialLeaveType ??= _leaveType;
        return PopScope(
          // 有未送出的內容時先問；沒有的話照一般返回流程走。
          canPop: !_hasUnsavedChanges || _submitting,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop || _submitting) return;
            _confirmDiscard();
          },
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: AppDimensions.pageInsets,
                    children: [
                      Text(
                        '請選擇日期、節次與假別，送出後會寫入校務系統。',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.l),
                      Text('請假日期', style: theme.textTheme.titleSmall),
                      const SizedBox(height: AppSpacing.xs),
                      OutlinedButton.icon(
                        onPressed: _pickDate,
                        icon: const Icon(Icons.calendar_today_outlined),
                        label: Text(DateFormat('yyyy/MM/dd').format(_date)),
                      ),
                      const SizedBox(height: AppSpacing.l),
                      Text('請假節次', style: theme.textTheme.titleSmall),
                      const SizedBox(height: AppSpacing.xs),
                      _LessonChips(
                        selected: _selectedLessons,
                        onToggle: (label, selected) => setState(() {
                          if (selected) {
                            _selectedLessons.add(label);
                          } else {
                            _selectedLessons.remove(label);
                          }
                        }),
                      ),
                      const SizedBox(height: AppSpacing.l),
                      if (leave.types.isEmpty)
                        Text('校務系統目前沒有提供假別。', style: theme.textTheme.bodySmall)
                      else
                        DropdownButtonFormField<String>(
                          initialValue: _leaveType,
                          decoration: const InputDecoration(labelText: '假別'),
                          items: [
                            for (final type in leave.types)
                              DropdownMenuItem(
                                value: type.value,
                                child: Text(
                                  type.label,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (value) =>
                              setState(() => _leaveType = value),
                        ),
                      const SizedBox(height: AppSpacing.m),
                      TextFormField(
                        controller: _reasonController,
                        minLines: 2,
                        maxLines: 4,
                        textInputAction: TextInputAction.newline,
                        decoration: const InputDecoration(labelText: '請假原因'),
                        validator: (value) =>
                            (value == null || value.trim().isEmpty)
                            ? '請填寫請假原因'
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.m),
                      _AttachmentRow(
                        name: _attachmentName,
                        onPick: _pickAttachment,
                      ),
                    ],
                  ),
                ),
                _SubmitBar(submitting: _submitting, onSubmit: _submit),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 1),
    );
    if (selected == null || !mounted) return;
    setState(() => _date = selected);
  }

  Future<void> _pickAttachment() async {
    try {
      final files = await _filePicker.invokeListMethod<Object?>('pickFile', {
        'acceptTypes': const <String>['*/*'],
        'multiple': false,
      });
      if (files == null || files.isEmpty) return;
      final first = files.first;
      if (first is! Map) return;
      final bytes = first['bytes'];
      if (bytes is! Uint8List) return;
      setState(() {
        _attachmentBytes = bytes;
        _attachmentName = first['name']?.toString() ?? 'attachment';
      });
    } on PlatformException catch (error) {
      if (mounted) _snack('無法選取檔案：${error.message ?? '請稍後重試'}');
    }
  }

  /// 依校方節次順序（M、1～9、N、A～D）排序，而不是字母順序。
  List<String> get _orderedLessons {
    final order = {
      for (var index = 0; index < RwdLeaveApi.lessons.length; index++)
        RwdLeaveApi.lessons[index].label: index,
    };
    return _selectedLessons.toList()
      ..sort((a, b) => (order[a] ?? 99).compareTo(order[b] ?? 99));
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedLessons.isEmpty) {
      _snack('請至少選擇一個節次。');
      return;
    }
    final type = _leaveType;
    if (type == null || type.isEmpty) {
      _snack('請選擇假別。');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('確認送出請假申請'),
        content: Text(
          '${DateFormat('yyyy/MM/dd').format(_date)} · '
          '第 ${_orderedLessons.join('、')} 節\n'
          '送出後會寫入校務系統，請確認內容正確。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('再檢查'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('確認送出'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _submitting = true);
    try {
      await ref
          .read(leaveDataApiProvider)
          .apply(
            date: _date,
            lessons: _orderedLessons,
            type: type,
            reason: _reasonController.text.trim(),
            attachment: _attachmentBytes,
            attachmentName: _attachmentName,
          );
      if (!mounted) return;
      _snack('請假申請已送出，請至紀錄確認狀態。');
      setState(() {
        _selectedLessons.clear();
        _reasonController.clear();
        _attachmentBytes = null;
        _attachmentName = null;
        // 送出後回到預設日期，並把目前假別視為新基準，避免殘留未儲存狀態。
        _date = DateTime.now();
        _initialLeaveType = _leaveType;
      });
      ref.invalidate(leavePageProvider);
    } catch (error) {
      if (mounted) {
        _snack(error is Failure ? error.message : '送出失敗，請稍後再試。');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

/// 請假節次多選。
class _LessonChips extends StatelessWidget {
  const _LessonChips({required this.selected, required this.onToggle});

  final Set<String> selected;
  final void Function(String label, bool selected) onToggle;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.s,
      runSpacing: AppSpacing.xs,
      children: [
        for (final lesson in RwdLeaveApi.lessons)
          FilterChip(
            label: Text(lesson.label),
            selected: selected.contains(lesson.label),
            onSelected: (value) => onToggle(lesson.label, value),
          ),
      ],
    );
  }
}

/// 附件選擇列。
class _AttachmentRow extends StatelessWidget {
  const _AttachmentRow({required this.name, required this.onPick});

  final String? name;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.attach_file, size: AppDimensions.iconMedium),
        const SizedBox(width: AppSpacing.s),
        Expanded(
          child: Text(
            name ?? '附件（選填）',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        TextButton(onPressed: onPick, child: const Text('選擇檔案')),
      ],
    );
  }
}

/// 底部「送出請假申請」按鈕。
class _SubmitBar extends StatelessWidget {
  const _SubmitBar({required this.submitting, required this.onSubmit});

  final bool submitting;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.pagePadding,
          AppSpacing.s,
          AppDimensions.pagePadding,
          AppSpacing.m,
        ),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: submitting ? null : onSubmit,
            icon: submitting
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_outlined),
            label: Text(submitting ? '送出中…' : '送出請假申請'),
          ),
        ),
      ),
    );
  }
}

class _LeaveRecordsTab extends ConsumerStatefulWidget {
  const _LeaveRecordsTab();

  @override
  ConsumerState<_LeaveRecordsTab> createState() => _LeaveRecordsTabState();
}

class _LeaveRecordsTabState extends ConsumerState<_LeaveRecordsTab> {
  bool _cancelling = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = ref.watch(leavePageProvider);
    return data.when(
      loading: () => const AppLoadingView(message: '正在載入請假紀錄'),
      error: (error, _) => AppErrorView(
        message: '請假紀錄載入失敗：$error',
        onRetry: () => ref.invalidate(leavePageProvider),
      ),
      data: (leave) {
        if (leave.records.isEmpty) {
          return const AppEmptyView(
            icon: Icons.event_busy_outlined,
            title: '目前沒有請假紀錄',
            message: '送出請假申請後，紀錄會出現在這裡。',
          );
        }
        final cancellable = leave.records.where((r) => r.cancellable).length;
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(leavePageProvider),
          child: ListView(
            padding: AppDimensions.pageInsets,
            children: [
              AppSectionHeader(
                title: '已送出紀錄',
                caption: cancellable == 0
                    ? '${leave.records.length} 筆'
                    : '${leave.records.length} 筆 · $cancellable 筆可取消',
              ),
              for (final record in leave.records) ...[
                _LeaveRecordCard(
                  record: record,
                  busy: _cancelling,
                  onCancel: () => _cancel(record),
                ),
                const SizedBox(height: AppSpacing.m),
              ],
              if (cancellable == 0)
                Text(
                  '校務系統目前沒有提供這些紀錄的取消選項，請至校務系統網站處理。',
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _cancel(RwdLeaveRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('取消這筆請假？'),
        content: Text(
          '${record.dateLabel} · ${record.lessonsLabel}\n${record.type}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('返回'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('確認取消'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _cancelling = true);
    try {
      await ref.read(leaveDataApiProvider).revoke(record);
      if (!mounted) return;
      _snack('取消已送出，請確認紀錄狀態已更新。');
      ref.invalidate(leavePageProvider);
      ref.invalidate(attendanceProvider(null));
    } catch (error) {
      if (mounted) {
        _snack(error is Failure ? error.message : '取消失敗，請稍後再試。');
      }
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class _LeaveRecordCard extends StatelessWidget {
  const _LeaveRecordCard({
    required this.record,
    required this.busy,
    required this.onCancel,
  });

  final RwdLeaveRecord record;
  final bool busy;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = <({String label, String value})>[
      (label: '日期', value: record.dateLabel),
      (label: '節次', value: record.lessonsLabel),
      (label: '假別', value: record.type),
      (label: '原因', value: record.reason),
      (label: '狀態', value: record.status),
    ].where((entry) => entry.value.isNotEmpty).toList();
    return AppCard(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.cardPadding,
        AppSpacing.s,
        AppDimensions.cardPadding,
        AppSpacing.s,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final entry in entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 56,
                    child: Text(entry.label, style: theme.textTheme.bodySmall),
                  ),
                  const SizedBox(width: AppSpacing.s),
                  Expanded(
                    child: Text(entry.value, style: theme.textTheme.bodyMedium),
                  ),
                ],
              ),
            ),
          if (record.cancellable)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: busy ? null : onCancel,
                icon: const Icon(
                  Icons.event_busy_outlined,
                  size: AppDimensions.iconSmall,
                ),
                label: const Text('取消這筆請假'),
              ),
            ),
        ],
      ),
    );
  }
}
