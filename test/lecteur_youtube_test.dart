// Lecteur YouTube (vendor/youtube_player_iframe, patché) :
// - le nom du lecteur est un identifiant JavaScript valide, même quand l'id de
//   la vidéo contient « - » (bug : lecteur vide sur ces bandes-annonces) ;
// - les commandes ne partent qu'une fois le lecteur prêt (événement Ready) ;
// - close() aboutit même si le lecteur n'est jamais devenu prêt (avant le
//   patch, il attendait indéfiniment et le serveur local restait ouvert).
// playerId et init() sont @internal : le test pilote la librairie de l'intérieur.
// ignore_for_file: invalid_use_of_internal_member
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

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

  @override
  Future<void> setOnNavigationRequest(NavigationRequestCallback f) async {}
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

class FaussePlateforme extends WebViewPlatform {
  FauxWebView? dernier;

  @override
  PlatformWebViewController createPlatformWebViewController(
          PlatformWebViewControllerCreationParams params) =>
      dernier = FauxWebView(params);

  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
          PlatformNavigationDelegateCreationParams params) =>
      FauxNavigation(params);
}

/// Laisse s'écouler les futures en attente (chargement, serveur local…).
Future<void> laisserFiler() => Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FaussePlateforme plateforme;

  setUp(() => WebViewPlatform.instance = plateforme = FaussePlateforme());

  /// Simule l'événement Ready envoyé par la page une fois l'API YouTube chargée.
  void lecteurPret(YoutubePlayerController c) =>
      plateforme.dernier!.canaux[c.playerId]!.onMessageReceived(
          JavaScriptMessage(
              message: jsonEncode({'Ready': {}, 'playerId': c.playerId})));

  Iterable<String> chargementsVideo() =>
      plateforme.dernier!.scripts.where((s) => s.contains('loadVideoById'));

  test('nom du lecteur valide en JavaScript, même avec un tiret dans l\'id',
      () {
    // la page l'utilise tel quel : `<nom>.postMessage(...)`. Avec « - », le
    // JavaScript lisait une soustraction et aucun message ne remontait.
    for (final id in ['0dclNQV71-k', '-Gbb_JIht8k', 'yHNethmztZc']) {
      final c = YoutubePlayerController.fromVideoId(videoId: id);
        expect(c.playerId, matches(RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$')),
          reason: id);
    }
  });

  test('la vidéo n\'est demandée qu\'une fois le lecteur prêt', () async {
    final c = YoutubePlayerController.fromVideoId(
        videoId: '0dclNQV71-k', autoPlay: true);
    await c.init(); // la page a commencé à charger…
    await laisserFiler();
    // … mais l'API YouTube pas encore : rien ne doit partir dans le vide
    expect(chargementsVideo(), isEmpty);

    lecteurPret(c);
    await laisserFiler();
    expect(chargementsVideo(), hasLength(1));
    expect(chargementsVideo().single, contains('0dclNQV71-k'));
    await c.close();
  });

  test('une commande envoyée après Ready part tout de suite', () async {
    final c = YoutubePlayerController();
    await c.init();
    lecteurPret(c);
    await laisserFiler();
    await c.loadVideoById(videoId: 'yHNethmztZc');
    expect(chargementsVideo().single, contains('yHNethmztZc'));
    await c.close();
  });

  test('fermer avant que le lecteur soit prêt ne bloque pas', () async {
    final c = YoutubePlayerController.fromVideoId(videoId: 'abc', autoPlay: true);
    await c.init();
    // feuille refermée pendant le chargement : close() doit aboutir (sinon le
    // serveur local du lecteur ne serait jamais arrêté)
    await c.close().timeout(const Duration(seconds: 2));
    expect(plateforme.dernier!.scripts.where((s) => s.contains('stopVideo')),
        isEmpty);
  });
}
