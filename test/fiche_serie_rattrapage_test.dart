// « J'en suis là » : cocher un épisode au milieu d'une série propose de cocher
// tout ce qui précède, saisons d'avant comprises. Avant, il fallait cocher
// chaque épisode un par un.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:syncwatch_mobile/api/client_api.dart';
import 'package:syncwatch_mobile/ecrans/ecran_fiche_serie.dart';
import 'package:syncwatch_mobile/theme.dart';

const _ref = 1399;

/// Saison 0 (1 hors-série), saison 1 (2 épisodes), saison 2 (3 épisodes, le
/// dernier pas encore diffusé). L'id vaut saison × 100 + numéro.
class ApiSerie {
  final appels = <String>[];
  bool rattrapageRefuse = false;

  Map<String, Object?> _saison(int num, int nombre) => {
        'id_saison': num + 1,
        'num_saison': num,
        'titre': null,
        'episodes': [
          for (var e = 1; e <= nombre; e++)
            {
              'id_episode': num * 100 + e,
              'num_episode': e,
              'titre': 'Titre $num-$e',
              'duree': 55,
              'date_diffusion': num == 2 && e == 3 ? null : '2011-04-17',
              'vu': false,
            }
        ],
      };

  http.Client get client => MockClient((requete) async {
        final chemin = requete.url.path;
        appels.add('${requete.method} $chemin');
        Object? corps;
        if (chemin.endsWith('/vu-jusqu-ici')) {
          if (rattrapageRefuse) {
            return http.Response('{"detail":"Épisode introuvable."}', 404,
                headers: {'content-type': 'application/json; charset=utf-8'});
          }
          corps = {'episodes_marques': 3};
        } else if (chemin.startsWith('/episodes/')) {
          if (requete.method == 'DELETE') return http.Response('', 204);
          corps = {
            'id_episode': 1,
            'date_visionnage': '2026-09-06T20:00:00',
            'nombre_revisionnage': 0,
          };
        } else if (chemin == '/series/$_ref') {
          corps = {
            'id_serie': 1,
            'reference_tmdb': _ref,
            'titre': 'Game of Thrones',
            'synopsis': null,
            'affiche': null,
            'image_de_fond': null,
            'statut_diffusion': 'Ended',
            'date_premiere_diffusion': '2011-04-17',
            'note_moyenne_tmdb': 8.4,
            'genres': <Object>[],
          };
        } else if (chemin == '/series/$_ref/saisons') {
          corps = [_saison(0, 1), _saison(1, 2), _saison(2, 3)];
        } else if (chemin == '/series/$_ref/suivre') {
          corps = {'statut_suivi': 'en_cours', 'favori': false};
        } else if (chemin == '/series/$_ref/plateformes') {
          corps = {
            'lien': null,
            'abonnement': <Object>[],
            'gratuit': <Object>[],
            'location': <Object>[],
            'achat': <Object>[]
          };
        } else if (chemin.endsWith('/similaires') ||
            chemin.endsWith('/progression-abonnements') ||
            chemin.startsWith('/avis/')) {
          corps = <Object>[];
        } else {
          return http.Response('{"detail":"inattendu"}', 404);
        }
        return http.Response(jsonEncode(corps), 200,
            headers: {'content-type': 'application/json; charset=utf-8'});
      });
}

Future<void> _attendre(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _ouvrir(WidgetTester tester, ApiSerie faux, int saison) async {
  api = ClientApi(client: faux.client);
  await tester.binding.setSurfaceSize(const Size(800, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
      theme: themeSyncWatch(),
      home: const EcranFicheSerie(referenceTmdb: _ref)));
  await _attendre(tester);
  await tester.tap(find.text('Saison $saison'));
  await _attendre(tester);
}

bool _vu(WidgetTester tester, String titre) =>
    tester
        .widget<Icon>(find.descendant(
            of: find.widgetWithText(ListTile, titre),
            matching: find.byType(Icon)))
        .icon ==
    Icons.check_circle;

void main() {
  testWidgets('cocher au milieu propose de cocher tout ce qui précède',
      (tester) async {
    final faux = ApiSerie();
    await _ouvrir(tester, faux, 2);
    expect(find.text('Tout cocher'), findsNothing);

    await tester.tap(find.text('Titre 2-2'));
    await _attendre(tester);
    // S1E1, S1E2 et S2E1 ; pas le hors-série
    expect(find.text('Il reste 3 épisodes à cocher avant S02E02'),
        findsOneWidget);

    await tester.tap(find.text('Tout cocher'));
    await _attendre(tester);
    expect(faux.appels, contains('POST /episodes/202/vu-jusqu-ici'));
    expect(_vu(tester, 'Titre 2-1'), isTrue);
    expect(_vu(tester, 'Titre 2-3'), isFalse, reason: 'pas encore diffusé');
    expect(find.text('Tout cocher'), findsNothing);
    // les cartes des saisons, derrière la feuille
    expect(find.text('2 / 2 ✓'), findsOneWidget);
  });

  testWidgets('rien à proposer quand on regarde dans l\'ordre',
      (tester) async {
    await _ouvrir(tester, ApiSerie(), 1);
    await tester.tap(find.text('Titre 1-1'));
    await _attendre(tester);
    await tester.tap(find.text('Titre 1-2'));
    await _attendre(tester);
    expect(find.text('Tout cocher'), findsNothing);
  });

  testWidgets('décocher l\'épisode retire la proposition', (tester) async {
    await _ouvrir(tester, ApiSerie(), 1);
    await tester.tap(find.text('Titre 1-2'));
    await _attendre(tester);
    expect(find.text('Il reste 1 épisode à cocher avant S01E02'),
        findsOneWidget);
    await tester.tap(find.text('Titre 1-2'));
    await _attendre(tester);
    expect(find.text('Tout cocher'), findsNothing);
  });

  testWidgets('un échec remet les coches comme elles étaient', (tester) async {
    final faux = ApiSerie()..rattrapageRefuse = true;
    await _ouvrir(tester, faux, 2);
    await tester.tap(find.text('Titre 2-2'));
    await _attendre(tester);
    await tester.tap(find.text('Tout cocher'));
    await _attendre(tester);
    expect(_vu(tester, 'Titre 2-1'), isFalse);
    expect(_vu(tester, 'Titre 2-2'), isTrue, reason: 'cochée à part');
    expect(find.text('Tout cocher'), findsOneWidget);
  });
}
