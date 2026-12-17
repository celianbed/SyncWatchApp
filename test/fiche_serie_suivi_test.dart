// Une série ne pouvait pas être mise « à voir » depuis sa fiche : le bouton
// Suivre la passait directement « En cours ». Et aucun bouton ne la mettait en
// favori, alors que l'API le permet. Ces tests verrouillent les deux entrées.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:syncwatch_mobile/api/client_api.dart';
import 'package:syncwatch_mobile/ecrans/ecran_fiche_serie.dart';
import 'package:syncwatch_mobile/theme.dart';

const _ref = 1399;

/// Réseau doublé qui tient le suivi de la série comme le ferait l'API.
class ApiSuivi {
  Map<String, Object?>? suivi; // null : série non suivie
  final ecritures = <String>[];

  ApiSuivi({this.suivi});

  http.Client get client => MockClient((requete) async {
        final chemin = requete.url.path;
        Object? corps;
        if (chemin == '/series/$_ref') {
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
        } else if (chemin == '/series/$_ref/suivre') {
          final envoye = requete.body.isEmpty
              ? const <String, Object?>{}
              : jsonDecode(requete.body) as Map<String, Object?>;
          if (envoye.isNotEmpty) {
            ecritures.add('${requete.method} ${jsonEncode(envoye)}');
          }
          if (requete.method == 'POST') {
            suivi = {'statut_suivi': envoye['statut_suivi'], 'favori': false};
          } else if (suivi == null) {
            return http.Response('{"detail":"Série non suivie."}', 404,
                headers: {'content-type': 'application/json; charset=utf-8'});
          } else {
            suivi = {...suivi!, ...envoye};
          }
          corps = suivi;
        } else if (chemin == '/series/$_ref/saisons') {
          if (suivi == null) return http.Response('{"detail":"absent"}', 404);
          corps = <Object>[];
        } else if (chemin == '/series/$_ref/plateformes') {
          corps = {'lien': null, 'abonnement': <Object>[], 'gratuit': <Object>[],
                   'location': <Object>[], 'achat': <Object>[]};
        } else if (chemin.endsWith('/similaires') ||
            chemin.endsWith('/progression-abonnements') ||
            chemin == '/avis/abonnements' ||
            chemin == '/avis/moi') {
          corps = <Object>[];
        } else {
          return http.Response('{"detail":"inattendu"}', 404);
        }
        return http.Response(jsonEncode(corps), 200,
            headers: {'content-type': 'application/json; charset=utf-8'});
      });
}

Future<void> ouvrirFiche(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(800, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
      theme: themeSyncWatch(),
      home: const EcranFicheSerie(referenceTmdb: _ref)));
  await tester.pump(const Duration(milliseconds: 500));
}

final aVoirPlusTard = find.widgetWithText(OutlinedButton, 'À voir plus tard');

void main() {
  testWidgets('une série non suivie se met de côté sans être commencée',
      (tester) async {
    final faux = ApiSuivi();
    api = ClientApi(client: faux.client);
    await ouvrirFiche(tester);

    expect(aVoirPlusTard, findsOneWidget);
    await tester.tap(aVoirPlusTard);
    await tester.pump(const Duration(milliseconds: 500));

    expect(faux.ecritures, contains('POST {"statut_suivi":"a_voir"}'));
    expect(find.text('Suivie · À voir'), findsOneWidget);
    expect(aVoirPlusTard, findsNothing);
  });

  testWidgets('le bouton Suivre la commence toujours', (tester) async {
    final faux = ApiSuivi();
    api = ClientApi(client: faux.client);
    await ouvrirFiche(tester);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Suivre'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(faux.ecritures, contains('POST {"statut_suivi":"en_cours"}'));
  });

  testWidgets('pas de cœur sur une série non suivie', (tester) async {
    api = ClientApi(client: ApiSuivi().client);
    await ouvrirFiche(tester);
    expect(find.byTooltip('Ajouter aux favoris'), findsNothing);
  });

  testWidgets('le cœur met une série suivie en favori, et se retire',
      (tester) async {
    final faux = ApiSuivi(suivi: {'statut_suivi': 'en_cours', 'favori': false});
    api = ClientApi(client: faux.client);
    await ouvrirFiche(tester);

    await tester.tap(find.byTooltip('Ajouter aux favoris'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(faux.ecritures, contains('PATCH {"favori":true}'));
    expect(faux.suivi!['favori'], isTrue);
    expect(find.byTooltip('Retirer des favoris'), findsOneWidget);

    await tester.tap(find.byTooltip('Retirer des favoris'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(faux.ecritures, contains('PATCH {"favori":false}'));
    expect(faux.suivi!['favori'], isFalse);
  });
}
