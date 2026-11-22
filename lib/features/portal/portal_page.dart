/// 「校務資訊系統」：沿用 App 已登入的帳號密碼，只需輸入驗證碼即可登入。
///
/// 登入成功後顯示 webap 入口的內容（公告與系統訊息）與功能選單；
/// 點選功能會把該模組頁內容轉成 Markdown 顯示。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/demo/demo_mode.dart';
import '../../core/errors/failures.dart';
import '../../core/network/providers.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_surfaces.dart';
import '../../data/datasources/webforms_portal_api.dart';
import 'portal_webview_page.dart';
import 'portal_widgets.dart';

enum _Stage { loading, login, ready, demo, error }

class PortalPage extends ConsumerStatefulWidget {
  const PortalPage({super.key});

  @override
  ConsumerState<PortalPage> createState() => _PortalPageState();
}

class _PortalPageState extends ConsumerState<PortalPage> {
  final _captchaController = TextEditingController();
  final _passwordController = TextEditingController();

  WebFormsPortalApi get _api => ref.read(portalApiProvider);

  _Stage _stage = _Stage.loading;
  PortalLoginForm? _form;
  PortalOverview? _overview;
  String _account = '';
  String _storedPassword = '';
  String? _error;
  String _menuQuery = '';
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _captchaController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// 有既有 Session 就直接顯示內容，否則準備登入表單。
  Future<void> _bootstrap() async {
    if (ref.read(demoModeProvider)) {
      if (mounted) setState(() => _stage = _Stage.demo);
      return;
    }
    setState(() {
      _stage = _Stage.loading;
      _error = null;
    });
    try {
      if (await _api.isLoggedIn()) {
        final overview = await _api.loadOverview();
        if (!mounted) return;
        setState(() {
          _overview = overview;
          _stage = _Stage.ready;
        });
        return;
      }
      final storage = ref.read(authSessionStorageProvider);
      final account = (await storage.readAccount() ?? '').trim();
      final password = await storage.readPassword() ?? '';
      final form = await _api.prepareLogin();
      if (!mounted) return;
      setState(() {
        _account = account;
        _storedPassword = password;
        _form = form;
        _stage = _Stage.login;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _describe(error);
        _stage = _Stage.error;
      });
    }
  }

  Future<void> _reload() => _bootstrap();

