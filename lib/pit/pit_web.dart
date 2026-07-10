import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../coal/coal_bell.dart';
import '../coal/coal_husk.dart';
import '../coal/coal_pulse.dart';
import '../coal/coal_vault.dart';
import 'pit_offline.dart';

// ============================================================
// PIT WEB — full-bleed WebView portal
// ============================================================
// Owns the entire portal experience:
//
//   • Real-device UA via CoalHusk
//   • File upload (photo/document) via `voldash_pit/hoist`
//     MethodChannel (Kotlin side reads back Uri strings)
//   • Third-party cookies on Android
//   • Media autoplay without gesture
//   • Retry-on-redirect-loop (up to 3 attempts) for affiliate
//     chains that ping-pong the browser
//   • Camera-cutout aware padding in landscape (Android draws
//     WebViews over the display cutout otherwise; the WebView
//     content can end up sliced by the punch-hole).
//   • Immersive sticky mode with lifecycle re-application
//
// PITFALLS COVERAGE:
//   §3  connectivity_plus [none] debounce ≥700ms + VPN whitelist.
//   §4  onWebResourceError immediately covers with a spinner
//       (`_errored` latch), then either _jumpOfflineDirect for
//       DNS/disconnect codes OR reruns a DNS probe otherwise.
//       onPageFinished respects `_errored` — never hides the
//       spinner over an error page.
//   §12 push-tap URL is delivered via CoalBell.onBeam; on dispose
//       we restore the prior handler snapshot (do NOT null it) so
//       the shell-level fallback in anvil_root stays armed.
// ============================================================

class PitWeb extends StatefulWidget {
  const PitWeb({
    super.key,
    required this.startUrl,
    required this.vault,
    required this.pulse,
    required this.bell,
  });

  final String startUrl;
  final CoalVault vault;
  final CoalPulse pulse;
  final CoalBell bell;

  @override
  State<PitWeb> createState() => _PitWebState();
}

class _PitWebState extends State<PitWeb> with WidgetsBindingObserver {
  static const MethodChannel _hoist =
      MethodChannel('voldash_pit/hoist');

  late final WebViewController _web;
  bool _spinning = true;
  bool _errored = false;
  bool _leftPortal = false;

  StreamSubscription<List<ConnectivityResult>>? _pulseSub;
  Timer? _offlineDebounce;

  String? _lastGood;
  int _redirectRetries = 0;

  void Function(String)? _priorBeam;

