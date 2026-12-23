// Fiche série — backdrop, chips genres, notes, suivi, progression, saisons,
// synopsis, où regarder, titres similaires. Maquette HD · Fiche série.
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/material.dart';

import '../api/client_api.dart';
import '../widgets/squelette.dart';
import '../modeles/modeles.dart';
import '../theme.dart';
import '../widgets/affiche_tmdb.dart';
import '../widgets/avis_abonnements.dart';
import '../widgets/collections.dart';
import '../widgets/section_casting.dart';
import '../widgets/bouton_bande_annonce.dart';
import '../widgets/feuille_recommander.dart';
import '../widgets/fiche_extras.dart';
import '../widgets/fond_glace.dart';
import '../widgets/progression_abonnements.dart';
import 'ecran_liste_resultats.dart';
import '../widgets/feuille_verre.dart';
import '../widgets/verre.dart';

/// Statuts de diffusion TMDB → libellés français.
const _statutsDiffusion = {
  'Returning Series': 'En cours',
  'Ended': 'Terminée',
  'Canceled': 'Annulée',
  'In Production': 'En production',
  'Planned': 'Prévue',
  'Pilot': 'Pilote',
};

class EcranFicheSerie extends StatefulWidget {
  final int referenceTmdb;
  const EcranFicheSerie({super.key, required this.referenceTmdb});

  @override
  State<EcranFicheSerie> createState() => _EcranFicheSerieState();
}

class _EcranFicheSerieState extends State<EcranFicheSerie> {
  SeriePublique? _serie;
  List<SaisonAvecEpisodes> _saisons = [];
  SuiviPublic? _suivi;
  bool _chargement = true;
  String? _erreur;
  late Future<PlateformesVisionnage> _plateformes;
  late Future<List<ResultatRecherche>> _similaires;

  @override
  void initState() {
    super.initState();
    _plateformes = _chargerPlateformes();
    _similaires = _chargerSimilaires();
    _charger();
  }

  Future<PlateformesVisionnage> _chargerPlateformes() async =>
      PlateformesVisionnage.depuisJson(
          await api.get('/series/${widget.referenceTmdb}/plateformes')
              as Map<String, dynamic>);

  Future<List<ResultatRecherche>> _chargerSimilaires() async {
    final donnees =
        await api.get('/series/${widget.referenceTmdb}/similaires') as List;
    return [
      for (final r in donnees)
        ResultatRecherche.depuisJson(r as Map<String, dynamic>)
    ];
  }

  /// [silencieux] : rafraîchit les données SANS afficher le spinner plein écran
  /// (utilisé après une action optimiste — le contenu se met à jour en place).
  /// Exécute [appel] en traitant un 404 comme une absence, pas comme une
  /// erreur — les autres codes remontent normalement.
  static Future<dynamic> _sauf404(Future<dynamic> Function() appel) async {
    try {
      return await appel();
    } on ExceptionApi catch (e) {
      if (e.code == 404) return null;
      rethrow;
    }
  }

  Future<void> _charger({bool silencieux = false}) async {
    if (!silencieux) {
      setState(() {
        _chargement = true;
        _erreur = null;
      });
    }
    try {
      // Les trois appels sont indépendants : les enchaîner coûtait trois
      // allers-retours bout à bout là où un seul temps d'attente suffit.
      //
      // Saisons et suivi sont absents tant que personne ne suit la série (le
      // cache n'est pas rempli) : un 404 y est un état normal, pas une panne,
      // d'où le repli sur null plutôt qu'une exception.
      final resultats = await Future.wait([
        api.get('/series/${widget.referenceTmdb}'),
        _sauf404(() => api.get('/series/${widget.referenceTmdb}/saisons')),
        // PATCH vide : renvoie le suivi actuel sans le modifier, 404 sinon.
        _sauf404(() => api.patch('/series/${widget.referenceTmdb}/suivre',
            corps: const {})),
      ]);

      final serie =
          SeriePublique.depuisJson(resultats[0] as Map<String, dynamic>);
      final saisons = [
        for (final s in (resultats[1] as List? ?? const []))
          SaisonAvecEpisodes.depuisJson(s as Map<String, dynamic>)
      ];
      final suivi = resultats[2] == null
          ? null
          : SuiviPublic.depuisJson(resultats[2] as Map<String, dynamic>);

      if (!mounted) return;
      setState(() {
        _serie = serie;
        _saisons = saisons;
        _suivi = suivi;
        _chargement = false;
      });
    } catch (e) {
      if (!mounted) return;
      // en silencieux, on ne blanchit pas la page : on garde le contenu affiché
      if (silencieux) return;
      setState(() {
        _erreur = e.toString();
        _chargement = false;
      });
    }
  }

