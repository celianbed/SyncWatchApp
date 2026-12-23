// Doublure de la couche native du WebView, pour piloter le lecteur YouTube
// (vendor/youtube_player_iframe) dans les tests.
import 'package:flutter/widgets.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

/// Doublure du WebView : enregistre le JavaScript envoyé à la page.
class FauxWebView extends PlatformWebViewController {
  FauxWebView(super.params) : super.implementation();

  final scripts = <String>[];
  final canaux = <String, JavaScriptChannelParams>{};

  @override
  Future<void> setJavaScriptMode(JavaScriptMode mode) async {}
  @override
  Future<void> setPlatformNavigationDelegate(
      PlatformNavigationDelegate handler) async {}
  @override
  Future<void> setUserAgent(String? userAgent) async {}
  @override
  Future<void> addJavaScriptChannel(JavaScriptChannelParams params) async =>
      canaux[params.name] = params;
  @override
  Future<void> removeJavaScriptChannel(String name) async {}
  @override
  Future<void> enableZoom(bool enabled) async {}
  @override
  Future<void> setBackgroundColor(Color color) async {}
  @override
  Future<void> loadRequest(LoadRequestParams params) async {}
  @override
  Future<void> loadHtmlString(String html, {String? baseUrl}) async {}
  @override
  Future<void> runJavaScript(String javaScript) async => scripts.add(javaScript);
  @override
  Future<Object> runJavaScriptReturningResult(String javaScript) async {
    scripts.add(javaScript);
    return '';
  }
}

class FauxNavigation extends PlatformNavigationDelegate {
  FauxNavigation(super.params) : super.implementation();

  /// La règle de l'app : laisser passer un lien, ou le bloquer.
  NavigationRequestCallback? regle;

  @override
  Future<void> setOnNavigationRequest(NavigationRequestCallback f) async =>
      regle = f;
  @override
  Future<void> setOnPageStarted(PageEventCallback f) async {}
  @override
  Future<void> setOnPageFinished(PageEventCallback f) async {}
  @override
  Future<void> setOnHttpError(HttpResponseErrorCallback f) async {}
  @override
  Future<void> setOnProgress(ProgressCallback f) async {}
  @override
  Future<void> setOnWebResourceError(WebResourceErrorCallback f) async {}
  @override
  Future<void> setOnUrlChange(UrlChangeCallback f) async {}
  @override
  Future<void> setOnHttpAuthRequest(HttpAuthRequestCallback f) async {}
  @override
  Future<void> setOnSSlAuthError(SslAuthErrorCallback f) async {}
}

/// Le WebView à l'écran : une boîte vide, qui reçoit les touches comme un vrai.
class FauxWidgetWebView extends PlatformWebViewWidget {
  FauxWidgetWebView(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const ColoredBox(
      key: ValueKey('page YouTube'),
      color: Color(0xFF000000),
      child: SizedBox.expand());
}

class FaussePlateforme extends WebViewPlatform {
  FauxWebView? dernier;
  FauxNavigation? navigation;

  @override
  PlatformWebViewController createPlatformWebViewController(
          PlatformWebViewControllerCreationParams params) =>
      dernier = FauxWebView(params);

  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
          PlatformNavigationDelegateCreationParams params) =>
      navigation = FauxNavigation(params);

  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
          PlatformWebViewWidgetCreationParams params) =>
      FauxWidgetWebView(params);
}