  void _immerse() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _immerse();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _immerse();

    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(pitHttp.userAgent)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() {
              _errored = false;
              _spinning = true;
            });
          },
          onPageFinished: (_) {
            if (!mounted) return;
            // Pitfalls §4: onPageFinished fires AFTER
            // onWebResourceError on Android WebView. Never clear
            // the spinner while an error is being handled.
            if (_errored) return;
            setState(() => _spinning = false);
            _redirectRetries = 0;
            _injectAreaKill();
            _injectKeyboardScroll();
          },
          onWebResourceError: (WebResourceError err) {
            // Pitfalls §4: `isForMainFrame` may be null on some
            // vendor WebViews — only bail on EXPLICIT sub-frame.
            if (err.isForMainFrame == false) return;

            final String desc = err.description.toLowerCase();

            final bool redirectLoop =
                desc.contains('too_many_redirects') ||
                    desc.contains('too many redirects') ||
                    err.errorCode == -1007 ||
                    err.errorCode == -9;
            if (redirectLoop &&
                _lastGood != null &&
                _redirectRetries < 3) {
              _redirectRetries++;
              _web.loadRequest(Uri.parse(_lastGood!));
              return;
            }

            if (mounted) {
              setState(() {
                _errored = true;
                _spinning = true;
              });
            }

            final bool dnsCode = desc.contains('name_not_resolved') ||
                desc.contains('err_name_not_resolved') ||
                desc.contains('internet_disconnected') ||
                desc.contains('network_changed') ||
                desc.contains('address_unreachable') ||
                desc.contains('connection_refused') ||
                desc.contains('connection_reset') ||
                desc.contains('connection_timed_out') ||
                err.errorCode == -2 ||
                err.errorCode == -6 ||
                err.errorCode == -7 ||
                err.errorCode == -21 ||
                err.errorCode == -105 ||
                err.errorCode == -106 ||
                err.errorCode == -109 ||
                err.errorCode == -118;
            if (dnsCode) {
              _jumpOfflineDirect();
            } else {
              _jumpOfflineIfDown();
            }
          },
          onNavigationRequest: (NavigationRequest req) {
            final Uri? uri = Uri.tryParse(req.url);
            if (uri == null) return NavigationDecision.prevent;
            const Set<String> webSchemes = <String>{
              'http', 'https', 'about', 'data', 'blob',
            };
            if (webSchemes.contains(uri.scheme)) {
              if (req.isMainFrame) _lastGood = req.url;
              return NavigationDecision.navigate;
            }
            _launchExternal(uri);
            return NavigationDecision.prevent;
          },
        ),
      )
      ..enableZoom(false);

    _wireAndroid();
    _web.loadRequest(Uri.parse(widget.startUrl));
    _lastGood = widget.startUrl;

    // Pitfalls §12: snapshot the shell-level fallback so we can
    // restore it on dispose; never null the handler.
    _priorBeam = widget.bell.onBeam;
    widget.bell.onBeam = (String url) {
      if (mounted) _web.loadRequest(Uri.parse(url));
    };

    // Pitfalls §3: debounce [none] bursts for 700ms before we
    // navigate off the WebView.
    _pulseSub = widget.pulse.changes.listen(
      (List<ConnectivityResult> states) {
        final bool allNone = states
            .every((ConnectivityResult r) => r == ConnectivityResult.none);
        if (!allNone) {
          _offlineDebounce?.cancel();
          return;
        }
        _offlineDebounce?.cancel();
        _offlineDebounce = Timer(
          const Duration(milliseconds: 700),
          _jumpOfflineDirect,
        );
      },
    );
  }

  Future<void> _jumpOfflineIfDown() async {
    if (_leftPortal) return;
    final bool live = await widget.pulse.isLive();
    if (live || !mounted) return;
    _jumpOfflineDirect();
  }

  Future<void> _jumpOfflineDirect() async {
    if (_leftPortal || !mounted) return;
    _leftPortal = true;

    final String? current = await _web.currentUrl();
    final String seed = current ?? widget.startUrl;
    if (!mounted) return;

    // PitOffline itself probes carrier state on tap and stays put
    // when still offline (no flash of PitWeb between two nowifi
    // screens). Deps are captured in locals so the builder outlives
    // this state's disposal by pushReplacement.
    final CoalVault v = widget.vault;
    final CoalPulse p = widget.pulse;
    final CoalBell b = widget.bell;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PitOffline(
          pulse: p,
          next: (_) => PitWeb(
            startUrl: seed,
            vault: v,
            pulse: p,
            bell: b,
          ),
        ),
      ),
    );
  }

  void _wireAndroid() {
    if (!Platform.isAndroid) return;
    if (_web.platform is! AndroidWebViewController) return;
    final AndroidWebViewController and =
        _web.platform as AndroidWebViewController;

    and.setMediaPlaybackRequiresUserGesture(false);
    and.setOnShowFileSelector(_pickFilesViaKotlin);

    final AndroidWebViewCookieManager cookies = AndroidWebViewCookieManager(
      AndroidWebViewCookieManagerCreationParams
          .fromPlatformWebViewCookieManagerCreationParams(
        const PlatformWebViewCookieManagerCreationParams(),
      ),
    );
    cookies.setAcceptThirdPartyCookies(and, true);
  }

  Future<List<String>> _pickFilesViaKotlin(FileSelectorParams p) async {
    try {
      final List<Object?>? paths = await _hoist.invokeMethod<List<Object?>>(
        'openChooser',
        <String, dynamic>{
          'multiple': p.mode == FileSelectorMode.openMultiple,
          'accept': p.acceptTypes,
        },
      );
      if (paths == null) return const <String>[];
      return paths
          .whereType<String>()
          .where((String s) => s.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const <String>[];
    }
  }

  Future<void> _launchExternal(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  void _injectKeyboardScroll() {
    // Single 350ms scroll + input-focus listener. Uses
    // behavior:'auto' (smooth conflicts with Android keyboard
    // animation, per pitfalls §"keyboard scroll fix").
    _web.runJavaScript(r'''
(function(){
  if (window.__vdKbScrollFix) return; window.__vdKbScrollFix = true;
  function isField(el){return el && (el.tagName==='INPUT' || el.tagName==='TEXTAREA' || el.isContentEditable);}
  function nudge(){
    var el = document.activeElement; if(!isField(el)) return;
    var vp = window.visualViewport;
    if(vp){
      var r = el.getBoundingClientRect();
      var bottom = vp.offsetTop + vp.height;
      if(r.bottom > bottom - 20 || r.top < vp.offsetTop){
        el.scrollIntoView({behavior:'auto', block:'nearest'});
      }
    } else {
      el.scrollIntoView({behavior:'auto', block:'nearest'});
    }
  }
  document.addEventListener('focusin', function(e){
    if(isField(e.target)) setTimeout(nudge, 350);
  });
  if(window.visualViewport){
    var prev = window.visualViewport.height;
    window.visualViewport.addEventListener('resize', function(){
      var h = window.visualViewport.height;
      if(h < prev) setTimeout(nudge, 120);
      prev = h;
    });
  }
})();
''');
  }

  void _injectAreaKill() {
    // Removes safe-area insets that some sites use to leave gaps
    // for a phantom notch — the immersive WebView already fills
    // the whole screen.
    _web.runJavaScript(r'''
(function(){
  if (window.__vdAreaKill) return; window.__vdAreaKill = true;
  var CSS_ID = '__vdak', TEXT =
    ':root{--safe-area-inset-top:0px!important;--safe-area-inset-right:0px!important;'+
    '--safe-area-inset-bottom:0px!important;--safe-area-inset-left:0px!important;'+
    '--sat:0px!important;--sar:0px!important;--sab:0px!important;--sal:0px!important;'+
    '--safe-top:0px!important;--safe-right:0px!important;--safe-bottom:0px!important;--safe-left:0px!important;}'+
    '.gameview-mobile-header,.app-header{padding-top:0!important;}';
  function apply(){
    var head = document.head || document.documentElement; if(!head) return;
    var m = document.querySelector('meta[name="viewport"]');
    if(m && !/viewport-fit\s*=\s*contain/i.test(m.getAttribute('content')||'')){
      var c = (m.getAttribute('content')||'')
        .replace(/,?\s*viewport-fit\s*=\s*\w+/ig,'').trim();
      m.setAttribute('content', c + (c?', ':'') + 'viewport-fit=contain');
    }
    var s = document.getElementById(CSS_ID);
    if(!s){ s = document.createElement('style'); s.id = CSS_ID; head.appendChild(s); }
    if(s.textContent !== TEXT) s.textContent = TEXT;
    if(head.lastElementChild !== s) head.appendChild(s);
  }
  apply();
  ['pushState','replaceState'].forEach(function(fn){
    var o = history[fn];
    history[fn] = function(){ var r = o.apply(this, arguments); setTimeout(apply, 80); setTimeout(apply, 400); return r; };
  });
  window.addEventListener('popstate', function(){ setTimeout(apply, 80); });
  setInterval(apply, 2500);
})();
''');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pulseSub?.cancel();
    _offlineDebounce?.cancel();
    // Pitfalls §12: restore shell-level fallback — never null.
    widget.bell.onBeam = _priorBeam;
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    super.dispose();
  }

  Future<bool> _handleBack() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final bool landscape = mq.orientation == Orientation.landscape;

    // Camera-cutout safe padding: in landscape, apply
    // `viewPadding.left/right` so the WebView never slides under
    // the punch-hole. In portrait, top only.
    final EdgeInsets safePad = landscape
        ? EdgeInsets.only(
            left: mq.viewPadding.left,
            right: mq.viewPadding.right,
          )
        : EdgeInsets.only(top: mq.viewPadding.top);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) async {
        if (!didPop) await _handleBack();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Padding(
              padding: safePad,
              child: WebViewWidget(controller: _web),
            ),
            if (_spinning)
              const Positioned.fill(
                child: ColoredBox(
                  color: Colors.black,
                  child: Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Color(0xFFFF8A2A),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
