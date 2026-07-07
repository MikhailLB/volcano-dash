import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../theme.dart';

class WebPageScreen extends StatefulWidget {
  final String title;
  final String url;
  const WebPageScreen({super.key, required this.title, required this.url});

  @override
  State<WebPageScreen> createState() => _WebPageScreenState();
}

class _WebPageScreenState extends State<WebPageScreen> {
  late final WebViewController _controller;
  int _progress = 0;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(VDColors.deepBlack)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) => setState(() => _progress = p),
          onPageStarted: (_) => setState(() {
            _error = false;
            _progress = 0;
          }),
          onPageFinished: (_) => setState(() => _progress = 100),
          onWebResourceError: (err) {
            if (err.isForMainFrame ?? true) {
              setState(() => _error = true);
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VDColors.deepBlack,
      appBar: AppBar(
        backgroundColor: VDColors.obsidian,
        title: Text(widget.title,
            style: VDText.title(size: 18, color: Colors.white)),
        iconTheme: const IconThemeData(color: VDColors.textBone),
        actions: [
          IconButton(
            onPressed: () => _controller.reload(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_progress < 100 && !_error)
            LinearProgressIndicator(
              value: _progress / 100,
              backgroundColor: const Color(0xFF2A1424),
              valueColor:
                  const AlwaysStoppedAnimation(VDColors.emberOrange),
              minHeight: 3,
            ),
          Expanded(
            child: _error
                ? _errorState()
                : WebViewWidget(controller: _controller),
          ),
        ],
      ),
    );
  }

  Widget _errorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded,
                color: VDColors.lavaRed, size: 64),
            const SizedBox(height: 12),
            Text('Failed to load page',
                style: VDText.title(size: 20, color: Colors.white)),
            const SizedBox(height: 6),
            Text('Please check your internet connection and try again.',
                textAlign: TextAlign.center,
                style: VDText.body(
                    size: 13, color: VDColors.textMuted)),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                setState(() => _error = false);
                _controller.reload();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: VDColors.hotOrange,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('RETRY'),
            ),
          ],
        ),
      ),
    );
  }
}