  /// [statut] : « en_cours » pour le bouton Suivre, « a_voir » pour la mettre
  /// de côté sans l'avoir commencée.
  Future<void> _suivre({String statut = 'en_cours'}) async {
    final avant = _suivi;
    // optimiste : le bouton passe à « suivi » immédiatement
    setState(() => _suivi = SuiviPublic.depuisJson(
        {'statut_suivi': statut, 'favori': false}));
    try {
      await api.post('/series/${widget.referenceTmdb}/suivre',
          corps: {'statut_suivi': statut});
      _snack(statut == 'a_voir'
          ? 'Ajoutée à ta liste « À voir »'
          : 'Série suivie');
      // suivre remplit le cache (saisons, épisodes) : on les charge en fond, sans spinner
      await _charger(silencieux: true);
    } on ExceptionApi catch (e) {
      if (mounted) setState(() => _suivi = avant); // rollback
      _snack(e.message);
    }
  }

  Future<void> _changerStatut(String statut) async {
    final avant = _suivi;
    setState(() => _suivi = SuiviPublic.depuisJson(
        {'statut_suivi': statut, 'favori': avant?.favori ?? false}));
    try {
      await api.patch('/series/${widget.referenceTmdb}/suivre',
          corps: {'statut_suivi': statut});
      _snack('Série marquée « ${libellesStatutSuivi[statut]} »');
    } on ExceptionApi catch (e) {
      if (mounted) setState(() => _suivi = avant); // rollback
      _snack(e.message);
    }
  }

  /// Le favori n'existe que sur une série suivie : l'API le porte sur la
  /// ligne de suivi.
  Future<void> _basculerFavori() async {
    final avant = _suivi;
    if (avant == null) return;
    setState(() => _suivi = SuiviPublic.depuisJson(
        {'statut_suivi': avant.statutSuivi, 'favori': !avant.favori}));
    try {
      await api.patch('/series/${widget.referenceTmdb}/suivre',
          corps: {'favori': !avant.favori});
      _snack(avant.favori ? 'Retirée de tes favoris' : 'Ajoutée à tes favoris');
    } on ExceptionApi catch (e) {
      if (mounted) setState(() => _suivi = avant); // rollback
      _snack(e.message);
    }
  }

  Future<void> _nePlusSuivre() async {
    final avant = _suivi;
    setState(() => _suivi = null); // optimiste
    try {
      await api.delete('/series/${widget.referenceTmdb}/suivre');
      _snack('Tu ne suis plus cette série');
    } on ExceptionApi catch (e) {
      if (mounted) setState(() => _suivi = avant); // rollback
      _snack(e.message);
    }
  }

  /// Bascule un épisode vu / non vu. La coche change immédiatement, l'appel
  /// part derrière, et l'état revient en place s'il échoue. [aussi] rebâtit la
  /// feuille de saison, qui a son propre State et n'écoute pas celui-ci.
  Future<void> _basculerEpisode(EpisodeDansSaison episode,
      {required String libelle, VoidCallback? aussi}) async {
    final avant = episode.vu;
    setState(() => episode.vu = !avant);
    aussi?.call();
    try {
      if (avant) {
        await api.delete('/episodes/${episode.idEpisode}/vu');
        _snack('$libelle décoché');
      } else {
        await api.post('/episodes/${episode.idEpisode}/vu');
        _commencee();
        _snack('$libelle marqué vu');
      }
    } on ExceptionApi catch (e) {
      if (mounted) setState(() => episode.vu = avant);
      aussi?.call();
      _snack(e.message);
    }
  }

