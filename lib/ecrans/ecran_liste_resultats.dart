// « Voir tout » — grille 3 colonnes d'affiches 2:3 pour une liste de
// résultats découverte (tendances, nouveautés, genres, plateformes…).
//
// Deux usages : une liste déjà chargée (`resultats`), ou une liste paginée
// (`chargerPage`) qui charge la page suivante en approchant du bas. « Voir
// tout » ne montrait que les 20 titres de la rangée.
import 'package:flutter/material.dart';

import '../api/client_api.dart';
import '../modeles/modeles.dart';
import '../widgets/affiche_tmdb.dart';
import 'ecran_fiche_film.dart';
import 'ecran_fiche_serie.dart';

class EcranListeResultats extends StatefulWidget {
  /// Pages lisibles au plus : la même borne que l'API.
  static const pagesMax = 20;

  final String titre;
  final Future<List<ResultatRecherche>>? resultats;
  final Future<List<ResultatRecherche>> Function(int page)? chargerPage;

  const EcranListeResultats(
      {super.key,
      required this.titre,
      required Future<List<ResultatRecherche>> this.resultats})
      : chargerPage = null;

  const EcranListeResultats.paginee(
      {super.key,
      required this.titre,
      required Future<List<ResultatRecherche>> Function(int page)
          this.chargerPage})
      : resultats = null;

  @override
  State<EcranListeResultats> createState() => _EcranListeResultatsState();
}

class _EcranListeResultatsState extends State<EcranListeResultats> {
  final _liste = <ResultatRecherche>[];
  final _deja = <(String, int)>{};
  var _page = 0;
  var _fin = false;
  var _chargement = false;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    _suivante();
  }

  /// Charge la page suivante. Une page vide, ou la dernière permise, clôt la
  /// liste. Un titre déjà affiché n'est pas répété : d'une page à l'autre,
  /// TMDB en décale parfois un quand la popularité bouge.
  Future<void> _suivante() async {
    if (_chargement || _fin) return;
    setState(() {
      _chargement = true;
      _erreur = null;
    });
    final page = _page + 1;
    try {
      final charger = widget.chargerPage;
      final nouveaux =
          charger == null ? await widget.resultats! : await charger(page);
      if (!mounted) return;
      setState(() {
        for (final r in nouveaux) {
          if (_deja.add((r.type, r.referenceTmdb))) _liste.add(r);
        }
        _page = page;
        _fin = charger == null ||
            nouveaux.isEmpty ||
            page >= EcranListeResultats.pagesMax;
      });
    } on ExceptionApi catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    } finally {
      if (mounted) setState(() => _chargement = false);
    }
  }

  bool _surDefilement(ScrollNotification notification) {
    if (notification.metrics.extentAfter < 600) _suivante();
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.titre)),
      body: _liste.isEmpty
          ? Center(
              child: _chargement
                  ? const CircularProgressIndicator()
                  : _erreur != null
                      ? _Reessayer(message: _erreur!, surReessayer: _suivante)
                      : Text('Rien à afficher.', style: typo.bodySmall))
          : NotificationListener<ScrollNotification>(
              onNotification: _surDefilement,
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                    sliver: SliverGrid.builder(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 2 / 3, // affiches 2:3, cf. charte
                      ),
                      itemCount: _liste.length,
                      itemBuilder: (context, i) {
                        final resultat = _liste[i];
                        return GestureDetector(
                          onTap: () => ouvrirFiche(context, resultat),
                          child: LayoutBuilder(
                            builder: (_, contraintes) => AfficheTmdb(
                                chemin: resultat.affiche,
                                largeur: contraintes.maxWidth,
                                hauteur: contraintes.maxHeight),
                          ),
                        );
                      },
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                      child: Center(
                        child: _chargement
                            ? const CircularProgressIndicator()
                            : _erreur != null
                                ? _Reessayer(
                                    message: _erreur!, surReessayer: _suivante)
                                : const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _Reessayer extends StatelessWidget {
  final String message;
  final VoidCallback surReessayer;
  const _Reessayer({required this.message, required this.surReessayer});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message,
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center),
        TextButton(onPressed: surReessayer, child: const Text('Réessayer')),
      ],
    );
  }
}

/// Ouvre la fiche série ou film selon le type du résultat.
Future<void> ouvrirFiche(BuildContext context, ResultatRecherche resultat) {
  final page = resultat.type == 'serie'
      ? EcranFicheSerie(referenceTmdb: resultat.referenceTmdb)
      : EcranFicheFilm(referenceTmdb: resultat.referenceTmdb);
  return Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
}
