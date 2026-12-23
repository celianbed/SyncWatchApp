// Feed Découverte :
// - une bande-annonce indisponible ne renvoie pas au début du feed (le repli
//   s'insérait avant le PageView, qui était recréé à la page 0) ;
// - le feed ne s'arrête pas : une page vide (titres déjà suivis écartés par
//   l'API) n'est pas la fin, et un échec réseau se rattrape en bout de feed ;
// - la vidéo ne s'arrête pas toute seule : ni en tournant le téléphone, ni au
//   retour sur l'onglet ou dans l'app.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:syncwatch_mobile/api/client_api.dart';
import 'package:syncwatch_mobile/ecrans/ecran_decouverte.dart';
import 'package:syncwatch_mobile/theme.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import 'outils/faux_webview.dart';

/// La fiche ouverte par « Détail », réduite au minimum.
Object _fiche(String chemin) => switch (chemin.split('/').last) {
      'plateformes' => {
          'lien': null,
          'abonnement': <Object>[],
          'gratuit': <Object>[],
          'location': <Object>[],
          'achat': <Object>[],
        },
      'vu' => {'deja_vu': false, 'nombre_visionnages': 0},
      'bande-annonce' => {'cle_youtube': null},
      'similaires' || 'casting' || 'avis' => <Object>[],
      _ => {
          'id_film': 1,
          'reference_tmdb': 1,
          'titre': 'La fiche',
          'titre_original': 'La fiche',
          'synopsis': null,
          'affiche': null,
          'duree': null,
          'date_sortie': null,
          'note_moyenne_tmdb': null,
          'genres': <String>[],
        },
    };

/// Faux serveur : [parPage] extraits par page, numérotés « Titre page-k ».
class FeedFactice {
  final pages = <int>[];
  int parPage = 3;
  Set<int> pagesVides = {}; // pages entièrement écartées par l'API
  bool enPanne = false;

  http.Client get client => MockClient((r) async {
        if (r.url.path.startsWith('/films/')) {
          return http.Response(jsonEncode(_fiche(r.url.path)), 200,
              headers: {'content-type': 'application/json; charset=utf-8'});
        }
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
  // la page du lecteur, gardée en mémoire par un test, ne répond plus au suivant
  rootBundle.clear();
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

  /// Le lecteur envoie un message à l'app, comme la page YouTube.
  Future<void> message(WidgetTester tester, Map<String, Object> contenu) async {
    final canal = plateforme.dernier!.canaux.values.single;
    canal.onMessageReceived(JavaScriptMessage(
        message: jsonEncode({...contenu, 'playerId': canal.name})));
    await tester.pump();
    await tester.pump();
  }

  /// Le lecteur a fini de se charger : ses commandes partent pour de vrai.
  /// Son petit serveur local a besoin du vrai temps, pas de celui des tests.
  Future<void> pret(WidgetTester tester) async {
    await message(tester, {'Ready': <String, Object>{}});
    for (var i = 0; i < 40 && plateforme.dernier!.scripts.isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 1));
    }
    expect(plateforme.dernier!.scripts, isNotEmpty,
        reason: "le faux lecteur n'est jamais devenu prêt");
  }

  /// Combien de fois l'app a demandé la lecture.
  int lectures() =>
      plateforme.dernier!.scripts.where((s) => s.contains('playVideo')).length;

  Future<void> tourner(WidgetTester tester, Size taille) async {
    tester.view.physicalSize = taille;
    await tester.pumpAndSettle();
  }

  testWidgets('tourner le téléphone ne recrée pas le lecteur', (tester) async {
    await ouvrir(tester, FeedFactice());
    final lecteur = tester.state(find.byType(YoutubePlayer));

    await tourner(tester, const Size(852, 393));
    expect(tester.state(find.byType(YoutubePlayer)), same(lecteur),
        reason: 'un nouveau lecteur recharge la page et reste arrêté');
    await tourner(tester, const Size(393, 852));
    expect(tester.state(find.byType(YoutubePlayer)), same(lecteur));
  });

  testWidgets('en paysage non plus, les touches ne vont pas à YouTube',
      (tester) async {
    await ouvrir(tester, FeedFactice());
    await pret(tester);
    await tourner(tester, const Size(852, 393));
    final video =
        tester.renderObject(find.byKey(const ValueKey('page YouTube')));
    final touches = tester.hitTestOnBinding(const Offset(120, 40));
    expect(touches.path.map((e) => e.target), isNot(contains(video)));

    // toucher l'écran remet le son, comme en portrait
    await tester.tapAt(const Offset(426, 200));
    await tester.pumpAndSettle();
    expect(plateforme.dernier!.scripts.where((s) => s.contains('unMute')),
        isNotEmpty);
  });

  testWidgets("l'heure et la batterie reviennent en portrait", (tester) async {
    final modes = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (appel) async {
      if (appel.method == 'SystemChrome.setEnabledSystemUIMode') {
        modes.add(appel.arguments);
      }
      return null;
    });
    await ouvrir(tester, FeedFactice());
    await tourner(tester, const Size(852, 393));
    expect(modes.last, 'SystemUiMode.immersiveSticky');
    await tourner(tester, const Size(393, 852));
    expect(modes.last, 'SystemUiMode.edgeToEdge');
  });

  testWidgets("la vidéo repart au retour sur l'onglet", (tester) async {
    await ouvrir(tester, FeedFactice());
    await pret(tester);

    Future<void> onglet(bool actif) async {
      await tester.pumpWidget(MaterialApp(
          theme: themeSyncWatch(),
          home: Scaffold(body: EcranDecouverte(actif: actif))));
      await tester.pump();
    }

    await onglet(false);
    await message(tester, {'StateChange': 2}); // YouTube confirme la pause
    final avant = lectures();
    await onglet(true);
    expect(lectures(), avant + 1);
  });

  testWidgets("la vidéo repart au retour dans l'app", (tester) async {
    await ouvrir(tester, FeedFactice());
    await pret(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await message(tester, {'StateChange': 2});
    final avant = lectures();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(lectures(), avant + 1);
  });

  testWidgets("sous une fiche ouverte, la vidéo reste en pause et l'app droite",
      (tester) async {
    final sens = <List<Object?>>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (appel) async {
      if (appel.method == 'SystemChrome.setPreferredOrientations') {
        sens.add(appel.arguments as List);
      }
      return null;
    });
    await ouvrir(tester, FeedFactice());
    await pret(tester);
    expect(sens.last, hasLength(3));

    await tester.tap(find.text('Détail'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(sens.last, ['DeviceOrientation.portraitUp'],
        reason: "une fiche n'est pas dessinée pour le paysage");
    final avant = lectures();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(lectures(), avant, reason: 'pas de son derrière la fiche');

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(lectures(), avant + 1);
    expect(sens.last, hasLength(3));
  });

  testWidgets('une fiche ouverte par une notification coupe aussi la vidéo',
      (tester) async {
    await ouvrir(tester, FeedFactice());
    await pret(tester);
    int pauses() => plateforme.dernier!.scripts
        .where((s) => s.contains('pauseVideo'))
        .length;
    final avant = pauses();
    tester.state<NavigatorState>(find.byType(Navigator)).push(
        MaterialPageRoute<void>(builder: (_) => const SizedBox.expand()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(pauses(), avant + 1);
  });
}
