// L'image à poster en story : 9:16, dessinée en 360 × 640 et exportée en
// 1080 × 1920. Le haut et le bas restent libres : Instagram y pose ses boutons.
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../modeles/modeles.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/liens.dart';
import 'affiche_tmdb.dart';
import 'avatar_utilisateur.dart';
import 'code_qr.dart';
import 'fond_glace.dart';

class ImageStory extends StatelessWidget {
  static const taille = Size(360, 640);

  final ProfilPublic profil;

  /// Les couleurs de son titre préféré, peintes d'avance (cf. fond_glace.dart).
  final ui.Image? lumiere;
  const ImageStory({super.key, required this.profil, this.lumiere});

  /// Les images à avoir en mémoire avant la capture : une affiche encore en
  /// route laisserait un trou dans l'image partagée.
  static List<String> images(ProfilPublic profil) => [
    // urlImageTmdb rend une adresse complète telle quelle, et null si vide
    ?urlImageTmdb(profil.avatar),
    for (final t in [
      ...profil.vitrine.epingles.series,
      ...profil.vitrine.epingles.films,
    ])
      ?urlImageTmdb(t.affiche),
  ];

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    final vitrine = profil.vitrine;
    final rangees = [
      ('Mes séries préférées', vitrine.epingles.series),
      ('Mes films préférés', vitrine.epingles.films),
    ].where((r) => r.$2.isNotEmpty).toList();

    // la taille du texte réglée sur l'iPhone ne doit pas déformer l'image
    return MediaQuery.withNoTextScaling(
      child: CustomPaint(
        size: taille,
        painter: const BleuNuit(),
        child: SizedBox.fromSize(
          size: taille,
          child: Stack(
            children: [
              LumierePeinte(lumiere),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 56, 24, 58),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        _Avatar(profil: profil),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                profil.pseudo,
                                style: typo.titleLarge,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (vitrine.minutes > 0)
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: formatDureeLongue(
                                          vitrine.minutes,
                                        ),
                                        style: typo.titleMedium,
                                      ),
                                      TextSpan(
                                        text: '  de séries et de films',
                                        style: typo.bodySmall?.copyWith(
                                          color: CouleursSW.texte,
                                        ),
                                      ),
                                    ],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (vitrine.genres.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      // trois genres longs dépassent : on les réduit plutôt que de couper
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          vitrine.genres.join('  ·  '),
                          style: typo.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: .8),
                          ),
                        ),
                      ),
                    ],
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final (i, (titre, titres))
                              in rangees.indexed) ...[
                            if (i > 0) const SizedBox(height: 16),
                            Text(titre, style: typo.titleMedium),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                for (final (j, t) in titres.indexed) ...[
                                  if (j > 0) const SizedBox(width: 10),
                                  _Affiche(
                                    chemin: t.affiche,
                                    // seule sur l'image, une rangée peut respirer
                                    largeur: rangees.length == 1 ? 97 : 80,
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        CodeQr(
                          donnees: lienProfil(profil.pseudo, invitation: true),
                          taille: 84,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Suis-moi sur SyncWatch',
                                style: typo.titleMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text('Scanne le code', style: typo.bodySmall),
                              const SizedBox(height: 6),
                              Text(
                                'Affiches : TMDB',
                                style: typo.labelSmall?.copyWith(fontSize: 8),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Des `Image` toutes simples, sans le fondu d'apparition du reste de l'app : il
// se verrait sur l'image capturée.

class _Avatar extends StatelessWidget {
  final ProfilPublic profil;
  const _Avatar({required this.profil});

  @override
  Widget build(BuildContext context) {
    const taille = 60.0;
    final initiales = AvatarUtilisateur(pseudo: profil.pseudo, taille: taille);
    final avatar = profil.avatar;
    if (avatar == null || avatar.isEmpty) return initiales;
    return ClipOval(
      child: Image(
        image: CachedNetworkImageProvider(avatar),
        width: taille,
        height: taille,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => initiales,
      ),
    );
  }
}

class _Affiche extends StatelessWidget {
  final String? chemin;
  final double largeur;
  const _Affiche({required this.chemin, required this.largeur});

  @override
  Widget build(BuildContext context) {
    final hauteur = largeur * 1.5;
    final substitut = AfficheTmdb(
      chemin: null,
      largeur: largeur,
      hauteur: hauteur,
      rayon: 8,
    );
    final url = urlImageTmdb(chemin);
    if (url == null) return substitut;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image(
        image: CachedNetworkImageProvider(url),
        width: largeur,
        height: hauteur,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => substitut,
      ),
    );
  }
}
