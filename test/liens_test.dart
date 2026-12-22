// Les liens de syncwatch.fr : ceux que l'app fabrique, ceux qui l'ouvrent.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syncwatch_mobile/services/liens_recus.dart';
import 'package:syncwatch_mobile/util/liens.dart';

LienRecu? lire(String lien) => LienRecu.lire(Uri.parse(lien));

void main() {
  test('un profil, avec ou sans invitation', () {
    expect(lienProfil('kenan'), 'https://syncwatch.fr/u/kenan');
    expect(
      lienProfil('kenan', invitation: true),
      'https://syncwatch.fr/u/kenan?i=1',
    );
  });

  test('un pseudo avec espaces, accents ou signes fait l\'aller-retour', () {
    for (final pseudo in ['Jean Noël', 'a/b', 'q?i=1', 'dièse#1', '100%']) {
      final lien = lire(lienProfil(pseudo));
      expect(lien, isA<LienProfil>());
      expect((lien! as LienProfil).pseudo, pseudo);
      expect((lien as LienProfil).invitation, isFalse);
    }
  });

  test('une série et un film', () {
    expect(lienTitre('serie', 1396), 'https://syncwatch.fr/s/1396');
    expect(lienTitre('film', 27205), 'https://syncwatch.fr/f/27205');
    final serie = lire(lienTitre('serie', 1396))! as LienTitre;
    expect((serie.type, serie.referenceTmdb), ('serie', 1396));
    final film = lire(lienTitre('film', 27205))! as LienTitre;
    expect((film.type, film.referenceTmdb), ('film', 27205));
  });

  test('une collection : le numéro, sans la signature', () {
    final lien = lire('https://syncwatch.fr/c/12-9f3c0a1b2c3d4e5f');
    expect((lien! as LienCollection).idCollection, 12);
  });

  test('le bouton « J\'ai déjà l\'app » de la page web', () {
    final lien = lire('syncwatch://u/Jean%20No%C3%ABl?i=1')! as LienProfil;
    expect((lien.pseudo, lien.invitation), ('Jean Noël', true));
    expect(lire('syncwatch://s/1396'), isA<LienTitre>());
    expect(lire('syncwatch://c/12-9f3c'), isA<LienCollection>());
  });

  test('tout le reste est ignoré, sans planter', () {
    for (final lien in [
      'https://exemple.fr/u/kenan', // pas notre site
      'https://syncwatch.fr.exemple.fr/u/kenan',
      'https://syncwatch.fr/',
      'https://syncwatch.fr/u/',
      'https://syncwatch.fr/u',
      'https://syncwatch.fr/confidentialite',
      'https://syncwatch.fr/u/kenan/avis',
      'https://syncwatch.fr/s/abc',
      'https://syncwatch.fr/s/-1',
      'https://syncwatch.fr/s/99999999999999999999',
      'https://syncwatch.fr/c/abc-12',
      'syncwatch://',
      'syncwatch://autre/12',
      'com.googleusercontent.apps.1:/oauth2redirect?code=x',
      'https://syncwatch.fr/u/%FF%FE', // suite d'octets invalide
    ]) {
      expect(lire(lien), isNull, reason: lien);
    }
  });

  testWidgets('un lien reçu attend d\'être ouvert, et MaterialApp ne cherche '
      'pas une route qui n\'existe pas', (tester) async {
    lienEnAttente.value = null;
    final ecoute = EcouteLiens();
    WidgetsBinding.instance.addObserver(ecoute);
    addTearDown(() {
      WidgetsBinding.instance.removeObserver(ecoute);
      lienEnAttente.value = null;
    });
    await tester.pumpWidget(const MaterialApp(home: Text('accueil')));

    await tester.binding.handlePushRoute('https://syncwatch.fr/u/kenan?i=1');
    await tester.pumpAndSettle();
    expect(find.text('accueil'), findsOneWidget);
    expect((lienEnAttente.value! as LienProfil).pseudo, 'kenan');

    // un lien illisible n'efface pas celui qui attend
    await tester.binding.handlePushRoute('https://syncwatch.fr/u/');
    expect((lienEnAttente.value! as LienProfil).pseudo, 'kenan');
    expect(tester.takeException(), isNull);
  });
}
