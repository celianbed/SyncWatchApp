// Feed Découverte :
// - une bande-annonce indisponible ne renvoie pas au début du feed (le repli
//   s'insérait avant le PageView, qui était recréé à la page 0) ;
// - le feed ne s'arrête pas : une page vide (titres déjà suivis écartés par
//   l'API) n'est pas la fin, et un échec réseau se rattrape en bout de feed.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:syncwatch_mobile/api/client_api.dart';
import 'package:syncwatch_mobile/ecrans/ecran_decouverte.dart';
import 'package:syncwatch_mobile/theme.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import 'outils/faux_webview.dart';

/// Faux serveur : [parPage] extraits par page, numérotés « Titre page-k ».
class FeedFactice {
  final pages = <int>[];
  int parPage = 3;
  Set<int> pagesVides = {}; // pages entièrement écartées par l'API
  bool enPanne = false;

  http.Client get client => MockClient((r) async {
        if (r.url.path != '/decouverte/extraits') {
          return http.Response('[]', 200,
              headers: {'content-type': 'application/json; charset=utf-8'});
        }
        if (enPanne) {
          return http.Response('{"detail":"Erreur"}', 500,
              headers: {'content-type': 'application/json; charset=utf-8'});
        }
        final page = int.parse(r.url.queryParameters['page']!);
        pages.add(page);
        // comme l'API : sous 5 extraits, elle ajoute la page suivante (3 au plus)
        final items = <Object>[];
        for (var lue = page; lue < page + 3 && items.length < 5; lue++) {
          if (pagesVides.contains(lue)) continue;
          items.addAll([
            for (var k = 0; k < parPage; k++)
              {
                'reference_tmdb': lue * 100 + k,
                'type': 'film',
                'titre': 'Titre $lue-$k',
                'affiche': null,
                'cle_youtube': 'cle_${lue}_$k',
              }
          ]);
        }
        return http.Response(jsonEncode(items), 200,
            headers: {'content-type': 'application/json; charset=utf-8'});
      });
}

late FaussePlateforme plateforme;

Future<void> ouvrir(WidgetTester tester, FeedFactice feed) async {
  WebViewPlatform.instance = plateforme = FaussePlateforme();
  api = ClientApi(client: feed.client);
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
      theme: themeSyncWatch(),
      home: const Scaffold(body: EcranDecouverte(actif: true))));
  await tester.pump(const Duration(milliseconds: 300));
}

/// Swipe vers l'extrait suivant.
Future<void> suivant(WidgetTester tester) async {
  await tester.fling(find.byType(PageView), const Offset(0, -500), 2000);
  await tester.pumpAndSettle();
}

/// Le lecteur signale une erreur YouTube (vidéo non intégrable).
Future<void> erreurYoutube(WidgetTester tester) async {
  final canal = plateforme.dernier!.canaux.values.single;
  canal.onMessageReceived(JavaScriptMessage(
      message: jsonEncode({'PlayerError': 150, 'playerId': canal.name})));
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('une bande-annonce indisponible ne renvoie pas au début',
      (tester) async {
    final feed = FeedFactice()..parPage = 6;
    await ouvrir(tester, feed);
    final p = feed.pages.first;
    expect(find.text('Titre $p-0'), findsOneWidget);

    await suivant(tester);
    await suivant(tester);
    expect(find.text('Titre $p-2'), findsOneWidget);

    await erreurYoutube(tester);
    expect(find.text('Regarder sur YouTube'), findsOneWidget);
    expect(find.text('Titre $p-2'), findsOneWidget,
        reason: 'on reste sur la vidéo indisponible');
    expect(find.text('Titre $p-0'), findsNothing);

    await suivant(tester); // et le swipe repart de là
    expect(find.text('Titre $p-3'), findsOneWidget);
  });

  testWidgets('des pages vides ne sont pas la fin du feed', (tester) async {
    final feed = FeedFactice();
    await ouvrir(tester, feed);
    final p = feed.pages.first;
    // trois pages de suite ne contiennent que des titres déjà suivis : l'API
    // renvoie une liste vide pour chacune des deux premières
    feed.pagesVides = {p + 2, p + 3, p + 4};
    final vus = <String>{};
    for (var i = 0; i < 9; i++) {
      await suivant(tester);
      vus.addAll(tester
          .widgetList<Text>(find.textContaining('Titre '))
          .map((t) => t.data!));
    }
    expect(vus, contains('Titre ${p + 5}-0'));
  });

  testWidgets('un échec réseau se rattrape en bout de feed', (tester) async {
    final feed = FeedFactice();
    await ouvrir(tester, feed);
    final p = feed.pages.first;
    feed.enPanne = true;
    // jusqu'au bout du feed : la page suivante n'a pas pu être chargée
    for (var i = 0; i < 10 && find.text('Réessayer').evaluate().isEmpty; i++) {
      await suivant(tester);
    }
    expect(find.text('Réessayer'), findsOneWidget);

    feed.enPanne = false;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    // la page p + 1 a déjà été montrée avec la première : la suite est p + 2
    expect(find.text('Titre ${p + 2}-0'), findsOneWidget);
  });

  testWidgets("pas de doublon quand l'API a lu plusieurs pages d'un coup",
      (tester) async {
    final feed = FeedFactice();
    await ouvrir(tester, feed);
    final vus = <String>[];
    for (var i = 0; i < 8; i++) {
      final titre = tester
          .widgetList<Text>(find.textContaining('Titre '))
          .map((t) => t.data!)
          .firstWhere((t) => tester.getRect(find.text(t)).top >= 0);
      vus.add(titre);
      await suivant(tester);
    }
    expect(vus.toSet(), hasLength(vus.length));
  });

  testWidgets('tourner le téléphone garde la vidéo en cours', (tester) async {
    final feed = FeedFactice()..parPage = 6;
    await ouvrir(tester, feed);
    final p = feed.pages.first;
    await suivant(tester);
    await suivant(tester);
    expect(find.text('Titre $p-2'), findsOneWidget);

    tester.view.physicalSize = const Size(852, 393); // paysage : plein écran
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(393, 852); // retour en portrait
    await tester.pumpAndSettle();
    expect(find.text('Titre $p-2'), findsOneWidget);
  });
}
