// Profil mis en avant et partage : préférés, invitation, réglage, story.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:syncwatch_mobile/api/client_api.dart';
import 'package:syncwatch_mobile/api/session.dart';
import 'package:syncwatch_mobile/ecrans/ecran_lien.dart';
import 'package:syncwatch_mobile/ecrans/ecran_epingles.dart';
import 'package:syncwatch_mobile/ecrans/ecran_profil.dart';
import 'package:syncwatch_mobile/ecrans/ecran_profil_public.dart';
import 'package:syncwatch_mobile/ecrans/ecran_story.dart';
import 'package:syncwatch_mobile/modeles/modeles.dart';
import 'package:syncwatch_mobile/services/partage.dart' as partage;
import 'package:syncwatch_mobile/theme.dart';
import 'package:syncwatch_mobile/util/liens.dart';
import 'package:syncwatch_mobile/widgets/affiche_tmdb.dart';
import 'package:syncwatch_mobile/widgets/code_qr.dart';
import 'package:syncwatch_mobile/widgets/feuille_partage.dart';
import 'package:syncwatch_mobile/widgets/feuille_recommander.dart';
import 'package:syncwatch_mobile/widgets/image_story.dart';

Map<String, Object?> titre(int ref, String nom, [String type = 'serie']) => {
  'reference_tmdb': ref,
  'type': type,
  'titre': nom,
  'affiche': null,
  'image_de_fond': null,
  'date_sortie': null,
  'note_moyenne': null,
};

Map<String, Object?> profil({
  int id = 2,
  String pseudo = 'kenan',
  bool abonne = false,
  List<Object> series = const [],
  List<Object> films = const [],
  int enCommun = 0,
}) => {
  'id_utilisateur': id,
  'pseudo': pseudo,
  'avatar': null,
  'date_inscription': '2026-01-15T10:00:00',
  'nb_abonnes': 4,
  'nb_abonnements': 2,
  'nb_series': 12,
  'nb_films': 30,
  'est_abonne': abonne,
  'me_suit': false,
  'titres_en_commun': enCommun,
  'vitrine': {
    // l'API ne donne le temps passé que sur son propre profil
    'minutes': id == 1 ? 18870 : null,
    'genres': ['Drame'],
    'epingles': {'series': series, 'films': films},
  },
};

/// Réseau doublé : ce qui n'est pas prévu répond une liste vide, sauf les deux
/// routes du profil qui rendent un objet.
class Reseau {
  final Map<String, Object?> reponses;
  final Map<String, int> codes;
  final appels = <String>[];
  final corps = <Object?>[];
  Reseau(Map<String, Object?> reponses, {this.codes = const {}})
    : reponses = {
        '/stats': {
          'episodes_vus': 210,
          'films_vus': 30,
          'series_terminees': 5,
          'minutes_totales': 18870,
        },
        '/notifications/nombre-non-lues': {'nombre': 0},
        ...reponses,
      };

