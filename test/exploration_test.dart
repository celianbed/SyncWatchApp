// Accueil enrichi (1.2) :
//  - « Reprendre une série » répétait « À regarder ce soir » : remplacé par
//    « Tu pourrais aimer » ;
//  - des puces de genres en haut, des rangées thématiques en plus ;
//  - « Voir tout » ne montrait que les 20 titres de la rangée : il charge
//    désormais la suite page par page.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:syncwatch_mobile/api/client_api.dart';
import 'package:syncwatch_mobile/ecrans/ecran_accueil.dart';
import 'package:syncwatch_mobile/ecrans/ecran_liste_resultats.dart';
import 'package:syncwatch_mobile/modeles/modeles.dart';
import 'package:syncwatch_mobile/theme.dart';
import 'package:syncwatch_mobile/widgets/exploration.dart';

ResultatRecherche _titre(int ref, [String type = 'film']) =>
    ResultatRecherche.depuisJson(_json(ref, type));

Map<String, Object?> _json(int ref, [String type = 'film']) => {
      'reference_tmdb': ref,
      'type': type,
      'titre': 'Titre $ref',
      'affiche': null,
      'image_de_fond': null,
      'date_sortie': null,
      'note_moyenne': null,
    };

void main() {
  group('Voir tout paginé', () {
    testWidgets('charge la page suivante en défilant, sans doublon, et '
        's\'arrête à la page vide', (tester) async {
      final pages = <int>[];
      Future<List<ResultatRecherche>> charger(int page) async {
        pages.add(page);
        return switch (page) {
          1 => [for (var i = 1; i <= 30; i++) _titre(i)],
          // TMDB décale parfois un titre d'une page à l'autre
          2 => [_titre(30), for (var i = 31; i <= 45; i++) _titre(i)],
          _ => <ResultatRecherche>[],
        };
      }

      await tester.pumpWidget(MaterialApp(
          theme: themeSyncWatch(),
          home: EcranListeResultats.paginee(
              titre: 'Comédie', chargerPage: charger)));
      await tester.pumpAndSettle();
      expect(pages, [1]);

      for (var i = 0; i < 6; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
        await tester.pumpAndSettle();
      }
      expect(pages, [1, 2, 3]); // la page 3, vide, clôt la liste
      final grille = tester.widget<SliverGrid>(find.byType(SliverGrid));
      expect((grille.delegate as SliverChildBuilderDelegate).childCount, 45);
    });

    testWidgets('un échec se réessaie', (tester) async {
      var essais = 0;
      Future<List<ResultatRecherche>> charger(int page) async {
        essais++;
        if (essais == 1) throw ExceptionApi(0, 'Réseau indisponible.');
        return [_titre(1)];
      }

      await tester.pumpWidget(MaterialApp(
          theme: themeSyncWatch(),
          home: EcranListeResultats.paginee(titre: 'x', chargerPage: charger)));
      await tester.pumpAndSettle();
      expect(find.text('Réseau indisponible.'), findsOneWidget);

      await tester.tap(find.text('Réessayer'));
      await tester.pumpAndSettle();
      expect(find.text('Réseau indisponible.'), findsNothing);
    });
  });

  test('le chargeur d\'une liste passe la page à l\'API', () async {
    Uri? appel;
    api = ClientApi(client: MockClient((requete) async {
      appel = requete.url;
      return http.Response(jsonEncode([_json(7, 'serie')]), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }));
    final page = await chargeurListe('/search/genre', {'genre': 'comedie'})(3);
    expect(appel!.path, '/search/genre');
    expect(appel!.queryParameters, {'genre': 'comedie', 'page': '3'});
    expect(page.single.referenceTmdb, 7);
  });

  group('accueil', () {
    final appels = <Uri>[];

    Future<void> ouvrirAccueil(WidgetTester tester,
        {List<Object> pourToi = const []}) async {
      await tester.binding.setSurfaceSize(const Size(800, 3000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      appels.clear();
      api = ClientApi(client: MockClient((requete) async {
        appels.add(requete.url);
        final chemin = requete.url.path;
        final Object corps = switch (chemin) {
          '/notifications/nombre-non-lues' => {'nombre': 0},
          '/search/pour-toi' => pourToi,
          '/accueil' => <Object>[],
          _ => [_json(1)],
        };
        return http.Response(jsonEncode(corps), 200,
            headers: {'content-type': 'application/json; charset=utf-8'});
      }));
      await tester.pumpWidget(MaterialApp(
          theme: themeSyncWatch(),
          home: const Scaffold(body: EcranAccueil(actif: true))));
      await tester.pumpAndSettle();
    }

    testWidgets('plus de « Reprendre une série », des suggestions à la place',
        (tester) async {
      await ouvrirAccueil(tester, pourToi: [_json(42, 'serie')]);
      expect(find.text('Reprendre une série'), findsNothing);
      expect(find.text('Tu pourrais aimer'), findsOneWidget);
    });

    testWidgets('pas de suggestions : pas de rangée', (tester) async {
      await ouvrirAccueil(tester);
      expect(find.text('Tu pourrais aimer'), findsNothing);
    });

    testWidgets('les nouvelles rangées sont là', (tester) async {
      await ouvrirAccueil(tester);
      for (final titre in ['Sur tes plateformes', 'Bientôt en salles',
          'Les mieux notés', 'Animation et animés']) {
        await tester.scrollUntilVisible(find.text(titre), 300,
            scrollable: find.byType(Scrollable).first);
        expect(find.text(titre), findsOneWidget);
      }
    });

    testWidgets('une puce de genre ouvre le genre', (tester) async {
      await ouvrirAccueil(tester);
      await tester.tap(find.widgetWithText(ActionChip, 'Comédie'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(AppBar, 'Comédie'), findsOneWidget);
      final genre = appels.lastWhere((u) => u.path == '/search/genre');
      expect(genre.queryParameters, {'genre': 'comedie', 'page': '1'});
    });

    testWidgets('changer de plateforme charge la sienne', (tester) async {
      await ouvrirAccueil(tester);
      await tester.scrollUntilVisible(
          find.widgetWithText(ChoiceChip, 'Canal+'), 300,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Canal+'));
      await tester.pumpAndSettle();

      final plateformes = appels
          .where((u) => u.path == '/search/plateforme')
          .map((u) => u.queryParameters['plateforme']);
      expect(plateformes, ['netflix', 'canal']);
    });
  });
}
