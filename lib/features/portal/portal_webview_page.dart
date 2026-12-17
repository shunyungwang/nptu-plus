/// 以校方原網頁（WebView）開啟單一校務功能。
///
/// 校方 101 個功能含檔案上傳、列印報表、彈出視窗等，原生表單做不到，
/// 所以進入功能後直接顯示校方頁面，並帶入 App 目前登入的 cookie，不需再登入一次。
library;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/network/webforms_client.dart';
import '../shell/app_back_button.dart';

class PortalWebViewPage extends StatefulWidget {
  const PortalWebViewPage({
    super.key,
    required this.title,
    required this.url,
    required this.cookies,
  });

  final String title;
  final String url;

  /// App 登入後取得的校務系統 cookie（名稱 → 值）。
  final Map<String, String> cookies;

  @override
  State<PortalWebViewPage> createState() => _PortalWebViewPageState();
}

class _PortalWebViewPageState extends State<PortalWebViewPage> {
  late final WebViewController _controller;
  int _progress = 0;
  bool _canGoBack = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (value) {
            if (mounted) setState(() => _progress = value);
          },
          onPageFinished: (_) => _refreshBackState(),
          onWebResourceError: (error) {
            if (error.isForMainFrame ?? false) {
              if (mounted) {
                setState(() => _error = '頁面載入失敗：${error.description}');
              }
            }
          },
          onNavigationRequest: _onNavigation,
        ),
      );
    _start();
  }

  Future<void> _start() async {
    // cookie 要跟目前開啟的站台同主機（webap 或 webap2）。
    final host = Uri.parse(widget.url).host;
    final manager = WebViewCookieManager();
    for (final entry in widget.cookies.entries) {
      // 校方的登入憑證名稱是 `.PaAuth`（有前導點）。
      final name = entry.key == 'PaAuth' ? '.PaAuth' : entry.key;
      await manager.setCookie(
        WebViewCookie(name: name, value: entry.value, domain: host, path: '/'),
      );
    }
    await _controller.loadRequest(Uri.parse(widget.url));
  }

  /// 登出頁、站外連結與報表檔案另外處理，其餘留在 WebView 內。
  NavigationDecision _onNavigation(NavigationRequest request) {
    final uri = Uri.tryParse(request.url);
    if (uri == null) return NavigationDecision.navigate;
    if (uri.path.toLowerCase().endsWith('/web/default.htm')) {
      // 網頁內按了「登出」：關閉此頁並通知入口頁重新登入。
      Navigator.of(context).pop(true);
      return NavigationDecision.prevent;
    }
    final isSchool = isWebApHost(uri.host);
    final isFile = RegExp(
      r'\.(pdf|xls|xlsx|doc|docx|zip)(\?|$)',
      caseSensitive: false,
    ).hasMatch(uri.path);
    final isReportServer = uri.path.toLowerCase().contains('/crystal');
    if (!isSchool || isFile || isReportServer) {
      launchUrl(uri, mode: LaunchMode.externalApplication);
      return NavigationDecision.prevent;
    }
    return NavigationDecision.navigate;
  }

  Future<void> _refreshBackState() async {
    final can = await _controller.canGoBack();
    if (mounted) setState(() => _canGoBack = can);
  }

  @override
  Widget build(BuildContext context) {
    // 返回鍵一律回到 App 上一頁；網頁內的上一頁用標題列右側的按鈕。
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (_canGoBack)
            IconButton(
              onPressed: _controller.goBack,
              icon: const Icon(Icons.undo),
              tooltip: '網頁上一頁',
            ),
          IconButton(
            onPressed: () {
              setState(() => _error = null);
              _controller.reload();
            },
            icon: const Icon(Icons.refresh),
            tooltip: '重新載入',
          ),
          const SizedBox(width: 4),
        ],
        bottom: _progress < 100
            ? PreferredSize(
                preferredSize: const Size.fromHeight(2),
                child: LinearProgressIndicator(
                  value: _progress == 0 ? null : _progress / 100,
                  minHeight: 2,
                ),
              )
            : null,
      ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () {
                        setState(() => _error = null);
                        _controller.reload();
                      },
                      child: const Text('重試'),
                    ),
                  ],
                ),
              ),
            )
          : WebViewWidget(controller: _controller),
    );
  }
}