  /// 換一張驗證碼（表單隱藏欄位在同一個 Session 內仍有效）。
  Future<void> _refreshCaptcha({String? message}) async {
    final form = _form;
    if (form == null) return;
    try {
      final bytes = await _api.refreshCaptcha();
      if (!mounted) return;
      setState(() {
        _form = PortalLoginForm(
          hiddenFields: form.hiddenFields,
          captchaBytes: bytes,
        );
        _captchaController.clear();
        _error = message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _describe(error));
    }
  }

  /// 登入失敗後整份表單要重取：VIEWSTATE 已用掉，驗證碼也換了。
  Future<void> _renewForm({String? message}) async {
    try {
      final form = await _api.prepareLogin();
      if (!mounted) return;
      setState(() {
        _form = form;
        _captchaController.clear();
        _error = message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _describe(error));
    }
  }

  Future<void> _submit() async {
    final form = _form;
    if (form == null || _submitting) return;
    final captcha = _captchaController.text.trim();
    final password = _storedPassword.isNotEmpty
        ? _storedPassword
        : _passwordController.text;
    if (captcha.length != 4) {
      setState(() => _error = '請輸入 4 位數驗證碼。');
      return;
    }
    if (password.isEmpty) {
      setState(() => _error = 'App 內沒有可用的密碼，請重新登入 App 或在此輸入密碼。');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await _api.signIn(
        form: form,
        account: _account,
        password: password,
        captcha: captcha,
      );
      final overview = await _api.loadOverview();
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _stage = _Stage.ready;
        _captchaController.clear();
        _passwordController.clear();
      });
    } on CaptchaFailure catch (failure) {
      await _renewForm(message: failure.message);
    } on AccountLockedFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } on CredentialFailure catch (failure) {
      await _renewForm(message: failure.message);
    } on Failure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (_) {
      if (mounted) setState(() => _error = '登入校務資訊系統失敗，請稍後再試。');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// 功能一律用校方原頁面（WebView）開啟，帶入目前登入的 cookie，
  /// 這樣上傳、列印、彈出視窗等原生表單做不到的功能都能使用。
  Future<void> _openModule(PortalMenuEntry entry) async {
    final cookies = await _api.sessionCookies();
    if (!mounted) return;
    final loggedOut = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => PortalWebViewPage(
          title: entry.title,
          url: entry.url,
          cookies: cookies,
        ),
      ),
    );
    // 在網頁裡按了「登出」，回到 App 的登入畫面。
    if (loggedOut == true && mounted) {
      _overview = null;
      await _bootstrap();
    }
  }

  /// 正常登出：學校只允許單一 Session，不登出就離開會鎖帳號約 5 分鐘。
  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('登出校務資訊系統？'),
        content: const Text(
          '學校系統一次只能有一個登入，沒有正常登出就離開會鎖住帳號約 5 分鐘。'
          '登出後下次進入需要重新輸入驗證碼。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('登出'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _stage = _Stage.loading;
      _error = null;
    });
    try {
      await _api.signOut();
    } catch (_) {
      // 即使學校端登出失敗，本機 cookie 已清除，仍要回到登入畫面。
    }
    if (!mounted) return;
    _overview = null;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('已登出校務資訊系統')));
    await _bootstrap();
  }

  String _describe(Object error) {
    if (error is Failure) return error.message;
    return '無法連線校務資訊系統，請檢查網路後再試。';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(kRouteMore),
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
        ),
        title: const Text('校務資訊系統'),
        actions: [
          if (_stage == _Stage.ready)
            IconButton(
              onPressed: _reload,
              icon: const Icon(Icons.refresh),
              tooltip: '重新載入',
            ),
          if (_stage == _Stage.ready)
            IconButton(
              onPressed: _signOut,
              icon: const Icon(Icons.logout),
              tooltip: '登出',
            ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: switch (_stage) {
        _Stage.loading => const AppLoadingView(message: '正在連線校務資訊系統'),
        _Stage.demo => const AppEmptyView(
          icon: Icons.science_outlined,
          title: '示範模式不連線校務資訊系統',
          message: '請以學校帳號登入後再使用此功能。',
        ),
        _Stage.error => AppErrorView(
          message: _error ?? '載入失敗',
          onRetry: _bootstrap,
        ),
        _Stage.login => _loginBody(theme),
        _Stage.ready => _overviewBody(theme),
      },
    );
  }

  Widget _loginBody(ThemeData theme) {
    final form = _form;
    if (form == null) return const AppLoadingView();
    final needsPassword = _storedPassword.isEmpty;
    return ListView(
      padding: AppDimensions.pageInsets,
      children: [
        const AppSectionHeader(title: '登入'),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _InfoRow(label: '帳號', value: _account.isEmpty ? '未取得' : _account),
              const SizedBox(height: AppSpacing.m),
              if (needsPassword) ...[
                Text('密碼', style: theme.textTheme.bodySmall),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: _passwordController,
                  obscureText: true,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(hintText: 'App 內沒有儲存的密碼'),
                ),
              ] else
                const _InfoRow(label: '密碼', value: '已自動帶入'),
            ],
          ),
        ),
        const SizedBox(height: AppDimensions.sectionGap),
        const AppSectionHeader(title: '驗證碼'),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  InkWell(
                    onTap: _refreshCaptcha,
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      form.captchaBytes,
                      height: 44,
                      gaplessPlayback: true,
                      filterQuality: FilterQuality.high,
                      semanticLabel: '驗證碼圖形',
                    ),
                  ),
                  const SizedBox(width: AppSpacing.m),
                  Expanded(
                    child: TextField(
                      controller: _captchaController,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                      onSubmitted: (_) => _submit(),
                      decoration: const InputDecoration(labelText: '4 位數驗證碼'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text('點圖可更換驗證碼', style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.m),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.error_outline,
                size: AppDimensions.iconSmall,
                color: theme.colorScheme.error,
              ),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                child: Text(
                  _error!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.l),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('登入'),
        ),
        const SizedBox(height: AppSpacing.m),
        Text(
          '帳號密碼沿用 App 登入資訊，只需輸入驗證碼；驗證碼由學校系統產生，App 不代為辨識。',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _overviewBody(ThemeData theme) {
    final overview = _overview;
    if (overview == null) return const AppLoadingView();
    final term = RegExp(r'\d+\s*學年\s*第\s*\d+\s*學期')
        .firstMatch(overview.title)
        ?.group(0);

    final query = _menuQuery.trim();
    final groups = <PortalMenuGroup>[];
    for (final group in overview.menu) {
      final entries = query.isEmpty
          ? group.entries
          : group.entries
                .where(
                  (entry) =>
                      entry.title.contains(query) ||
                      entry.code.contains(query) ||
                      group.title.contains(query),
                )
                .toList();
      if (entries.isNotEmpty) {
        groups.add(PortalMenuGroup(title: group.title, entries: entries));
      }
    }
    final moduleCount = groups.fold<int>(
      0,
      (total, group) => total + group.entries.length,
    );

    return RefreshIndicator(
      onRefresh: _bootstrap,
      child: ListView(
        padding: AppDimensions.pageInsets,
        children: [
          AppCard(
            child: Row(
              children: [
                Container(
                  width: AppDimensions.avatarSmall,
                  height: AppDimensions.avatarSmall,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.person_outline,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        overview.header.userName.isEmpty
                            ? '已登入校務資訊系統'
                            : overview.header.userName,
                        style: theme.textTheme.titleMedium,
                      ),
                      if (_account.isNotEmpty)
                        Text('帳號 $_account', style: theme.textTheme.bodySmall),
                      if (term != null)
                        Text(term, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                if (overview.header.onlineCount != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.m,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.groups_outlined,
                          size: AppDimensions.iconSmall,
                          color: theme.colorScheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          '線上 ${overview.header.onlineCount} 人',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSecondaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (overview.menu.isNotEmpty) ...[
            const SizedBox(height: AppDimensions.sectionGap),
            AppSectionHeader(
              title: '功能',
              caption: '${groups.length} 類 · $moduleCount 項',
            ),
            TextField(
              onChanged: (value) => setState(() => _menuQuery = value),
              decoration: const InputDecoration(
                isDense: true,
                prefixIcon: Icon(Icons.search, size: 20),
                hintText: '搜尋功能（例如：成績、請假、選課）',
              ),
            ),
            const SizedBox(height: AppSpacing.s),
            if (groups.isEmpty)
              const AppCard(
                child: AppEmptyView(
                  icon: Icons.search_off,
                  title: '找不到符合的功能',
                  message: '換個關鍵字試試，例如「查詢」或「申請」。',
                ),
              )
            else if (query.isNotEmpty)
              Column(
                children: [
                  for (final group in groups)
                    for (final entry in group.entries)
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: AppDimensions.itemGap,
                        ),
                        child: PortalModuleTile(
                          entry: entry,
                          subtitle: group.title,
                          onTap: () => _openModule(entry),
                        ),
                      ),
                ],
              )
            else
              PortalMenuGrid(
                groups: groups,
                onOpenGroup: (group) =>
                    showMenuGroupSheet(context, group, _openModule),
              ),
          ],
          const SizedBox(height: AppDimensions.sectionGap),
          Center(
            child: Text(
              '內容來自校務資訊系統，資料以校方公告為準',
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        SizedBox(
          width: 48,
          child: Text(label, style: theme.textTheme.bodySmall),
        ),
        Expanded(
          child: Text(
            value,
            style: theme.textTheme.bodyMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
