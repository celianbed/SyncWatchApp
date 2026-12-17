// setState(() => _x = unFuture) renvoie le Future affecté : Flutter le refuse
// (« setState() callback argument returned a Future ») en debug. L'accueil le
// faisait à chaque rafraîchissement (suggestions « Tu pourrais aimer »).
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:syncwatch_mobile/api/client_api.dart';
import 'package:syncwatch_mobile/ecrans/ecran_accueil.dart';
import 'package:syncwatch_mobile/ecrans/ecran_activite.dart';
import 'package:syncwatch_mobile/theme.dart';

/// [accueilEnPanne] : /accueil répond 500 après le premier chargement.
http.Client _serveur({bool accueilEnPanne = false}) {
  var appelsAccueil = 0;
  return MockClient((r) async {
    final chemin = r.url.path;
    if (r.method != 'GET') return http.Response('', 204);
    Object corps = <Object>[];
    if (chemin == '/accueil' && accueilEnPanne && appelsAccueil++ > 0) {
      return http.Response('{"detail":"Erreur"}', 500,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }
    if (chemin == '/notifications/nombre-non-lues') corps = {'nombre': 0};
    if (chemin == '/search/pour-toi') {
      corps = [
        {
          'type': 'serie',
          'reference_tmdb': 1,
          'titre': 'Dark',
          'affiche': null,
          'date_sortie': '2017-12-01',
          'note_moyenne': 8.4,
        }
      ];
    }
    return http.Response(jsonEncode(corps), 200,
        headers: {'content-type': 'application/json; charset=utf-8'});
  });
}

Future<void> _accueil(WidgetTester tester, http.Client client) async {
  api = ClientApi(client: client);
  await tester.pumpWidget(MaterialApp(
      theme: themeSyncWatch(),
      home: const Scaffold(body: EcranAccueil(actif: true))));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets("le rafraîchissement de l'accueil ne lève rien", (tester) async {
    await _accueil(tester, _serveur());
    await api.post('/series/1/suivre'); // une écriture périme l'accueil
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
  });

  testWidgets("un rafraîchissement de l'accueil en échec ne lève rien",
      (tester) async {
    await _accueil(tester, _serveur(accueilEnPanne: true));
    await api.post('/series/1/suivre');
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
  });

  testWidgets("tirer pour rafraîchir l'activité ne lève rien", (tester) async {
    api = ClientApi(client: _serveur());
    await tester.pumpWidget(
        MaterialApp(theme: themeSyncWatch(), home: const EcranActivite()));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.fling(find.byType(Scrollable).first, const Offset(0, 400), 1500);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
