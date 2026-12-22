// L'écran Statistiques : filtres, affichage selon les données, erreurs.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:syncwatch_mobile/api/client_api.dart';
import 'package:syncwatch_mobile/ecrans/ecran_stats.dart';
import 'package:syncwatch_mobile/modeles/modeles.dart';
import 'package:syncwatch_mobile/theme.dart';
import 'package:syncwatch_mobile/util/format.dart';
import 'package:syncwatch_mobile/widgets/affiche_tmdb.dart';
import 'package:syncwatch_mobile/widgets/graphiques_stats.dart';

Map<String, Object?> stats({
  int minutes = 330,
  int? avant = 200,
  int episodes = 5,
  int films = 1,
  int rattrapes = 0,
  double? ecartTmdb = -0.8,
  Map<String, int> statuts = const {'terminee': 2, 'en_cours': 3, 'a_voir': 9},
}) => {
  'minutes': minutes,
  'minutes_precedentes': avant,
  'episodes': episodes,
  'films': films,
  'series': 2,
  'episodes_rattrapes': rattrapes,
  'unite': 'jour',
  'activite': [
    for (var j = 16; j <= 22; j++)
      {
        'debut': '2026-12-$j',
        'episodes': j == 20 ? episodes : 0,
        'films': j == 20 ? films : 0,
        'minutes': j == 20 ? minutes : 0,
      },
  ],
  'jour_prefere': 7,
  'rythme': {
    'jours_consecutifs': 3,
    'record_consecutifs': 12,
    'meilleur_jour': {
      'jour': '2026-12-20',
      'visionnages': 6,
      'minutes': minutes,
    },
    'calendrier': [
      {'jour': '2026-12-20', 'visionnages': 6, 'minutes': minutes},
    ],
  },
  'titres': [
    {
      'type': 'serie',
      'reference_tmdb': 1,
      'titre': 'The Bear',
      'affiche': null,
      'minutes': 210,
      'visionnages': 5,
    },
  ],
  'genres': [
    {'id_genre': 18, 'libelle': 'Drame', 'minutes': 330, 'part': 100},
    {
      'id_genre': 10765,
      'libelle': 'Science-Fiction & Fantastique',
      'minutes': 80,
      'part': 24,
    },
  ],
  'acteurs': [
    {'id_acteur': 1, 'nom': 'Jeremy Allen White', 'photo': null, 'titres': 2},
  ],
  'notes': {
    'repartition': [0, 0, 0, 0, 1, 0, 2, 4, 1, 1],
    'total': 9,
    'moyenne': 7.8,
    'ecart_tmdb': ecartTmdb,
  },
  'statuts': statuts,
};

Map<String, Object?> vides() => {
  ...stats(minutes: 0, avant: 0, episodes: 0, films: 0, statuts: const {}),
  'series': 0,
  'jour_prefere': null,
  'rythme': {
    'jours_consecutifs': 0,
    'record_consecutifs': 0,
    'meilleur_jour': null,
    'calendrier': <Object>[],
  },
  'titres': <Object>[],
  'genres': <Object>[],
  'acteurs': <Object>[],
  'notes': {
    'repartition': List.filled(10, 0),
    'total': 0,
    'moyenne': null,
    'ecart_tmdb': null,
  },
};

final demandes = <String>[];

