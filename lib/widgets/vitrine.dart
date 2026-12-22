// Le haut d'un profil : les genres favoris et les titres préférés. Les mêmes
// blocs servent à son propre profil et à celui des autres.
import 'package:flutter/material.dart';

import '../ecrans/ecran_liste_resultats.dart'; // ouvrirFiche
import '../modeles/modeles.dart';
import '../theme.dart';
import 'affiche_tmdb.dart';

class GenresVitrine extends StatelessWidget {
  final List<GenreRegarde> genres;
  const GenresVitrine({super.key, required this.genres});

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final genre in genres)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: CouleursSW.accent.withValues(alpha: .15),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            genre.libelle,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: CouleursSW.texte),
          ),
        ),
    ],
  );
}

/// Les 3 séries et 3 films préférés.
///
/// Avec [surModifier] (son propre profil), les places libres se voient et
/// mènent au choix. Sans, seuls les titres choisis s'affichent.
class SectionPreferes extends StatelessWidget {
  final Epingles epingles;
  final ValueChanged<String>? surModifier; // reçoit "serie" ou "film"
  const SectionPreferes({super.key, required this.epingles, this.surModifier});

  @override
  Widget build(BuildContext context) {
    final modifier = surModifier;
    if (epingles.vide) {
      return modifier == null
          ? const SizedBox.shrink()
          : _Invitation(surTape: () => modifier('serie'));
    }
    final rangees = [
      ('serie', 'Séries préférées', epingles.series),
      ('film', 'Films préférés', epingles.films),
    ].where((r) => modifier != null || r.$3.isNotEmpty);
    return Column(
      children: [
        for (final (i, (type, titre, titres)) in rangees.indexed) ...[
          if (i > 0) const SizedBox(height: 20),
          _Rangee(
            titre: titre,
            titres: titres,
            surModifier: modifier == null ? null : () => modifier(type),
          ),
        ],
      ],
    );
  }
}

class _Rangee extends StatelessWidget {
  final String titre;
  final List<ResultatRecherche> titres;
  final VoidCallback? surModifier;
  const _Rangee({required this.titre, required this.titres, this.surModifier});

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(titre, style: typo.titleMedium)),
            if (surModifier != null)
              TextButton(onPressed: surModifier, child: const Text('Modifier')),
          ],
        ),
        SizedBox(height: surModifier == null ? 12 : 4),
        Row(
          children: [
            for (var i = 0; i < Epingles.maximum; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: i < titres.length
                    ? _Affiche(titre: titres[i])
                    : surModifier == null
                    ? const SizedBox.shrink()
                    : _PlaceLibre(surTape: surModifier!),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _Affiche extends StatelessWidget {
  final ResultatRecherche titre;
  const _Affiche({required this.titre});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: titre.titre,
    child: GestureDetector(
      onTap: () => ouvrirFiche(context, titre),
      child: AspectRatio(
        aspectRatio: 2 / 3,
        child: LayoutBuilder(
          builder: (_, contraintes) => AfficheTmdb(
            chemin: titre.affiche,
            largeur: contraintes.maxWidth,
            hauteur: contraintes.maxHeight,
          ),
        ),
      ),
    ),
  );
}

class _PlaceLibre extends StatelessWidget {
  final VoidCallback surTape;
  const _PlaceLibre({required this.surTape});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Choisir un titre',
    child: GestureDetector(
      onTap: surTape,
      child: AspectRatio(
        aspectRatio: 2 / 3,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: CouleursSW.surface.withValues(alpha: .5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: .08)),
          ),
          child: const Icon(Icons.add, color: CouleursSW.texteSecondaire),
        ),
      ),
    ),
  );
}

/// Rien de choisi : six cases vides prendraient tout l'écran pour ne rien dire.
class _Invitation extends StatelessWidget {
  final VoidCallback surTape;
  const _Invitation({required this.surTape});

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return Card(
      child: ListTile(
        leading: const Icon(Icons.push_pin_outlined, color: CouleursSW.accent),
        title: Text('Choisis tes préférés', style: typo.bodyMedium),
        subtitle: Text(
          '3 séries et 3 films sur ton profil',
          style: typo.bodySmall,
        ),
        trailing: const Icon(
          Icons.chevron_right,
          color: CouleursSW.texteSecondaire,
        ),
        onTap: surTape,
      ),
    );
  }
}
