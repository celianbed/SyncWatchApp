// Notifications de la 1.2 :
//  - un push d'abonnement ne menait nulle part, et aucun push ne marquait sa
//    notification lue ;
//  - « Tout marquer lu » envoyait un PATCH par notification ;
//  - la cloche de l'accueil n'avait pas de pastille ;
//  - un like de collection ouvre la collection, et le profil liste celles
//    qu'on aime.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:syncwatch_mobile/api/client_api.dart';
import 'package:syncwatch_mobile/api/session.dart';
import 'package:syncwatch_mobile/ecrans/ecran_collection.dart';
import 'package:syncwatch_mobile/ecrans/ecran_fiche_film.dart';
import 'package:syncwatch_mobile/ecrans/ecran_fiche_serie.dart';
import 'package:syncwatch_mobile/ecrans/ecran_notifications.dart';
import 'package:syncwatch_mobile/ecrans/ecran_profil.dart';
import 'package:syncwatch_mobile/ecrans/ecran_profil_public.dart';
import 'package:syncwatch_mobile/modeles/modeles.dart';
import 'package:syncwatch_mobile/services/push.dart';
import 'package:syncwatch_mobile/theme.dart';
import 'package:syncwatch_mobile/widgets/notifications.dart';

final appels = <String>[];
final urls = <Uri>[];

