// Lecteur YouTube (vendor/youtube_player_iframe, patché) :
// - le nom du lecteur est un identifiant JavaScript valide, même quand l'id de
//   la vidéo contient « - » (bug : lecteur vide sur ces bandes-annonces) ;
// - les commandes ne partent qu'une fois le lecteur prêt (événement Ready) ;
// - close() aboutit même si le lecteur n'est jamais devenu prêt (avant le
//   patch, il attendait indéfiniment et le serveur local restait ouvert) ;
// - aucun lien du lecteur (logo, titre, chaîne) ne fait quitter l'app.
// playerId et init() sont @internal : le test pilote la librairie de l'intérieur.
// ignore_for_file: invalid_use_of_internal_member
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import 'outils/faux_webview.dart';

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

  group('rien ne fait sortir de la vidéo vers YouTube', () {
    final ouverts = <String>[];

    setUp(() {
      ouverts.clear();
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel('plugins.flutter.io/url_launcher'),
              (appel) async {
        ouverts.add('${appel.arguments}');
        return true;
      });
      YoutubePlayerController.fromVideoId(videoId: 'abc');
    });
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    Future<NavigationDecision> demander(String url, {required bool page}) async =>
        await plateforme.navigation!.regle!(
            NavigationRequest(url: url, isMainFrame: page));

    test('ni le logo, ni le titre, ni la chaîne', () async {
      for (final url in [
        'https://www.youtube.com/watch?v=abc&feature=emb_logo',
        'https://www.youtube.com/watch?v=abc&feature=emb_title',
        'https://www.youtube.com/channel/UC123',
        'https://m.youtube.com/@netflix',
        'https://www.facebook.com/share',
      ]) {
        expect(await demander(url, page: true), NavigationDecision.prevent,
            reason: url);
      }
      // un lien « nouvelle fenêtre » n'est d'abord rattaché à aucune page
      expect(
          await demander('https://www.youtube.com/watch?v=abc&feature=emb_logo',
              page: false),
          NavigationDecision.prevent);
      expect(ouverts, isEmpty, reason: 'ni Safari ni YouTube ne s\'ouvrent');
    });

    test('le lecteur lui-même se charge toujours', () async {
      expect(await demander('http://127.0.0.1:51234/', page: true),
          NavigationDecision.navigate);
      expect(await demander('about:blank', page: true),
          NavigationDecision.navigate);
      expect(
          await demander('https://www.youtube.com/embed/abc?autoplay=1',
              page: false),
          NavigationDecision.navigate);
    });
  });
}
