// Exploration de l'accueil : puces de genres, rangée par plateforme, et
// chargement page par page des listes « Voir tout ».
import 'package:flutter/material.dart';

import '../api/client_api.dart';
import '../ecrans/ecran_liste_resultats.dart';
import '../modeles/modeles.dart';
import '../theme.dart';
import 'rangee_resultats.dart';

/// Charge la page `page` (à partir de 1) d'une liste de l'API.
typedef ChargeurPage = Future<List<ResultatRecherche>> Function(int page);

/// Chargeur paginé d'une route d'exploration (`/search/…`).
ChargeurPage chargeurListe(String chemin,
        [Map<String, String> params = const {}]) =>
    (page) async {
      final donnees =
          await api.get(chemin, params: {...params, 'page': '$page'}) as List;
      return [
        for (final r in donnees)
          ResultatRecherche.depuisJson(r as Map<String, dynamic>)
      ];
    };

/// Genres proposés en puces : clé de l'API (liste fermée) et libellé.
const genresExploration = [
  ('action', 'Action'),
  ('comedie', 'Comédie'),
  ('drame', 'Drame'),
  ('crime', 'Crime'),
  ('science_fiction', 'SF et fantastique'),
  ('thriller', 'Thriller'),
  ('horreur', 'Horreur'),
  ('romance', 'Romance'),
  ('animation', 'Animation'),
  ('documentaire', 'Documentaire'),
  ('famille', 'Famille'),
];

/// Plateformes de streaming en France : clé de l'API et libellé.
const plateformesExploration = [
  ('netflix', 'Netflix'),
  ('prime', 'Prime Video'),
  ('disney', 'Disney+'),
  ('canal', 'Canal+'),
  ('apple', 'Apple TV+'),
];

/// Ouvre la liste paginée d'une route d'exploration.
void ouvrirListe(BuildContext context, String titre, String chemin,
    [Map<String, String> params = const {}]) {
  Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => EcranListeResultats.paginee(
          titre: titre, chargerPage: chargeurListe(chemin, params))));
}

/// Barre de genres en haut de l'accueil : un tap ouvre le genre, séries et
/// films mêlés, page par page.
class PucesGenres extends StatelessWidget {
  const PucesGenres({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: genresExploration.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final (cle, libelle) = genresExploration[i];
          return ActionChip(
            label: Text(libelle),
            labelStyle: _styleLibelle(context, actif: false),
            backgroundColor: CouleursSW.surface,
            side: BorderSide.none,
            shape: const StadiumBorder(),
            onPressed: () =>
                ouvrirListe(context, libelle, '/search/genre', {'genre': cle}),
          );
        },
      ),
    );
  }
}

/// « Sur tes plateformes » : une puce par plateforme, et les séries et films
/// récents de celle qui est choisie.
class RangeePlateformes extends StatefulWidget {
  final void Function(ResultatRecherche) surOuvrir;
  final Widget Function(String titre, String sousTitre, VoidCallback surVoirTout)
      entete;

  const RangeePlateformes(
      {super.key, required this.surOuvrir, required this.entete});

  @override
  State<RangeePlateformes> createState() => _RangeePlateformesState();
}

class _RangeePlateformesState extends State<RangeePlateformes> {
  var _choisie = plateformesExploration.first;
  // une plateforme déjà vue ne se recharge pas quand on revient dessus
  final _pages = <String, Future<List<ResultatRecherche>>>{};

  Future<List<ResultatRecherche>> _page(String cle) => _pages.putIfAbsent(
      cle, () => chargeurListe('/search/plateforme', {'plateforme': cle})(1));

  @override
  Widget build(BuildContext context) {
    final (cle, libelle) = _choisie;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        widget.entete(
            'Sur tes plateformes',
            'Séries et films récents en France',
            () => ouvrirListe(context, 'Récents sur $libelle',
                '/search/plateforme', {'plateforme': cle})),
        const SizedBox(height: 12),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: plateformesExploration.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final plateforme = plateformesExploration[i];
              final actif = plateforme == _choisie;
              return ChoiceChip(
                label: Text(plateforme.$2),
                labelStyle: _styleLibelle(context, actif: actif),
                selected: actif,
                showCheckmark: false,
                backgroundColor: CouleursSW.surface,
                selectedColor: CouleursSW.accent,
                side: BorderSide.none,
                shape: const StadiumBorder(),
                onSelected: (_) => setState(() => _choisie = plateforme),
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        CarrouselResultats(
            key: ValueKey(cle), resultats: _page(cle), surOuvrir: widget.surOuvrir),
      ],
    );
  }
}

TextStyle? _styleLibelle(BuildContext context, {required bool actif}) =>
    Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: actif ? Colors.white : CouleursSW.texte,
        fontWeight: actif ? FontWeight.w600 : FontWeight.w500);