  /// Marque ou dé-marque toute la saison — un « Tout marquer vu » par mégarde
  /// doit pouvoir se défaire d'un geste.
  Future<void> _basculerSaison(SaisonAvecEpisodes saison,
      {VoidCallback? aussi}) async {
    final diffuses = saison.episodes.where((e) => e.diffuse).toList();
    if (diffuses.isEmpty) return;
    final toutVu = diffuses.every((e) => e.vu);
    final avant = {for (final e in saison.episodes) e.idEpisode: e.vu};

    setState(() {
      // dé-marquer efface toute la saison, y compris un épisode non diffusé
      // qui aurait été marqué à la main ; marquer ne touche que le diffusé.
      for (final e in toutVu ? saison.episodes : diffuses) {
        e.vu = !toutVu;
      }
    });
    aussi?.call();
    try {
      if (toutVu) {
        await api.delete('/saisons/${saison.idSaison}/vu');
        _snack('Saison ${saison.numSaison} décochée');
      } else {
        await api.post('/saisons/${saison.idSaison}/vu');
        _commencee();
        _snack('Saison ${saison.numSaison} marquée vue');
      }
    } on ExceptionApi catch (e) {
      if (mounted) {
        setState(() {
          for (final e in saison.episodes) {
            e.vu = avant[e.idEpisode]!;
          }
        });
      }
      aussi?.call();
      _snack(e.message);
    }
  }

  /// Épisodes diffusés, pas encore vus, placés avant [episode]. Même règle que
  /// l'API : les hors-série (saison 0) ne sont pas « avant » la saison 1.
  List<EpisodeDansSaison> _manquantsAvant(
          SaisonAvecEpisodes saison, EpisodeDansSaison episode) =>
      [
        for (final s in _saisons)
          if (s.idSaison == saison.idSaison ||
              (s.numSaison > 0 && s.numSaison < saison.numSaison))
            for (final e in s.episodes)
              if (e.diffuse &&
                  !e.vu &&
                  (s.idSaison != saison.idSaison ||
                      e.numEpisode < episode.numEpisode))
                e
      ];

  /// « J'en suis là » : coche d'un coup tout ce qui précède [episode], saisons
  /// d'avant comprises.
  Future<void> _rattraper(SaisonAvecEpisodes saison, EpisodeDansSaison episode,
      {VoidCallback? aussi}) async {
    final manquants = _manquantsAvant(saison, episode);
    if (manquants.isEmpty) return;
    void cocher(bool vu) {
      if (!mounted) return;
      setState(() {
        for (final e in manquants) {
          e.vu = vu;
        }
      });
      aussi?.call();
    }

    cocher(true);
    try {
      await api.post('/episodes/${episode.idEpisode}/vu-jusqu-ici');
      _commencee();
      _snack(manquants.length == 1
          ? '1 épisode marqué vu'
          : '${manquants.length} épisodes marqués vus');
    } on ExceptionApi catch (e) {
      cocher(false);
      _snack(e.message);
    }
  }

  /// Même règle que l'API : une série « à voir » dont on coche un épisode
  /// passe en cours. Sans ce reflet, la fiche affichait encore « À voir ».
  void _commencee() {
    final suivi = _suivi;
    if (suivi == null || suivi.statutSuivi != 'a_voir' || !mounted) return;
    setState(() => _suivi = SuiviPublic.depuisJson(
        {'statut_suivi': 'en_cours', 'favori': suivi.favori}));
  }

