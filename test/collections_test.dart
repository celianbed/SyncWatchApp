// Collections : collage de couverture, écran d'une collection (propriétaire
// et visiteur) et feuille de saisie.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:syncwatch_mobile/api/client_api.dart';
import 'package:syncwatch_mobile/api/session.dart';
import 'package:syncwatch_mobile/ecrans/ecran_collection.dart';
import 'package:syncwatch_mobile/modeles/modeles.dart';
import 'package:syncwatch_mobile/theme.dart';
import 'package:syncwatch_mobile/widgets/collections.dart';

Map<String, Object?> _detail({required int idAuteur, bool jeLike = false}) => {
      'id_collection': 5,
      'nom': 'Séries de Noël',
      'description': null,
      'est_publique': true,
      'auteur': {'id_utilisateur': idAuteur, 'pseudo': 'lea', 'avatar': null},
      'nombre_elements': 3,
      'nombre_likes': jeLike ? 1 : 0,
      'je_like': jeLike,
      'affiches': ['/a.jpg', '/b.jpg', '/c.jpg'],
      'genres': <String>[],
      'date_creation': '2026-12-01T10:00:00Z',
      'date_modification': '2026-12-01T10:00:00Z',
      'contient': null,
      'elements': [
        for (final (i, titre) in ['Klaus', 'Gilmore Girls', 'The Holiday'].indexed)
          {
            'id_element': 10 + i,
            'position': i + 1,
            'type': 'film',
            'reference_tmdb': 100 + i,
            'titre': titre,
            'affiche': '/${'abc'[i]}.jpg',
            'image_de_fond': null,
            'date_sortie': '2019-11-08',
            'note_moyenne': 7.0,
          }
      ],
    };

class _Api {
  final int idAuteur;
  final ecritures = <String>[];
  _Api(this.idAuteur);

  http.Client get client => MockClient((r) async {
        if (r.method != 'GET') {
          ecritures.add('${r.method} ${r.url.path} ${r.body}'.trim());
          return http.Response('', 204);
        }
        return http.Response(jsonEncode(_detail(idAuteur: idAuteur)), 200,
            headers: {'content-type': 'application/json; charset=utf-8'});
      });
}

Session _moi() => Session()
  ..utilisateur = Utilisateur.depuisJson({
    'id_utilisateur': 1,
    'adresse_mail': 'moi@example.com',
    'pseudo': 'moi',
    'avatar': null,
    'date_inscription': '2026-01-01T00:00:00Z',
  });

Future<void> _ouvrir(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(400, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(ChangeNotifierProvider.value(
    value: _moi(),
    child: MaterialApp(
        theme: themeSyncWatch(),
        home: const EcranCollection(idCollection: 5)),
  ));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  test('le collage ne pose que des grilles pleines, 9 affiches au plus', () {
    expect([for (var n = 0; n <= 12; n++) CouvertureCollection.nombrePose(n)],
        [0, 1, 2, 3, 4, 4, 6, 6, 6, 9, 9, 9, 9]);
  });

  testWidgets('le propriétaire réorganise à la demande, par poignées',
      (tester) async {
    final faux = _Api(1);
    api = ClientApi(client: faux.client);
    await _ouvrir(tester);

    expect(find.text('Ta collection'), findsOneWidget);
    expect(find.byIcon(Icons.drag_handle), findsNothing);
    await tester.tap(find.text('Réorganiser'));
    await tester.pump();
    expect(find.byIcon(Icons.drag_handle), findsNWidgets(3));
    expect(find.text('Terminé'), findsOneWidget);
  });

  testWidgets('un visiteur like la collection', (tester) async {
    final faux = _Api(2);
    api = ClientApi(client: faux.client);
    await _ouvrir(tester);

    expect(find.text('par lea'), findsOneWidget);
    expect(find.text('Réorganiser'), findsNothing);
    await tester.tap(find.text('J’aime'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(faux.ecritures, contains('POST /collections/5/like'));
    expect(find.text('Tu aimes cette collection'), findsOneWidget);
  });

  testWidgets('la feuille de saisie exige un nom et rend la visibilité choisie',
      (tester) async {
    SaisieCollection? saisie;
    await tester.pumpWidget(MaterialApp(
      theme: themeSyncWatch(),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => saisie = await saisirCollection(context),
            child: const Text('ouvrir'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();

    final creer = find.widgetWithText(ElevatedButton, 'Créer la collection');
    expect(tester.widget<ElevatedButton>(creer).onPressed, isNull);

    await tester.enterText(find.byType(TextField).first, '  Films cultes ');
    await tester.tap(find.text('Publique'));
    await tester.pump();
    await tester.tap(creer);
    await tester.pumpAndSettle();

    expect(saisie, (nom: 'Films cultes', description: null, estPublique: true));
  });
}
