// La lumière des écrans vient des affiches : de quel titre, et que se passe-t-il
// quand son affiche manque.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syncwatch_mobile/modeles/modeles.dart';
import 'package:syncwatch_mobile/theme.dart';
import 'package:syncwatch_mobile/widgets/fond_glace.dart';

AccueilEntree entree(String affiche, {String? vue}) =>
    AccueilEntree.depuisJson({
      'serie': {
        'id_serie': 1,
        'reference_tmdb': 1,
        'titre': affiche,
        'affiche': affiche,
      },
      'episode': {
        'id_episode': 1,
        'num_saison': 1,
        'num_episode': 1,
        'titre': null,
        'date_diffusion': null,
        'vignette': null,
        'deja_diffuse': true,
      },
      'derniere_vue': ?vue,
    });

void main() {
  group('l\'accueil prend l\'affiche de la série en cours', () {
    test('la dernière dont on a coché un épisode, pas la première', () {
      expect(
        afficheEnCours([
          entree('/a.jpg', vue: '2026-12-01T20:00:00Z'),
          entree('/b.jpg'),
          entree('/c.jpg', vue: '2026-12-20T20:00:00+01:00'),
          entree('/d.jpg', vue: '2026-12-10T20:00:00Z'),
        ]),
        '/c.jpg',
      );
    });

    test('sans date, comme avec l\'API d\'avant : la première', () {
      expect(afficheEnCours([entree('/a.jpg'), entree('/b.jpg')]), '/a.jpg');
      expect(afficheEnCours([]), isNull);
    });
  });

  test(
    'le profil prend sa première série préférée, sinon son premier film',
    () {
      Map<String, dynamic> titre(String type, String affiche) => {
        'type': type,
        'reference_tmdb': 1,
        'titre': 't',
        'affiche': affiche,
      };
      String? preferee(List series, List films) => Vitrine.depuisJson({
        'epingles': {'series': series, 'films': films},
      }).affichePreferee;
      final serie = titre('serie', '/s.jpg'), film = titre('film', '/f.jpg');
      expect(preferee([serie], [film]), '/s.jpg');
      expect(preferee([], [film]), '/f.jpg');
      expect(preferee([], []), isNull);
    },
  );

  group('les couleurs de l\'affiche', () {
    // une affiche unie de 2 × 11 : une rangée tous les dixièmes d'écran
    List<double> forces(int r, int v, int b, Portee portee) => forcesLisibles(
      Uint8List.fromList([
        for (var i = 0; i < 22; i++) ...[r, v, b, 255],
      ]),
      2,
      portee,
    );

    test(
      'baissent sous une affiche blanche : les textes gris restent lisibles',
      () {
        for (final portee in Portee.values) {
          for (final (i, force) in forces(255, 255, 255, portee).indexed) {
            final fond = Color.lerp(
              const Color(0xFF273144),
              Colors.white,
              force,
            )!.computeLuminance();
            final contraste =
                (CouleursSW.texteSecondaire.computeLuminance() + .05) /
                (fond + .05);
            expect(contraste, greaterThanOrEqualTo(4.5), reason: '$portee, $i');
          }
        }
      },
    );

    test('gardent toute leur force sous une affiche sombre', () {
      for (final portee in Portee.values) {
        final attendues = [for (var i = 0; i < 11; i++) portee.force(i / 10)];
        expect(forces(60, 30, 40, portee), attendues);
      }
    });
  });

  for (final chemin in [null, '', '/introuvable.jpg']) {
    testWidgets('affiche « $chemin » : l\'écran s\'affiche quand même', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: LumiereAffiche(chemin: chemin, child: const Text('contenu')),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('contenu'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