  void _snack(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_chargement) {
      // l'ossature reprend la géométrie de la fiche : le contenu s'installe
      // là où elle l'annonçait, sans sursaut de mise en page
      return const Scaffold(
          body: AvecMentionReveil(child: SqueletteFiche()));
    }
    if (_erreur != null || _serie == null) {
      return Scaffold(
        appBar: AppBar(actions: [
          IconButton(
            icon: const Icon(Icons.send_outlined),
            tooltip: 'Recommander à un ami',
            onPressed: () => ouvrirRecommander(context,
                referenceTmdb: widget.referenceTmdb, type: 'serie'),
          ),
        ]),
        body: Center(
            child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_erreur ?? 'Série introuvable',
                    style: Theme.of(context).textTheme.bodySmall,
                    textAlign: TextAlign.center))),
      );
    }

    final serie = _serie!;
    final typo = Theme.of(context).textTheme;
    final progression = progressionSerie(_saisons);

    return LumiereAffiche(
      chemin: serie.imageDeFond ?? serie.affiche,
      portee: Portee.page,
      child: Scaffold(
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            _Bandeau(
              serie: serie,
              actions: ActionsFicheVerre(
                favori: _suivi?.favori,
                surFavori: _basculerFavori,
                surAjouter: () => ouvrirAjoutCollection(context,
                    type: 'serie', referenceTmdb: widget.referenceTmdb),
                surRecommander: () => ouvrirRecommander(context,
                    referenceTmdb: widget.referenceTmdb, type: 'serie'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                          child: Text(serie.titre, style: typo.headlineMedium)),
                      // sur iOS 26, ces actions sont en verre sur l'image du haut
                      if (!verreNatif) ...[
                      if (_suivi case final suivi?)
                        IconButton(
                          icon: Icon(
                              suivi.favori ? Icons.favorite : Icons.favorite_border,
                              color: suivi.favori
                                  ? CouleursSW.danger
                                  : CouleursSW.texteSecondaire),
                          tooltip: suivi.favori
                              ? 'Retirer des favoris'
                              : 'Ajouter aux favoris',
                          onPressed: _basculerFavori,
                        ),
                      IconButton(
                        icon: const Icon(Icons.playlist_add,
                            color: CouleursSW.texteSecondaire),
                        tooltip: 'Ajouter à une collection',
                        onPressed: () => ouvrirAjoutCollection(context,
                            type: 'serie', referenceTmdb: widget.referenceTmdb),
                      ),
                      IconButton(
                        icon: const Icon(Icons.send_outlined,
                            color: CouleursSW.texteSecondaire),
                        tooltip: 'Recommander à un ami',
                        onPressed: () => ouvrirRecommander(context,
                            referenceTmdb: widget.referenceTmdb, type: 'serie'),
                      ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  ChipsGenres(genres: serie.genres),
                  const SizedBox(height: 10),
                  Text(_meta(serie), style: typo.bodySmall),
                  const SizedBox(height: 20),
                  BlocNoterFiche(
                      idSerie: serie.idSerie, noteTmdb: serie.noteMoyenneTmdb),
                  const SizedBox(height: 12),
                  _boutonSuivi(),
                  BoutonBandeAnnonce(
                      type: 'series',
                      referenceTmdb: widget.referenceTmdb,
                      titre: serie.titre),
                  if (_saisons.isNotEmpty && progression.total > 0) ...[
                    const SizedBox(height: 20),
                    Text('${progression.vus} / ${progression.total} épisodes vus',
                        style: typo.bodySmall
                            ?.copyWith(color: CouleursSW.texte)),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                          value: progression.vus / progression.total,
                          minHeight: 6),
                    ),
                  ],
                  if (_saisons.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    for (final saison
                        in _saisons.where((s) => s.numSaison > 0)) ...[
                      _CarteSaison(
                          saison: saison,
                          surOuvrir: () => _ouvrirSaison(saison)),
                      const SizedBox(height: 12),
                    ],
                  ] else if (_suivi == null) ...[
                    const SizedBox(height: 20),
                    Text(
                        'Suis la série pour voir ses saisons et cocher tes épisodes.',
                        style: typo.bodySmall),
                  ],
                  if (serie.synopsis != null && serie.synopsis!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(serie.synopsis!,
                        style: typo.bodySmall?.copyWith(height: 1.5)),
                  ],
                  SectionCasting(
                      type: 'series', referenceTmdb: widget.referenceTmdb),
                  ProgressionAbonnements(referenceTmdb: widget.referenceTmdb),
                  AvisAbonnements(cle: 'id_serie', id: serie.idSerie),
                  SectionOuRegarder(plateformes: _plateformes),
                  SectionSimilaires(
                      resultats: _similaires, surOuvrir: _ouvrirResultat),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _meta(SeriePublique serie) {
    final morceaux = <String>[
      if (serie.datePremiereDiffusion != null)
        '${serie.datePremiereDiffusion!.year}',
      if (serie.statutDiffusion != null)
        _statutsDiffusion[serie.statutDiffusion] ?? serie.statutDiffusion!,
    ];
    return morceaux.join(' · ');
  }

  void _ouvrirResultat(ResultatRecherche resultat) {
    ouvrirFiche(context, resultat).then((_) => _charger());
  }

  Widget _boutonSuivi() {
    final suivi = _suivi;
    if (suivi == null) {
      // Deux entrées : la commencer, ou la mettre de côté. Sans la seconde,
      // « À voir » n'existait que caché dans le menu d'une série déjà suivie.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElevatedButton.icon(
              onPressed: _suivre,
              icon: const Icon(Icons.add, size: 20),
              label: const Text('Suivre')),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _suivre(statut: 'a_voir'),
            style:
                OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            icon: const Icon(Icons.bookmark_add_outlined, size: 20),
            label: const Text('À voir plus tard'),
          ),
        ],
      );
    }
    return ElevatedButton.icon(
      onPressed: _menuSuivi,
      icon: const Icon(Icons.check, size: 20),
      label: Text('Suivie · ${libellesStatutSuivi[suivi.statutSuivi]}'),
    );
  }

  Future<void> _menuSuivi() async {
    if (verreNatif) {
      // la feuille d'actions native, en verre : le statut actuel en message,
      // les autres en choix, et la sortie en rouge
      final actuel = _suivi?.statutSuivi;
      final choix = await CNActionSheet.show<String>(
        context: context,
        title: 'Suivie · ${libellesStatutSuivi[actuel]}',
        cancelLabel: 'Annuler',
        actions: [
          for (final entree in libellesStatutSuivi.entries)
            if (entree.key != actuel)
              CNActionSheetAction(label: entree.value, value: entree.key),
          const CNActionSheetAction(
              label: 'Ne plus suivre', value: '', isDestructive: true),
        ],
      );
      if (choix == null || !mounted) return;
      choix.isEmpty ? _nePlusSuivre() : _changerStatut(choix);
      return;
    }
    afficherFeuille(
      context: context,
      builder: (contexteFeuille) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            for (final entree in libellesStatutSuivi.entries)
              ListTile(
                title: Text(entree.value),
                trailing: _suivi?.statutSuivi == entree.key
                    ? const Icon(Icons.check, color: CouleursSW.texte)
                    : null,
                onTap: () {
                  Navigator.of(contexteFeuille).pop();
                  _changerStatut(entree.key);
                },
              ),
            const Divider(),
            ListTile(
              title: const Text('Ne plus suivre',
                  style: TextStyle(color: CouleursSW.danger)),
              leading:
                  const Icon(Icons.close, color: CouleursSW.danger, size: 20),
              onTap: () {
                Navigator.of(contexteFeuille).pop();
                _nePlusSuivre();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  /// Feuille de la saison : chaque ligne se coche et se décoche sur place, la
  /// feuille reste ouverte. `majFeuille` la rebâtit — elle a son propre State.
  void _ouvrirSaison(SaisonAvecEpisodes saison) {
    // dernier épisode coché dans cette feuille : s'il laisse des trous avant
    // lui, un bandeau propose de les combler
    EpisodeDansSaison? repere;
    afficherFeuille(
      context: context,
      isScrollControlled: true,
      builder: (contexteFeuille) => StatefulBuilder(
        builder: (_, majFeuille) {
          void rafraichir() {
            if (contexteFeuille.mounted) majFeuille(() {});
          }

          final diffuses = saison.episodes.where((e) => e.diffuse).toList();
          final toutVu = diffuses.isNotEmpty && diffuses.every((e) => e.vu);
          String code(EpisodeDansSaison e) =>
              'S${saison.numSaison.toString().padLeft(2, '0')}'
              'E${e.numEpisode.toString().padLeft(2, '0')}';
          final ancre = repere;
          final manquants = ancre == null || !ancre.vu
              ? 0
              : _manquantsAvant(saison, ancre).length;

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: .6,
            builder: (_, defilement) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 16, 8),
                  child: Row(
                    children: [
                      Text('Saison ${saison.numSaison}',
                          style: Theme.of(context).textTheme.titleLarge),
                      const Spacer(),
                      TextButton(
                        onPressed: diffuses.isEmpty
                            ? null
                            : () => _basculerSaison(saison, aussi: rafraichir),
                        child: Text(
                            toutVu ? 'Tout décocher' : 'Tout marquer vu'),
                      ),
                    ],
                  ),
                ),
                if (ancre != null && manquants > 0)
                  _BandeauRattrapage(
                    texte: manquants == 1
                        ? 'Il reste 1 épisode à cocher avant ${code(ancre)}'
                        : 'Il reste $manquants épisodes à cocher '
                            'avant ${code(ancre)}',
                    surCocher: () =>
                        _rattraper(saison, ancre, aussi: rafraichir),
                  ),
                Expanded(
                  child: ListView.builder(
                    controller: defilement,
                    itemCount: saison.episodes.length,
                    itemBuilder: (_, i) {
                      final episode = saison.episodes[i];
                      return ListTile(
                        leading: Text(
                            episode.numEpisode.toString().padLeft(2, '0'),
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: CouleursSW.texteSecondaire)),
                        title: Text(
                            episode.titre ?? 'Épisode ${episode.numEpisode}',
                            style: Theme.of(context).textTheme.bodyMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        subtitle: episode.diffuse
                            ? null
                            : const Text('Pas encore diffusé'),
                        trailing: Icon(
                            episode.vu
                                ? Icons.check_circle
                                : Icons.check_circle_outline,
                            color: episode.vu
                                ? CouleursSW.accent
                                : CouleursSW.texteSecondaire),
                        // un épisode vu se décoche : c'est le rattrapage d'un
                        // clic malencontreux, il n'y en avait aucun avant.
                        onTap: episode.diffuse || episode.vu
                            ? () async {
                                await _basculerEpisode(episode,
                                    libelle: code(episode), aussi: rafraichir);
                                // après la réponse : proposé plus tôt, le
                                // rattrapage pourrait doubler la coche et la
                                // compter comme un revisionnage
                                if (episode.vu) repere = episode;
                                rafraichir();
                              }
                            : null,
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// « 24 épisodes avant S03E05 ne sont pas cochés — Tout cocher ».
class _BandeauRattrapage extends StatelessWidget {
  final String texte;
  final VoidCallback surCocher;
  const _BandeauRattrapage({required this.texte, required this.surCocher});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
        decoration: BoxDecoration(
          color: CouleursSW.glace,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
                child:
                    Text(texte, style: Theme.of(context).textTheme.bodyMedium)),
            TextButton(onPressed: surCocher, child: const Text('Tout cocher')),
          ],
        ),
      );
}

class _Bandeau extends StatelessWidget {
  final SeriePublique serie;

  /// Les actions en verre, en haut à droite (iOS 26 seulement).
  final Widget actions;
  const _Bandeau({required this.serie, required this.actions});

  @override
  Widget build(BuildContext context) {
    final url = urlImageTmdb(serie.imageDeFond ?? serie.affiche, largeur: 780);
    return SizedBox(
      height: 230,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // l'image s'efface vers le bas et laisse voir le fond de la page
          if (url != null)
            ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (zone) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black,
                  Color(0xD9000000),
                  Color(0x80000000),
                  Color(0x2E000000),
                  Color(0x0A000000),
                  Colors.transparent,
                ],
                stops: [.25, .45, .65, .82, .92, 1],
              ).createShader(zone),
              child: CachedNetworkImage(imageUrl: url, fit: BoxFit.cover),
            ),
          if (verreNatif)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const BoutonRetourVerre(),
                    const Spacer(),
                    actions,
                  ],
                ),
              ),
            )
          else
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Material(
                  color: CouleursSW.fond.withValues(alpha: .6),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.of(context).pop(),
                    child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(Icons.arrow_back,
                            color: CouleursSW.texte, size: 20)),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CarteSaison extends StatelessWidget {
  final SaisonAvecEpisodes saison;
  final VoidCallback surOuvrir;

  const _CarteSaison({required this.saison, required this.surOuvrir});

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    final vus = saison.episodes.where((e) => e.vu).length;
    final total = saison.episodes.length;
    final complete = total > 0 && vus == total;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: surOuvrir,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Saison ${saison.numSaison}', style: typo.titleMedium),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: 180,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                            value: total == 0 ? 0 : vus / total,
                            minHeight: 6),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '$vus / $total',
                style: typo.bodySmall?.copyWith(
                    color: complete
                        ? CouleursSW.texte
                        : CouleursSW.texteSecondaire,
                    fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
