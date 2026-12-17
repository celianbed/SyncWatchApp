// L'icône d'accueil de l'onglet Titres restait collée en haut de l'écran,
// alors que celle de l'onglet Utilisateurs est centrée : elles doivent
// tomber au même endroit.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:syncwatch_mobile/api/client_api.dart';
import 'package:syncwatch_mobile/ecrans/ecran_recherche.dart';
import 'package:syncwatch_mobile/theme.dart';

void main() {
  testWidgets('l\'icône de l\'onglet Titres est centrée comme celle des '
      'Utilisateurs', (tester) async {
    api = ClientApi(client: MockClient((_) async => http.Response(
        jsonEncode(<Object>[]), 200,
        headers: {'content-type': 'application/json; charset=utf-8'})));
    await tester.pumpWidget(MaterialApp(
        theme: themeSyncWatch(),
        home: const Scaffold(body: EcranRecherche())));
    await tester.pumpAndSettle();

    final titres = tester.getCenter(find.byIcon(Icons.local_movies_outlined));
    await tester.tap(find.text('Utilisateurs'));
    await tester.pumpAndSettle();
    final utilisateurs = tester.getCenter(find.byIcon(Icons.group_outlined));

    expect(titres.dx, closeTo(utilisateurs.dx, 1));
    expect(titres.dy, closeTo(utilisateurs.dy, 30));
  });
}