/// Réseau doublé : `reponses` par chemin, 204 pour les écritures.
void doubler(Map<String, Object> reponses) {
  api = ClientApi(client: MockClient((requete) async {
    final chemin = requete.url.path;
    appels.add('${requete.method} $chemin');
    urls.add(requete.url);
    final corps = reponses[chemin];
    if (corps != null) {
      return http.Response(jsonEncode(corps), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }
    if (requete.method != 'GET') return http.Response('', 204);
    return http.Response('{"detail":"inattendu"}', 404);
  }));
}

Map<String, Object?> _notif(int id, String type,
        {bool lue = false, int? idActeur, int? idCollection}) =>
    {
      'id_notification': id,
      'type': type,
      'contenu': 'notif $id',
      'date_envoi': '2026-12-17T10:00:00',
      'lue': lue,
      'id_episode': null,
      'id_serie': null,
      'id_film': null,
      'id_acteur': idActeur,
      'id_collection': idCollection,
      'reference_tmdb': null,
      'cible': null,
    };

Map<String, Object?> _collection(int id, String nom) => {
      'id_collection': id,
      'nom': nom,
      'description': null,
      'est_publique': true,
      'auteur': {'id_utilisateur': 2, 'pseudo': 'lea', 'avatar': null},
      'nombre_elements': 2,
      'nombre_likes': 1,
      'je_like': true,
      'affiches': <String>[],
      'genres': <String>[],
      'date_modification': '2026-12-17T10:00:00',
      'contient': null,
    };

void main() {
  setUp(() {
    appels.clear();
    urls.clear();
    nonLues.value = 0;
  });

  group('cible d\'une notification', () {
    test('un like ouvre la collection', () {
      final ecran = ecranDeNotification(idCollection: 4, idActeur: 2);
      expect(ecran, isA<EcranCollection>());
      expect((ecran as EcranCollection).idCollection, 4);
    });

    test('un abonnement ouvre le profil de la personne', () {
      final ecran = ecranDeNotification(cible: 'profil', idActeur: 2);
      expect((ecran as EcranProfilPublic).idUtilisateur, 2);
    });

    test('une fiche s\'ouvre selon sa cible', () {
      expect(ecranDeNotification(cible: 'film', referenceTmdb: 9),
          isA<EcranFicheFilm>());
      expect(ecranDeNotification(cible: 'serie', referenceTmdb: 9),
          isA<EcranFicheSerie>());
    });

    test('une notification système n\'ouvre rien', () {
      expect(ecranDeNotification(), isNull);
    });
  });

  test('toucher un push marque sa notification lue et met la pastille à jour',
      () async {
    doubler({'/notifications/nombre-non-lues': {'nombre': 2}});
    nonLues.value = 3;

    // un push d'abonnement : les valeurs data FCM sont des chaînes
    Push.ouvrirDepuisPush(
        {'cible': 'profil', 'id_acteur': '2', 'id_notification': '41'});
    await pumpEventQueue();

    expect(appels, ['PATCH /notifications/41/lue',
                    'GET /notifications/nombre-non-lues']);
    expect(nonLues.value, 2);
  });

  testWidgets('tout marquer lu : une seule requête', (tester) async {
    doubler({
      '/notifications': [
        _notif(1, 'abonnement', idActeur: 2),
        _notif(2, 'like_collection', idActeur: 2, idCollection: 4),
        _notif(3, 'systeme', lue: true),
      ],
    });
    nonLues.value = 2;
    await tester.pumpWidget(MaterialApp(
        theme: themeSyncWatch(), home: const EcranNotifications()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tout marquer lu'));
    await tester.pumpAndSettle();

    expect(appels.where((a) => a.startsWith('PATCH')), isEmpty);
    expect(appels.where((a) => a == 'POST /notifications/lues'), hasLength(1));
    // bornée à la plus récente affichée (la 3, déjà lue, n'est pas à marquer)
    expect(urls.last.queryParameters, {'jusqua': '2'});
    // la pastille a son compteur : pas de rechargement des onglets
    expect(api.revision.value, 0);
    expect(nonLues.value, 0);
    expect(find.text('Tout marquer lu'), findsNothing);
  });

  test('chaque type a son icône', () {
    NotificationPublique notif(String type) =>
        NotificationPublique.depuisJson(_notif(1, type));
    expect(iconeNotification(notif('abonnement')),
        Icons.person_add_alt_1_outlined);
    expect(iconeNotification(notif('like_collection')), Icons.favorite_border);
  });

  testWidgets('la cloche de l\'accueil affiche les non lues', (tester) async {
    doubler({'/notifications/nombre-non-lues': {'nombre': 12}});
    await tester.pumpWidget(MaterialApp(
        theme: themeSyncWatch(),
        home: const Scaffold(body: Center(child: ClocheNotifications()))));
    await tester.pumpAndSettle();

    expect(find.text('9+'), findsOneWidget);
    expect(find.byTooltip('Notifications, 12 non lues'), findsOneWidget);
  });

  group('profil : collections que j\'aime', () {
    Future<void> monterProfil(WidgetTester tester, List<Object> aimees) async {
      await tester.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      doubler({
        '/stats': {'episodes_vus': 0, 'films_vus': 0, 'series_suivies': 0,
                   'series_terminees': 0, 'minutes_totales': 0},
        '/utilisateurs/moi/favoris': <Object>[],
        '/utilisateurs/moi/films-vus': <Object>[],
        '/utilisateurs/moi/a-voir': <Object>[],
        '/collections/moi': <Object>[],
        '/collections/aimees': aimees,
        '/notifications/nombre-non-lues': {'nombre': 0},
      });
      final session = Session()
        ..utilisateur = Utilisateur.depuisJson({
          'id_utilisateur': 1,
          'adresse_mail': 'celian@example.com',
          'pseudo': 'celian',
          'avatar': null,
          'date_inscription': '2026-01-15T10:00:00',
        });
      await tester.pumpWidget(ChangeNotifierProvider<Session>.value(
        value: session,
        child: MaterialApp(
            theme: themeSyncWatch(),
            home: const Scaffold(body: EcranProfil())),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('la rangée liste les collections aimées', (tester) async {
      await monterProfil(tester, [_collection(4, 'Séries de Noël')]);
      expect(find.text('Collections que j’aime'), findsOneWidget);
      expect(find.text('Séries de Noël'), findsOneWidget);
    });

    testWidgets('aucune collection aimée : pas de rangée', (tester) async {
      await monterProfil(tester, const []);
      expect(find.text('Collections que j’aime'), findsNothing);
    });
  });
}