  void brancher() => api = ClientApi(
    client: MockClient((requete) async {
      final chemin = Uri.decodeFull(requete.url.path);
      final type = requete.url.queryParameters['type'];
      appels.add('${requete.method} $chemin${type == null ? '' : '?$type'}');
      if (requete.body.isNotEmpty) corps.add(jsonDecode(requete.body));
      final cle = type == null ? chemin : '$chemin?$type';
      return http.Response(
        jsonEncode(reponses[cle] ?? <Object>[]),
        codes[cle] ?? 200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
}

Map<String, Object?> moi({bool partage = false}) => {
  'id_utilisateur': 1,
  'adresse_mail': 'moi@example.com',
  'pseudo': 'Jean Noël',
  'avatar': null,
  'date_inscription': '2026-01-15T10:00:00',
  'profil_partage': partage,
};

Future<void> monter(WidgetTester tester, Widget ecran) async {
  await tester.binding.setSurfaceSize(const Size(420, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ChangeNotifierProvider<Session>(
      create: (_) => Session()..utilisateur = Utilisateur.depuisJson(moi()),
      child: MaterialApp(theme: themeSyncWatch(), home: ecran),
    ),
  );
  await tester.pumpAndSettle();
}

Widget bouton(void Function(BuildContext) action) => Scaffold(
  body: Builder(
    builder: (context) =>
        TextButton(onPressed: () => action(context), child: const Text('agir')),
  ),
);

void main() {
  final envoyes = <ShareParams>[];
  setUp(() {
    envoyes.clear();
    partage.envoi = (params) async => envoyes.add(params);
  });

  group('préférés', () {
    testWidgets('sans aucun choix, une ligne invite à choisir', (tester) async {
      Reseau({'/utilisateurs/1': profil(id: 1)}).brancher();
      await monter(tester, const Scaffold(body: EcranProfil()));
      expect(find.text('Choisis tes préférés'), findsOneWidget);
      expect(find.text('Séries préférées'), findsNothing);
      expect(find.text('Drame'), findsOneWidget);
    });

    testWidgets('on choisit, on enregistre, et le profil se recharge', (
      tester,
    ) async {
      final reseau = Reseau({
        '/utilisateurs/1': profil(
          id: 1,
          series: [titre(1, 'Dark')],
          films: [titre(7, 'Heat', 'film')],
        ),
        '/utilisateurs/moi/epinglables?serie': [
          titre(1, 'Dark'),
          titre(2, 'Élite'),
          titre(3, 'Lost'),
          titre(4, 'Fargo'),
        ],
        '/utilisateurs/moi/epingles': {'series': [], 'films': []},
      })..brancher();
      await monter(tester, const Scaffold(body: EcranProfil(actif: true)));
      await tester.tap(find.text('Modifier').first);
      await tester.pumpAndSettle();
      expect(find.byType(EcranEpingles), findsOneWidget);

      await tester.tap(find.text('Élite'));
      await tester.tap(find.text('Lost'));
      await tester.pump();
      // la quatrième est refusée
      await tester.tap(find.text('Fargo'));
      await tester.pump();
      expect(
        find.text('Tu en as déjà 3. Retires-en un d’abord.'),
        findsOneWidget,
      );

      reseau.appels.clear();
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      // les films, pas touchés, sont renvoyés tels quels : l'API remplace tout
      expect(reseau.corps, [
        {
          'series': [1, 2, 3],
          'films': [7],
        },
      ]);
      expect(find.byType(EcranEpingles), findsNothing);
      expect(reseau.appels, contains('GET /utilisateurs/1'));
    });

    testWidgets('la recherche ignore les accents', (tester) async {
      Reseau({
        '/utilisateurs/moi/epinglables?serie': [
          titre(2, 'Élite'),
          titre(3, 'Lost'),
        ],
      }).brancher();
      await monter(tester, const EcranEpingles(epingles: Epingles()));
      await tester.enterText(find.byType(TextField), 'elite');
      await tester.pump();
      expect(find.text('Élite'), findsOneWidget);
      expect(find.text('Lost'), findsNothing);
    });

    testWidgets('un refus de l\'API garde l\'écran et les choix', (
      tester,
    ) async {
      Reseau(
        {
          '/utilisateurs/moi/epinglables?serie': [titre(2, 'Élite')],
          '/utilisateurs/moi/epingles': {'detail': 'Titre inconnu.'},
        },
        codes: {'/utilisateurs/moi/epingles': 404},
      ).brancher();
      await monter(tester, const EcranEpingles(epingles: Epingles()));
      await tester.tap(find.text('Élite'));
      await tester.pump();
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(find.text('Titre inconnu.'), findsOneWidget);
      expect(find.bySemanticsLabel('Retirer Élite'), findsOneWidget);
    });
  });

  group('fiche d\'un membre', () {
    Future<Reseau> ouvrir(WidgetTester tester, int enCommun, {int id = 2}) async {
      final reseau = Reseau({
        '/utilisateurs/$id': profil(id: id, enCommun: enCommun),
        '/utilisateurs/$id/en-commun': [
          titre(1, 'Dark'),
          titre(7, 'Heat', 'film'),
        ],
      })..brancher();
      await monter(tester, EcranProfilPublic(idUtilisateur: id));
      expect(find.text('Drame'), findsOneWidget);
      return reseau;
    }

    testWidgets('les titres en commun s\'ouvrent d\'un geste', (tester) async {
      final reseau = await ouvrir(tester, 2);
      await tester.tap(find.text('2 titres en commun'));
      await tester.pumpAndSettle();
      expect(find.text('En commun avec kenan'), findsOneWidget);
      expect(find.byType(AfficheTmdb), findsNWidgets(2));
      expect(reseau.appels.last, 'GET /utilisateurs/2/en-commun');
    });

    testWidgets('ni temps passé, ni pourcentage', (tester) async {
      await ouvrir(tester, 1);
      expect(find.text('1 titre en commun'), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
      expect(find.textContaining('de séries et de films'), findsNothing);
    });

    testWidgets('rien en commun, ou sa propre fiche : pas de bouton', (
      tester,
    ) async {
      await ouvrir(tester, 0);
      expect(find.textContaining('en commun'), findsNothing);
      await ouvrir(tester, 12, id: 1);
      expect(find.textContaining('en commun'), findsNothing);
    });
  });

  group('lien reçu', () {
    Reseau reseau({bool abonne = false, int id = 2}) => Reseau({
      '/utilisateurs/par-pseudo/Jean Noël': profil(
        id: id,
        abonne: abonne,
        series: [titre(1, 'Dark')],
      ),
      '/utilisateurs/$id/abonner': {'statut': 'ok'},
    })..brancher();

    testWidgets('une invitation propose de suivre, et suit si on accepte', (
      tester,
    ) async {
      final r = reseau();
      await monter(
        tester,
        ecranDuLien(const LienProfil('Jean Noël', invitation: true)),
      );
      expect(find.text('kenan t’invite'), findsOneWidget);
      expect(r.appels, isNot(contains('POST /utilisateurs/2/abonner')));

      await tester.tap(find.text('Suivre kenan'));
      await tester.pumpAndSettle();
      expect(r.appels, contains('POST /utilisateurs/2/abonner'));
      expect(find.text('✓  Abonné'), findsOneWidget);
      // le profil vient de la recherche par pseudo : pas de deuxième lecture
      expect(r.appels, isNot(contains('GET /utilisateurs/2')));
    });

    testWidgets('« Plus tard » ne suit personne', (tester) async {
      final r = reseau();
      await monter(
        tester,
        ecranDuLien(const LienProfil('Jean Noël', invitation: true)),
      );
      await tester.tap(find.text('Plus tard'));
      await tester.pumpAndSettle();
      expect(r.appels.where((a) => a.startsWith('POST')), isEmpty);
      expect(find.text('Suivre'), findsOneWidget);
    });

    testWidgets('déjà abonné, ou simple lien : pas de question', (
      tester,
    ) async {
      reseau(abonne: true);
      await monter(
        tester,
        ecranDuLien(const LienProfil('Jean Noël', invitation: true)),
      );
      expect(find.text('kenan t’invite'), findsNothing);

      reseau();
      await monter(tester, ecranDuLien(const LienProfil('Jean Noël')));
      expect(find.text('kenan t’invite'), findsNothing);
      expect(find.text('Séries préférées'), findsOneWidget);
      expect(find.text('Films préférés'), findsNothing); // aucun choisi
      expect(find.text('Modifier'), findsNothing);
    });

    testWidgets('son propre lien : ni suivre, ni signaler, ni bloquer', (
      tester,
    ) async {
      reseau(id: 1);
      await monter(
        tester,
        ecranDuLien(const LienProfil('Jean Noël', invitation: true)),
      );
      expect(find.text('kenan'), findsOneWidget);
      expect(find.text('Suivre'), findsNothing);
      expect(find.byIcon(Icons.more_vert), findsNothing);
      expect(find.text('kenan t’invite'), findsNothing);
    });

    testWidgets('pseudo inconnu : le message de l\'API, et on peut réessayer', (
      tester,
    ) async {
      final r = Reseau(
        {
          '/utilisateurs/par-pseudo/x': {'detail': 'Personne introuvable.'},
        },
        codes: {'/utilisateurs/par-pseudo/x': 404},
      )..brancher();
      await monter(tester, ecranDuLien(const LienProfil('x')));
      expect(find.text('Personne introuvable.'), findsOneWidget);
      await tester.tap(find.text('Réessayer'));
      await tester.pumpAndSettle();
      expect(r.appels.length, 2);
    });
  });

  group('partager', () {
    testWidgets('le profil et l\'invitation donnent chacun leur lien', (
      tester,
    ) async {
      Reseau({}).brancher();
      await monter(tester, bouton(ouvrirPartageProfil));
      await tester.tap(find.text('agir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Envoyer mon profil'));
      await tester.tap(find.text('Inviter un ami'));
      expect('${envoyes[0].uri}', 'https://syncwatch.fr/u/Jean%20No%C3%ABl');
      expect(
        envoyes[1].text,
        endsWith(' https://syncwatch.fr/u/Jean%20No%C3%ABl?i=1'),
      );
    });

    testWidgets('la page web est fermée au départ et s\'ouvre sur demande', (
      tester,
    ) async {
      final r = Reseau({'/utilisateurs/moi': moi(partage: true)})..brancher();
      await monter(tester, bouton(ouvrirPartageProfil));
      await tester.tap(find.text('agir'));
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(r.corps, [
        {'profil_partage': true},
      ]);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    });

    testWidgets('un refus laisse le réglage où il était, et le dit', (
      tester,
    ) async {
      Reseau(
        {
          '/utilisateurs/moi': {'detail': 'Trop de demandes.'},
        },
        codes: {'/utilisateurs/moi': 429},
      ).brancher();
      await monter(tester, bouton(ouvrirPartageProfil));
      await tester.tap(find.text('agir'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(find.text('Trop de demandes.'), findsOneWidget);
    });

    testWidgets('un titre s\'envoie depuis « Recommander à… », même sans ami', (
      tester,
    ) async {
      Reseau({}).brancher();
      await monter(
        tester,
        bouton((c) => ouvrirRecommander(c, referenceTmdb: 27205, type: 'film')),
      );
      await tester.tap(find.text('agir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Envoyer un lien'));
      expect('${envoyes.single.uri}', 'https://syncwatch.fr/f/27205');
    });
  });

  group('story', () {
    testWidgets('l\'image fait 1080 × 1920 et part en PNG', (tester) async {
      Reseau({
        '/utilisateurs/1': profil(
          id: 1,
          pseudo: 'Un pseudo vraiment très très long',
          series: [titre(1, 'Dark'), titre(2, 'Lost'), titre(3, 'Élite')],
          films: [titre(7, 'Heat', 'film')],
        ),
      }).brancher();
      await monter(tester, const EcranStory(idUtilisateur: 1));
      expect(find.text('Mes séries préférées'), findsOneWidget);
      expect(find.text('13 j 3 h  de séries et de films'), findsOneWidget);
      expect(
        tester.widget<CodeQr>(find.byType(CodeQr)).donnees,
        endsWith('?i=1'),
      );

      // la capture passe par le moteur graphique, hors de l'horloge simulée
      await tester.runAsync(() async {
        await tester.tap(find.text('Partager l’image'));
        for (var i = 0; envoyes.isEmpty && i < 100; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      final fichier = envoyes.single.files!.single;
      final octets = await tester.runAsync(fichier.readAsBytes);
      final image = await tester.runAsync(
        () async => decodeImageFromList(octets!),
      );
      expect((image!.width, image.height), (1080, 1920));
      expect(tester.takeException(), isNull);
    });

    testWidgets('sans préférés, on propose d\'en choisir', (tester) async {
      Reseau({'/utilisateurs/1': profil(id: 1)}).brancher();
      await monter(tester, const EcranStory(idUtilisateur: 1));
      expect(find.text('Choisir mes préférés'), findsOneWidget);
      expect(find.byType(ImageStory), findsOneWidget);
    });

    testWidgets('le texte agrandi de l\'iPhone ne déforme pas l\'image', (
      tester,
    ) async {
      final p = ProfilPublic.depuisJson(
        profil(
          id: 1,
          series: [titre(1, 'Dark')],
          films: [titre(7, 'Heat', 'film')],
        ),
      );
      await tester.binding.setSurfaceSize(const Size(400, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: themeSyncWatch(),
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(3)),
            child: Center(child: ImageStory(profil: p)),
          ),
        ),
      );
      expect(tester.takeException(), isNull); // aucun débordement
      expect(
        tester.renderObject<RenderBox>(find.byType(ImageStory)).size,
        ImageStory.taille,
      );
    });
  });
}