/// [repondre] reçoit « periode/type » et rend le corps, ou une erreur HTTP.
void doubler(FutureOr<Object?> Function(String filtre) repondre) {
  demandes.clear();
  api = ClientApi(
    client: MockClient((requete) async {
      final p = requete.url.queryParameters;
      final filtre = '${p['periode']}/${p['type']}';
      demandes.add(filtre);
      final corps = await repondre(filtre);
      return http.Response(
        jsonEncode(corps ?? {'detail': 'Panne simulée.'}),
        corps == null ? 400 : 200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
}

Future<void> ouvrir(
  WidgetTester tester, {
  Size? ecran,
  double texte = 1,
}) async {
  // assez haut pour que toute la liste soit construite
  tester.view.physicalSize = ecran ?? const Size(402, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: themeSyncWatch(),
      home: MediaQuery.withClampedTextScaling(
        minScaleFactor: texte,
        maxScaleFactor: texte,
        child: const Scaffold(body: EcranStats(actif: true)),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> toucher(WidgetTester tester, Finder cible) async {
  await tester.tap(cible);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('tous les blocs s\'affichent', (tester) async {
    doubler((_) => stats());
    await ouvrir(tester);

    expect(demandes, ['30j/tout']);
    expect(find.text('5 h 30'), findsWidgets);
    expect(
      find.text('2 h 10 de plus que les 30 jours d’avant'),
      findsOneWidget,
    );
    expect(find.text('Tu regardes surtout le dimanche.'), findsOneWidget);
    expect(find.text('The Bear'), findsOneWidget);
    expect(find.text('24 %'), findsOneWidget);
    expect(find.text('Jeremy Allen White'), findsOneWidget);
    expect(find.text('9 notes · ★ 7,8 en moyenne'), findsOneWidget);
    expect(
      find.text('Tu notes dur : 0,8 point sous la moyenne TMDB.'),
      findsOneWidget,
    );
    // les 9 séries « À voir » ne sont pas commencées
    expect(find.text('2 terminées sur 5 commencées'), findsOneWidget);
  });

  testWidgets('les deux filtres se combinent', (tester) async {
    doubler((_) => stats());
    await ouvrir(tester);
    await toucher(tester, find.text('12 mois'));
    await toucher(tester, find.widgetWithText(ChoiceChip, 'Films'));
    expect(demandes, ['30j/tout', '12m/tout', '12m/film']);
    // plus rien qui parle d'épisodes dans le résumé
    expect(find.text('épisodes'), findsNothing);
  });

  testWidgets('revenir à un filtre déjà vu ne rappelle pas l\'API', (
    tester,
  ) async {
    doubler((_) => stats());
    await ouvrir(tester);
    await toucher(tester, find.text('7 jours'));
    await toucher(tester, find.text('30 jours'));
    expect(demandes, ['30j/tout', '7j/tout']);
  });

  testWidgets('la réponse tardive d\'un filtre quitté est ignorée', (
    tester,
  ) async {
    final lente = Completer<Object?>();
    doubler(
      (filtre) => filtre == '7j/tout'
          ? lente.future
          : stats(minutes: filtre == '12m/tout' ? 6000 : 330),
    );
    await ouvrir(tester);
    await toucher(tester, find.text('7 jours'));
    await toucher(tester, find.text('12 mois'));
    expect(find.text('4 j 4 h'), findsOneWidget);

    lente.complete(stats(minutes: 61));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('4 j 4 h'), findsOneWidget);
    expect(find.text('1 h 01'), findsNothing);
  });

  testWidgets('une écriture vide les filtres gardés et recharge', (
    tester,
  ) async {
    doubler((_) => stats());
    await ouvrir(tester);
    await toucher(tester, find.text('7 jours'));
    api.revision.value++;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await toucher(tester, find.text('30 jours'));
    expect(demandes, ['30j/tout', '7j/tout', '7j/tout', '30j/tout']);
  });

  testWidgets('une panne s\'affiche et se réessaie', (tester) async {
    var panne = true;
    doubler((_) => panne ? null : stats());
    await ouvrir(tester);
    expect(find.text('Panne simulée.'), findsOneWidget);
    // les filtres restent là : on peut en changer malgré la panne
    expect(find.text('12 mois'), findsOneWidget);

    panne = false;
    await toucher(tester, find.text('Réessayer'));
    expect(find.text('The Bear'), findsOneWidget);
  });

  testWidgets('toucher un genre ou un acteur montre ses titres, avec les '
      'filtres en cours', (tester) async {
    final adresses = <String>[];
    api = ClientApi(
      client: MockClient((requete) async {
        adresses.add('${requete.url}'.replaceFirst(ClientApi.urlBase, ''));
        return http.Response(
          jsonEncode(
            requete.url.path == '/stats/titres' ? (stats()['titres']) : stats(),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    await ouvrir(tester);
    await toucher(tester, find.text('12 mois'));

    await tester.tap(find.text('Drame'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Drame'), findsOneWidget);
    expect(find.byType(AfficheTmdb), findsOneWidget);
    expect(adresses.last, '/stats/titres?periode=12m&type=tout&id_genre=18');

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jeremy Allen White'));
    await tester.pumpAndSettle();
    expect(adresses.last, '/stats/titres?periode=12m&type=tout&id_acteur=1');
  });

  testWidgets('période vide : un mot, pas des graphiques à zéro', (
    tester,
  ) async {
    doubler((_) => vides());
    await ouvrir(tester);
    expect(
      find.textContaining('rien regardé ces 30 derniers jours'),
      findsOneWidget,
    );
    expect(find.byType(GraphiqueActivite), findsNothing);
    expect(find.byType(CalendrierActivite), findsNothing);
    expect(find.byType(GraphiqueNotes), findsNothing);
  });

  testWidgets('les épisodes rattrapés sont expliqués', (tester) async {
    doubler(
      (f) => stats(rattrapes: 60, avant: f.startsWith('tout') ? null : 200),
    );
    await ouvrir(tester);
    expect(find.textContaining('Sans compter'), findsOneWidget);
    await toucher(tester, find.text('Tout').first);
    expect(find.textContaining('absents du graphique'), findsOneWidget);
  });

  testWidgets('toucher une barre donne son détail', (tester) async {
    doubler((_) => stats());
    await ouvrir(tester);
    final cadre = tester.getRect(find.byType(GraphiqueActivite));
    // cinquième barre sur sept : le dimanche 20
    await tester.tapAt(
      Offset(cadre.left + cadre.width * 4.5 / 7, cadre.center.dy),
    );
    await tester.pump();
    expect(
      find.text('dimanche 20 déc. · 5 ép. · 1 film · 5 h 30'),
      findsOneWidget,
    );
  });

  testWidgets('toucher un jour du calendrier donne son détail', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: themeSyncWatch(),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 338,
              child: CalendrierActivite(
                aujourdhui: DateTime(2026, 12, 22),
                jours: [
                  JourActif.depuisJson({
                    'jour': '2026-12-20',
                    'visionnages': 6,
                    'minutes': 330,
                  }),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final grille = tester.getRect(
      find
          .descendant(
            of: find.byType(CalendrierActivite),
            matching: find.byType(CustomPaint),
          )
          .first,
    );
    final pas = (338 + 2.5) / 26;
    // avant-dernière semaine, septième ligne : le dimanche 20
    await tester.tapAt(grille.topLeft + Offset(24.5 * pas, 6.5 * pas));
    await tester.pump();
    expect(find.text('dimanche 20 déc. · 6 vus · 5 h 30'), findsOneWidget);
  });

  testWidgets('changer de période en pleine animation ne déborde pas', (
    tester,
  ) async {
    // des épisodes seuls, puis des films : les barres n'ont plus le même
    // découpage, et l'ancienne hauteur ne vaut plus rien pour la nouvelle
    doubler((f) => f.startsWith('12m') ? stats(films: 40) : stats(films: 0));
    await ouvrir(tester);
    await tester.tap(find.text('12 mois'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.takeException(), isNull);
    }
  });

  for (final (nom, taille, texte) in [
    ('petit iPhone', const Size(320, 3200), 1.0),
    ('texte agrandi', const Size(375, 4000), 1.5),
  ]) {
    testWidgets('rien ne déborde : $nom', (tester) async {
      doubler((_) => stats(minutes: 100000, rattrapes: 60));
      await ouvrir(tester, ecran: taille, texte: texte);
      expect(tester.takeException(), isNull);
      expect(find.text('The Bear'), findsOneWidget);
    });
  }

  test('durées longues et décimales à la française', () {
    expect(formatDureeLongue(45), '45 min');
    expect(formatDureeLongue(320), '5 h 20');
    expect(formatDuree(189), '3 h 09');
    expect(formatDureeLongue(24 * 60), '1 j');
    expect(formatDureeLongue(86 * 60), '3 j 14 h');
    expect(formatDecimal(7.8), '7,8');
    expect(formatDecimal(1), '1');
  });
}
