// Blocage et signalement côté app. Ce que vérifient ces tests, c'est surtout
// ce qu'Apple regarde : que les deux gestes existent, qu'ils soient
// atteignables, et que le blocage annonce ses conséquences avant d'agir.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:syncwatch_mobile/api/client_api.dart';
import 'package:syncwatch_mobile/ecrans/ecran_blocages.dart';
import 'package:syncwatch_mobile/theme.dart';
import 'package:syncwatch_mobile/widgets/moderation.dart';

final appels = <String>[];
final corps = <Map<String, dynamic>>[];

http.Client _reseau({List<Map<String, Object?>> blocages = const []}) =>
    MockClient((requete) async {
      appels.add('${requete.method} ${requete.url.path}');
      if (requete.body.isNotEmpty) {
        corps.add(jsonDecode(requete.body) as Map<String, dynamic>);
      }
      if (requete.url.path == '/utilisateurs/moi/blocages') {
        return http.Response(jsonEncode(blocages), 200,
            headers: {'content-type': 'application/json; charset=utf-8'});
      }
      if (requete.method == 'DELETE') return http.Response('', 204);
      return http.Response(jsonEncode({'statut': 'bloque'}), 201,
          headers: {'content-type': 'application/json; charset=utf-8'});
    });

Map<String, Object?> _resume(String pseudo) => {
      'id_utilisateur': 2,
      'pseudo': pseudo,
      'avatar': null,
      'nb_series': 0,
      'nb_films': 0,
      'est_abonne': false,
      'me_suit': false,
    };

/// Écran minimal portant un bouton qui déclenche l'action à tester.
Future<void> monterAction(
    WidgetTester tester, Future<void> Function(BuildContext) action) async {
  await tester.pumpWidget(MaterialApp(
    theme: themeSyncWatch(),
    home: Scaffold(
      body: Builder(
        builder: (context) => ElevatedButton(
            onPressed: () => action(context), child: const Text('agir')),
      ),
    ),
  ));
  await tester.tap(find.text('agir'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    appels.clear();
    corps.clear();
    api = ClientApi(client: _reseau());
  });

  group('signalement', () {
    testWidgets('les motifs sont proposés, et le délai annoncé', (tester) async {
      await monterAction(tester,
          (c) => ouvrirSignalement(c, idAvis: 7, quoi: 'cet avis'));

      expect(find.text('Signaler cet avis'), findsOneWidget);
      expect(find.textContaining('24 heures'), findsOneWidget);
      expect(find.text('Propos haineux'), findsOneWidget);
      expect(find.text('Harcèlement'), findsOneWidget);
    });

    testWidgets('un avis signalé disparaît, et la feuille le dit', (tester) async {
      await monterAction(tester,
          (c) => ouvrirSignalement(c, idAvis: 7, quoi: 'cet avis'));
      expect(find.textContaining('Tu ne verras plus cet avis'), findsOneWidget);
    });

    testWidgets('signaler une personne ne la masque pas : on propose de bloquer',
        (tester) async {
      await monterAction(
          tester, (c) => ouvrirSignalement(c, idVise: 2, quoi: 'Kenan'));
      expect(find.textContaining('Tu ne verras plus'), findsNothing);
      expect(find.textContaining('Bloque cette personne'), findsOneWidget);
    });

    testWidgets('une collection signalée disparaît, et la feuille le dit',
        (tester) async {
      await monterAction(tester,
          (c) => ouvrirSignalement(c, idCollection: 5, quoi: 'cette collection'));
      expect(find.textContaining('Tu ne verras plus cette collection'),
          findsOneWidget);
    });

    testWidgets('choisir un motif puis envoyer', (tester) async {
      await monterAction(tester,
          (c) => ouvrirSignalement(c, idAvis: 7, quoi: 'cet avis'));
      final envoyer = find.widgetWithText(ElevatedButton, 'Envoyer le signalement');
      // pas de motif, pas d'envoi
      expect(tester.widget<ElevatedButton>(envoyer).onPressed, isNull);

      await tester.tap(find.text('Spam ou publicité'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(envoyer);
      await tester.tap(envoyer);
      await tester.pumpAndSettle();

      expect(appels, contains('POST /signalements'));
      // sans précision, le champ n'est pas envoyé
      expect(corps.single, {'id_avis': 7, 'motif': 'spam'});
      expect(find.textContaining('Signalement envoyé'), findsOneWidget);
    });

    testWidgets('la précision accompagne le motif', (tester) async {
      await monterAction(tester,
          (c) => ouvrirSignalement(c, idCollection: 3, quoi: 'cette collection'));
      await tester.tap(find.text('Autre'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '  Nom de collection insultant ');
      final envoyer = find.widgetWithText(ElevatedButton, 'Envoyer le signalement');
      await tester.ensureVisible(envoyer);
      await tester.tap(envoyer);
      await tester.pumpAndSettle();

      expect(corps.single, {
        'id_collection': 3,
        'motif': 'autre',
        'precision': 'Nom de collection insultant',
      });
    });

    testWidgets('refermer sans choisir n\'envoie rien', (tester) async {
      await monterAction(tester,
          (c) => ouvrirSignalement(c, idVise: 2, quoi: 'Kenan'));
      await tester.tapAt(const Offset(200, 50)); // hors de la feuille
      await tester.pumpAndSettle();

      expect(appels, isNot(contains('POST /signalements')));
    });
  });

  group('blocage', () {
    testWidgets('les conséquences sont annoncées avant d\'agir', (tester) async {
      await monterAction(tester,
          (c) => confirmerBlocage(c, idUtilisateur: 2, pseudo: 'Kenan'));

      expect(find.text('Bloquer Kenan ?'), findsOneWidget);
      expect(find.textContaining('Vous ne vous suivrez plus'),
          findsOneWidget);
      expect(find.textContaining('ne sera pas prévenue'), findsOneWidget);
      expect(appels, isEmpty, reason: 'rien avant confirmation');
    });

    testWidgets('annuler ne bloque pas', (tester) async {
      await monterAction(tester,
          (c) => confirmerBlocage(c, idUtilisateur: 2, pseudo: 'Kenan'));
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();

      expect(appels, isEmpty);
    });

    testWidgets('confirmer bloque', (tester) async {
      await monterAction(tester,
          (c) => confirmerBlocage(c, idUtilisateur: 2, pseudo: 'Kenan'));
      await tester.tap(find.widgetWithText(TextButton, 'Bloquer'));
      await tester.pumpAndSettle();

      expect(appels, contains('POST /utilisateurs/2/bloquer'));
    });
  });

  group('liste des blocages', () {
    Future<void> ouvrir(WidgetTester tester,
        {List<Map<String, Object?>> blocages = const []}) async {
      api = ClientApi(client: _reseau(blocages: blocages));
      await tester.pumpWidget(MaterialApp(
          theme: themeSyncWatch(), home: const EcranBlocages()));
      await tester.pumpAndSettle();
    }

    testWidgets('vide, l\'écran le dit', (tester) async {
      await ouvrir(tester);
      expect(find.textContaining('n\'as bloqué personne'), findsOneWidget);
    });

    testWidgets('débloquer est possible — sinon le blocage serait sans retour',
        (tester) async {
      await ouvrir(tester, blocages: [_resume('Kenan')]);
      expect(find.text('Kenan'), findsOneWidget);

      await tester.tap(find.text('Débloquer'));
      await tester.pumpAndSettle();

      expect(appels, contains('DELETE /utilisateurs/2/bloquer'));
    });
  });
}
