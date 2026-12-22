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
import 'package:syncwatch_mobile/widgets/calendrier_activite.dart';

Map<String, Object?> stats({
  int minutes = 330,
  int? avant = 200,
  int episodes = 5,
  int films = 1,
  int rattrapes = 0,
}) => {
  'minutes': minutes,
  'minutes_precedentes': avant,
  'episodes': episodes,
  'films': films,
  'series': 2,
  'episodes_rattrapes': rattrapes,
  'calendrier': [
    {
      'jour': '2026-12-20',
      'visionnages': 6,
      'minutes': minutes,
      'titres': ['Heat', 'The Bear'],
    },
  ],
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
};

Map<String, Object?> vides() => {
  ...stats(minutes: 0, avant: 0, episodes: 0, films: 0),
  'series': 0,
  'calendrier': <Object>[],
  'titres': <Object>[],
  'genres': <Object>[],
  'acteurs': <Object>[],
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
    expect(
      find.text('Ces 30 derniers jours, tu as regardé'),
      findsOneWidget,
    );
    expect(find.text('5 h 30'), findsOneWidget);
    expect(find.text('de séries et de films'), findsOneWidget);
    expect(
      find.text('2 h 10 de plus que les 30 jours d’avant'),
      findsOneWidget,
    );
    // ce qu'on a regardé d'abord, quand ensuite, puis les goûts
    final blocs = [
      find.text('The Bear'),
      find.byType(CalendrierActivite),
      find.text('24 %'),
      find.text('Jeremy Allen White'),
    ].map((bloc) => tester.getTopLeft(bloc).dy).toList();
    expect(blocs, [...blocs]..sort());
  });

  testWidgets('les deux filtres se combinent', (tester) async {
    doubler((_) => stats());
    await ouvrir(tester);
    await toucher(tester, find.text('12 mois'));
    await toucher(tester, find.widgetWithText(ChoiceChip, 'Films'));
    expect(demandes, ['30j/tout', '12m/tout', '12m/film']);
    // plus rien qui parle de séries ni d'épisodes dans le résumé
    expect(find.text('de films'), findsOneWidget);
    expect(find.text('épisodes'), findsNothing);

    await toucher(tester, find.widgetWithText(ChoiceChip, 'Séries'));
    expect(find.text('de séries'), findsOneWidget);
    await toucher(tester, find.text('Tout').first);
    expect(find.text('Depuis le début, tu as regardé'), findsOneWidget);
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

  testWidgets('période vide : un mot, et le calendrier s\'il a de quoi', (
    tester,
  ) async {
    doubler(
      (f) => f.startsWith('7j')
          ? {...vides(), 'calendrier': stats()['calendrier']}
          : vides(),
    );
    await ouvrir(tester);
    expect(
      find.text('Tu n’as rien regardé ces 30 derniers jours.'),
      findsOneWidget,
    );
    expect(find.text('Les plus regardés'), findsNothing);
    expect(find.byType(CalendrierActivite), findsNothing);

    await toucher(tester, find.text('7 jours'));
    expect(
      find.text('Tu n’as rien regardé ces 7 derniers jours.'),
      findsOneWidget,
    );
    expect(find.byType(CalendrierActivite), findsOneWidget);
  });

  testWidgets('les épisodes rattrapés sont expliqués', (tester) async {
    doubler(
      (f) => stats(rattrapes: 60, avant: f.startsWith('tout') ? null : 200),
    );
    await ouvrir(tester);
    expect(find.textContaining('Sans compter'), findsOneWidget);
    await toucher(tester, find.text('Tout').first);
    expect(find.textContaining('absents du calendrier'), findsOneWidget);
  });

  testWidgets('toucher un jour du calendrier dit ce qui a été vu', (
    tester,
  ) async {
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
                    'titres': ['Heat', 'The Bear'],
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
    expect(find.text('Heat, The Bear'), findsOneWidget);

    // la veille, rien
    await tester.tapAt(grille.topLeft + Offset(24.5 * pas, 5.5 * pas));
    await tester.pump();
    expect(find.text('samedi 19 déc.'), findsOneWidget);
    expect(find.text('Rien de vu'), findsOneWidget);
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

  test('durées longues à la française', () {
    expect(formatDureeLongue(45), '45 min');
    expect(formatDureeLongue(320), '5 h 20');
    expect(formatDuree(189), '3 h 09');
    expect(formatDureeLongue(24 * 60), '1 j');
    expect(formatDureeLongue(86 * 60), '3 j 14 h');
  });
}
