// Accueil — puces de genres, « À regarder ce soir » (prochain épisode de
// chaque série en cours), « Tu pourrais aimer » (suggestions perso), puis
// bloc découverte : tendances, plateformes, séries à l'antenne, films à
// l'affiche, bientôt en salles, mieux notés, animation (TMDB).
// Maquette HD · Accueil.
import 'package:flutter/material.dart';

import '../api/client_api.dart';
import '../widgets/squelette.dart';
import '../util/rafraichissement.dart';
import '../util/snack.dart';
import '../modeles/modeles.dart';
import '../theme.dart';
import '../widgets/fond_glace.dart';
import '../util/marges.dart';
import '../widgets/affiche_tmdb.dart';
import '../widgets/exploration.dart';
import '../widgets/notifications.dart';
import '../widgets/rangee_resultats.dart';
import 'ecran_activite.dart';
import 'ecran_fiche_serie.dart';
import 'ecran_liste_resultats.dart';

class EcranAccueil extends StatefulWidget {
  /// Onglet à l'écran ? La coquille les construit tous, n'en montre qu'un.
  final bool actif;
  const EcranAccueil({super.key, this.actif = false});

  @override
  State<EcranAccueil> createState() => _EcranAccueilState();
}

class _EcranAccueilState extends State<EcranAccueil> with RafraichitSiPerime {
  @override
  bool get visible => widget.actif;

  @override
  void rafraichir() => _rafraichir();

  @override
  void didUpdateWidget(EcranAccueil ancien) {
    super.didUpdateWidget(ancien);
    // l'onglet vient de revenir au premier plan
    if (widget.actif && !ancien.actif) rafraichirSiNecessaire();
  }

  late Future<List<AccueilEntree>> _entrees;
  late Future<List<ResultatRecherche>> _tendances;
  late Future<List<ResultatRecherche>> _seriesALAntenne;
  late Future<List<ResultatRecherche>> _filmsALAffiche;
  late Future<List<ResultatRecherche>> _bientot;
  late Future<List<ResultatRecherche>> _mieuxNotes;
  late Future<List<ResultatRecherche>> _animation;
  // suggestions perso : rechargées avec « ce soir » (elles dépendent de ce
  // qu'on suit), sans repasser par l'état de chargement
  late Future<List<ResultatRecherche>> _pourToi;

  // Saisons par série (référence TMDB) — un seul appel /saisons par série.
  // On garde la liste entière, pas seulement la progression qu'on en tire :
  // elle porte l'état vu de chaque épisode, donc de quoi calculer le prochain
  // localement et se passer d'un aller-retour à chaque épisode coché.
  final _saisons = <int, List<SaisonAvecEpisodes>>{};
  final _enCours = <int>{};

  // Prochain épisode recalculé sur place après un cochage. null = série
  // terminée, sa carte disparaît.
  final _prochainLocal = <int, ProchainEpisode?>{};

  // Épisodes qu'on vient de marquer vus. La carte reste en place, cochée :
  // la retirer la faisait disparaître puis revenir avec l'épisode suivant, un
  // clignotement que rien ne justifie. Vidé quand la liste revient rechargée.
  final _marques = <int>{};

  @override
  void initState() {
    super.initState();
    _entrees = _charger();
    _pourToi = _chargerResultats('/search/pour-toi');
    _chargerDecouverte();
  }

  Future<List<AccueilEntree>> _charger() async {
    final donnees = await api.get('/accueil') as List;
    return [
      for (final e in donnees)
        AccueilEntree.depuisJson(e as Map<String, dynamic>),
    ];
  }

  Future<List<ResultatRecherche>> _chargerResultats(
    String chemin, [
    Map<String, String>? params,
  ]) async {
    final donnees = await api.get(chemin, params: params) as List;
    return [
      for (final r in donnees)
        ResultatRecherche.depuisJson(r as Map<String, dynamic>),
    ];
  }

  void _chargerDecouverte() {
    _tendances = _chargerResultats('/search/tendances');
    _seriesALAntenne = _chargerResultats('/search/nouveautes', {
      'type': 'serie',
    });
    _filmsALAffiche = _chargerResultats('/search/nouveautes', {'type': 'film'});
    _bientot = _chargerResultats('/search/bientot');
    _mieuxNotes = _chargerResultats('/search/mieux-notes');
    _animation = _chargerResultats('/search/genre', {'genre': 'animation'});
  }

  /// Recharge sans blanchir l'écran : on attend la nouvelle liste avant de
  /// la poser. Remplacer le Future d'abord ramenait le FutureBuilder à l'état
  /// « en attente », donc le squelette — d'où la série qui disparaissait, la
  /// page qui se rechargeait, puis la série qui revenait.
  /// [avecDecouverte] : les carrousels de tendances ne bougent qu'une fois par
  /// semaine et n'ont aucun rapport avec un épisode coché. Les relancer les
  /// renvoyait en chargement à chaque tic, ce qui donnait l'impression que
  /// toute la page se rechargeait. Seul le tiré-pour-rafraîchir les redemande.
  Future<void> _rafraichir({bool avecDecouverte = false}) async {
    _rafraichirPourToi();
    final futur = _charger();
    List<AccueilEntree>? nouvelles;
    try {
      nouvelles = await futur;
    } on ExceptionApi {
      // laisse voir l'erreur
      if (mounted) {
        setState(() {
          _entrees = futur;
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _entrees = Future.value(nouvelles);
      if (avecDecouverte) _chargerDecouverte();
      // la liste rechargée fait autorité : elle porte déjà l'épisode suivant
      _marques.clear();
    });
    // le rechargement vient d'avoir lieu : sans ça, la révision le relancerait
    marquerAJour();
  }

  /// Nouvelles suggestions, posées une fois arrivées : un titre qu'on vient
  /// de suivre en sort, sans que la rangée repasse par le chargement. Un
  /// échec garde les anciennes.
  Future<void> _rafraichirPourToi() async {
    try {
      final suggestions = await _chargerResultats('/search/pour-toi');
      if (mounted) {
        setState(() {
          _pourToi = Future.value(suggestions);
        });
      }
    } on ExceptionApi {
      // hors ligne : les suggestions affichées restent valables
    }
  }

  /// L'entrée telle qu'elle doit s'afficher : avec le prochain épisode
  /// recalculé localement s'il y en a un, ou null si la série n'a plus rien
  /// à proposer ce soir.
  AccueilEntree? _avecProchainLocal(AccueilEntree entree) {
    final ref = entree.serie.referenceTmdb;
    if (!_prochainLocal.containsKey(ref)) return entree;
    final prochain = _prochainLocal[ref];
    return prochain == null
        ? null
        : AccueilEntree(serie: entree.serie, episode: prochain);
  }

  /// Progression connue, ou null tant que les saisons ne sont pas arrivées.
  ///
  /// Une valeur, pas un Future : un FutureBuilder repart en attente dès qu'on
  /// lui passe une nouvelle instance, et affiche alors zéro — la barre se
  /// vidait sous les yeux à chaque épisode coché.
  ({int vus, int total})? _progression(AccueilEntree entree) {
    final ref = entree.serie.referenceTmdb;
    final saisons = _saisons[ref];
    if (saisons != null) return progressionSerie(saisons);
    if (_enCours.add(ref)) _chargerSaisons(ref);
    return null;
  }

  Future<void> _chargerSaisons(int referenceTmdb) async {
    try {
      final donnees = await api.get('/series/$referenceTmdb/saisons') as List;
      final saisons = [
        for (final s in donnees)
          SaisonAvecEpisodes.depuisJson(s as Map<String, dynamic>),
      ];
      if (mounted) setState(() => _saisons[referenceTmdb] = saisons);
    } on ExceptionApi {
      // la barre reste vide : une progression manquante ne vaut pas une erreur
    } finally {
      _enCours.remove(referenceTmdb);
    }
  }

  /// Applique le cochage sur le cache local : l'épisode passe vu, et le
  /// prochain est recalculé sur place. Renvoie faux si les saisons ne sont pas
  /// encore chargées — il faudra alors s'en remettre au serveur.
  bool _appliquerLocalement(AccueilEntree entree, int idEpisode, bool vu) {
    final saisons = _saisons[entree.serie.referenceTmdb];
    if (saisons == null) return false;
    for (final saison in saisons) {
      for (final episode in saison.episodes) {
        if (episode.idEpisode == idEpisode) {
          episode.vu = vu;
          _prochainLocal[entree.serie.referenceTmdb] = prochainNonVu(saisons);
          return true;
        }
      }
    }
    return false;
  }

  /// Marque l'épisode vu. Barre et carte avancent sur-le-champ, l'appel part
  /// derrière, et l'écran ne se recharge qu'en cas de refus du serveur.
  ///
  /// Les saisons déjà en cache portent l'état vu de chaque épisode : le
  /// prochain se calcule donc localement, sans le moindre aller-retour. C'est
  /// ce qui manquait — je croyais devoir demander au serveur quel épisode
  /// afficher ensuite, d'où un rechargement à chaque tic.
  Future<void> _marquerVu(AccueilEntree entree) async {
    final idEpisode = entree.episode.idEpisode;
    final localement = _appliquerLocalement(entree, idEpisode, true);
    setState(() {
      if (!localement) _marques.add(idEpisode); // repli : on coche la carte
    });
    afficherAnnulable(
      ScaffoldMessenger.of(context),
      texte: '${entree.serie.titre} ${entree.episode.code} marqué vu',
      libelleAction: 'Annuler',
      surAction: () => _annulerVu(entree),
    );

    // l'affichage est déjà juste : inutile que la révision le refasse
    if (localement) ignorerProchaineEcriture();
    try {
      await api.post('/episodes/$idEpisode/vu');
    } on ExceptionApi catch (e) {
      if (!mounted) return;
      // le serveur a refusé : on remet l'écran dans l'état d'avant
      setState(() {
        _appliquerLocalement(entree, idEpisode, false);
        _marques.remove(idEpisode);
      });
      _message(e.message, remplace: true);
    }
  }

  /// Défait le marquage sur simple pression de « Annuler ».
  Future<void> _annulerVu(AccueilEntree entree) async {
    final idEpisode = entree.episode.idEpisode;
    final localement = _appliquerLocalement(entree, idEpisode, false);
    if (mounted) setState(() => _marques.remove(idEpisode));
    if (localement) ignorerProchaineEcriture();
    try {
      await api.delete('/episodes/$idEpisode/vu');
      _message('${entree.episode.code} décoché');
    } on ExceptionApi catch (e) {
      if (mounted) {
        setState(() => _appliquerLocalement(entree, idEpisode, true));
      }
      _message(e.message);
    }
  }

  /// [remplace] : vide la file d'attente avant d'afficher. Un refus du serveur
  /// arrivait sinon quatre secondes après la confirmation « marqué vu », qui
  /// occupait encore l'écran — on lisait une confirmation, puis son démenti.
  void _message(String texte, {bool remplace = false}) {
    if (!mounted) return;
    final messager = ScaffoldMessenger.of(context);
    if (remplace) messager.clearSnackBars();
    messager.showSnackBar(SnackBar(content: Text(texte)));
  }

  String _salutation() {
    final heure = DateTime.now().hour;
    return heure >= 18 || heure < 5 ? 'Bonsoir' : 'Bonjour';
  }

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    // le bas reste libre : la liste défile sous la barre d'onglets flottante
    return LumiereAttendue(
      source: _entrees,
      affiche: afficheEnCours,
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          // geste explicite : c'est le seul cas où les tendances se redemandent
          onRefresh: () => _rafraichir(avecDecouverte: true),
          child: FutureBuilder(
            future: _entrees,
            builder: (context, instantane) {
              if (instantane.connectionState == ConnectionState.waiting) {
                return const AvecMentionReveil(child: SqueletteListe());
              }
              if (instantane.hasError) {
                return _MessageCentre(
                  icone: Icons.cloud_off,
                  texte: instantane.error is ExceptionApi
                      ? '${instantane.error}'
                      : 'Ça n’a pas marché.',
                  surReessayer: _rafraichir,
                );
              }
              // Le prochain épisode recalculé sur place prime sur celui que le
              // serveur avait envoyé ; une série dont tout le diffusé est vu
              // quitte la liste, exactement comme le ferait l'API.
              final entrees = [
                for (final e in instantane.data ?? <AccueilEntree>[])
                  ?_avecProchainLocal(e),
              ];
              return ListView(
                padding: sousLaBarre(
                    context, const EdgeInsets.fromLTRB(24, 16, 24, 24)),
                children: [
                  Row(
                    children: [
                      Text(_salutation(), style: typo.bodySmall),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(
                          Icons.dynamic_feed_outlined,
                          color: CouleursSW.texteSecondaire,
                        ),
                        tooltip: 'Activité de tes abonnements',
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const EcranActivite(),
                          ),
                        ),
                      ),
                      const ClocheNotifications(),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const PucesGenres(),
                  const SizedBox(height: 20),
                  Text('À regarder ce soir', style: typo.headlineMedium),
                  const SizedBox(height: 16),
                  if (entrees.isEmpty)
                    const _CarteVide(
                      texte:
                          'Rien à regarder pour l’instant.\nJette un œil aux tendances juste en dessous.',
                    )
                  else
                    for (final entree in entrees) ...[
                      _CarteEpisode(
                        entree: entree,
                        progression: _progression(entree),
                        vu: _marques.contains(entree.episode.idEpisode),
                        surVu: () => _marquerVu(entree),
                        surOuvrir: () => _ouvrirSerie(entree),
                      ),
                      const SizedBox(height: 12),
                    ],
                  // Suggestions perso. « Reprendre une série » répétait ici
                  // les séries de « ce soir » ; la rangée se cache si rien ne
                  // ressort (compte neuf, panne).
                  FutureBuilder<List<ResultatRecherche>>(
                    future: _pourToi,
                    builder: (context, instantane) {
                      final suggestions = instantane.data ?? const [];
                      if (suggestions.isEmpty) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _EnteteSection(
                              titre: 'Tu pourrais aimer',
                              sousTitre:
                                  'Selon ce que tu regardes',
                              surVoirTout: () =>
                                  _voirListe('Tu pourrais aimer', suggestions),
                            ),
                            const SizedBox(height: 14),
                            RangeeResultats(
                              resultats: suggestions,
                              surOuvrir: _ouvrirResultat,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  // ---- Bloc découverte ----
                  const SizedBox(height: 28),
                  FutureBuilder(
                    future: _tendances,
                    builder: (context, tendancesInstantane) {
                      final tendances = tendancesInstantane.data ?? [];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _EnteteSection(
                            titre: 'Tendances cette semaine',
                            surVoirTout: tendances.isEmpty
                                ? null
                                : () => ouvrirListe(
                                    context,
                                    'Tendances cette semaine',
                                    '/search/tendances',
                                  ),
                          ),
                          const SizedBox(height: 14),
                          if (tendancesInstantane.connectionState ==
                              ConnectionState.waiting)
                            const SizedBox(
                              height: 120,
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else if (tendances.isEmpty)
                            Text(
                              'Les tendances n’ont pas chargé.',
                              style: typo.bodySmall,
                              textAlign: TextAlign.center,
                            )
                          else ...[
                            // la tendance n°1 en pleine largeur, le reste en rangée
                            _CarteHero(
                              resultat: tendances.first,
                              surOuvrir: () => _ouvrirResultat(tendances.first),
                            ),
                            const SizedBox(height: 14),
                            RangeeResultats(
                              resultats: tendances.skip(1).toList(),
                              surOuvrir: _ouvrirResultat,
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  RangeePlateformes(
                    surOuvrir: _ouvrirResultat,
                    entete: (titre, sousTitre, surVoirTout) => _EnteteSection(
                      titre: titre,
                      sousTitre: sousTitre,
                      surVoirTout: surVoirTout,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _EnteteSection(
                    titre: 'Séries à l’antenne',
                    sousTitre: 'Nouveaux épisodes cette semaine',
                    surVoirTout: () => ouvrirListe(
                      context,
                      'Séries à l’antenne',
                      '/search/nouveautes',
                      {'type': 'serie'},
                    ),
                  ),
                  const SizedBox(height: 14),
                  CarrouselResultats(
                    resultats: _seriesALAntenne,
                    surOuvrir: _ouvrirResultat,
                  ),
                  const SizedBox(height: 24),
                  _EnteteSection(
                    titre: 'Films à l’affiche',
                    surVoirTout: () => ouvrirListe(
                      context,
                      'Films à l’affiche',
                      '/search/nouveautes',
                      {'type': 'film'},
                    ),
                  ),
                  const SizedBox(height: 14),
                  CarrouselResultats(
                    resultats: _filmsALAffiche,
                    surOuvrir: _ouvrirResultat,
                  ),
                  const SizedBox(height: 24),
                  _EnteteSection(
                    titre: 'Bientôt en salles',
                    surVoirTout: () => ouvrirListe(
                      context,
                      'Bientôt en salles',
                      '/search/bientot',
                    ),
                  ),
                  const SizedBox(height: 14),
                  CarrouselResultats(
                    resultats: _bientot,
                    surOuvrir: _ouvrirResultat,
                  ),
                  const SizedBox(height: 24),
                  _EnteteSection(
                    titre: 'Les mieux notés',
                    surVoirTout: () => ouvrirListe(
                      context,
                      'Les mieux notés',
                      '/search/mieux-notes',
                    ),
                  ),
                  const SizedBox(height: 14),
                  CarrouselResultats(
                    resultats: _mieuxNotes,
                    surOuvrir: _ouvrirResultat,
                  ),
                  const SizedBox(height: 24),
                  _EnteteSection(
                    titre: 'Animation et animés',
                    surVoirTout: () => ouvrirListe(
                      context,
                      'Animation et animés',
                      '/search/genre',
                      {'genre': 'animation'},
                    ),
                  ),
                  const SizedBox(height: 14),
                  CarrouselResultats(
                    resultats: _animation,
                    surOuvrir: _ouvrirResultat,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  void _ouvrirSerie(AccueilEntree entree) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) =>
                EcranFicheSerie(referenceTmdb: entree.serie.referenceTmdb),
          ),
        )
        .then((_) => _rafraichir());
  }

  void _ouvrirResultat(ResultatRecherche resultat) {
    ouvrirFiche(context, resultat).then((_) => _rafraichir());
  }

  void _voirListe(String titre, List<ResultatRecherche> resultats) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EcranListeResultats(
          titre: titre,
          resultats: Future.value(resultats),
        ),
      ),
    );
  }
}

/// En-tête de section : barre accent, titre, sous-titre, « Voir tout ».
class _EnteteSection extends StatelessWidget {
  final String titre;
  final String? sousTitre;
  final VoidCallback? surVoirTout;

  const _EnteteSection({
    required this.titre,
    this.sousTitre,
    this.surVoirTout,
  });

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titre, style: typo.titleLarge),
              if (sousTitre case final texte?) ...[
                const SizedBox(height: 2),
                Text(texte, style: typo.bodySmall),
              ],
            ],
          ),
        ),
        if (surVoirTout != null)
          TextButton(onPressed: surVoirTout, child: const Text('Voir tout')),
      ],
    );
  }
}

/// Grande carte 16:9 sur l'image de fond TMDB — la tendance n°1.
class _CarteHero extends StatelessWidget {
  final ResultatRecherche resultat;
  final VoidCallback surOuvrir;

  const _CarteHero({required this.resultat, required this.surOuvrir});

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return GestureDetector(
      onTap: surOuvrir,
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            LayoutBuilder(
              builder: (_, contraintes) => AfficheTmdb(
                chemin: resultat.imageDeFond ?? resultat.affiche,
                largeur: contraintes.maxWidth,
                hauteur: contraintes.maxHeight,
                rayon: 16,
                largeurTmdb: 780,
              ),
            ),
            // dégradé de lisibilité vers le bas de la carte
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [.4, 1],
                  colors: [
                    Colors.transparent,
                    CouleursSW.fond.withValues(alpha: .92),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _Pastille(
                        texte: resultat.type == 'serie' ? 'SÉRIE' : 'FILM',
                        couleur: CouleursSW.texte,
                      ),
                      if (resultat.noteMoyenne != null) ...[
                        const SizedBox(width: 8),
                        _Pastille(
                          texte:
                              '★ ${resultat.noteMoyenne!.toStringAsFixed(1)}',
                          couleur: CouleursSW.etoile,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    resultat.titre,
                    style: typo.titleLarge,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Petit badge arrondi (type, note…) — même style que « NOUVEAU ».
class _Pastille extends StatelessWidget {
  final String texte;
  final Color couleur;
  const _Pastille({required this.texte, required this.couleur});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: couleur.withValues(alpha: .22),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        texte,
        style: TextStyle(
          color: couleur,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: .8,
        ),
      ),
    );
  }
}

class _CarteEpisode extends StatelessWidget {
  final AccueilEntree entree;

  /// null tant que la progression n'est pas connue.
  final ({int vus, int total})? progression;
  final VoidCallback surVu;
  final VoidCallback surOuvrir;

  /// Épisode validé, en attente de la liste rechargée : la carte reste en
  /// place, cochée, plutôt que de disparaître puis revenir.
  final bool vu;

  const _CarteEpisode({
    required this.entree,
    required this.progression,
    required this.vu,
    required this.surVu,
    required this.surOuvrir,
  });

  bool get _nouveau {
    final diffusion = entree.episode.dateDiffusion;
    return diffusion != null &&
        entree.episode.dejaDiffuse &&
        DateTime.now().difference(diffusion).inDays <= 7;
  }

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    final episode = entree.episode;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: surOuvrir,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              AfficheTmdb(
                chemin: episode.vignette ?? entree.serie.affiche,
                largeur: 88,
                hauteur: 56,
                largeurTmdb: 300,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            entree.serie.titre,
                            style: typo.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (_nouveau) ...[
                          const SizedBox(width: 8),
                          const _Pastille(
                            texte: 'NOUVEAU',
                            couleur: CouleursSW.texte,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      episode.titre == null
                          ? episode.code
                          : '${episode.code} · ${episode.titre}',
                      style: typo.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    _BarreProgression(progression: progression),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _BoutonVu(surVu: vu ? null : surVu, vu: vu),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarreProgression extends StatelessWidget {
  final ({int vus, int total})? progression;
  const _BarreProgression({required this.progression});

  @override
  Widget build(BuildContext context) {
    final p = progression;
    final valeur = p == null || p.total == 0 ? 0.0 : p.vus / p.total;
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      // animée : cocher un épisode fait glisser la barre au lieu de sauter
      child: TweenAnimationBuilder<double>(
        // begin ne sert qu'au tout premier rendu ; ensuite l'animation part
        // de la valeur courante vers le nouveau `end`.
        tween: Tween<double>(begin: 0, end: valeur),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
        builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 6),
      ),
    );
  }
}

class _BoutonVu extends StatelessWidget {
  final VoidCallback? surVu;
  final bool vu;
  const _BoutonVu({required this.surVu, required this.vu});

  @override
  Widget build(BuildContext context) {
    // validé : pastille pleine, coche blanche. Le retour est immédiat, sans
    // faire disparaître la carte — la liste rechargée y posera l'épisode suivant.
    return Material(
      color: vu ? CouleursSW.accent : CouleursSW.glace,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: surVu,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(
            vu ? Icons.check_rounded : Icons.check,
            color: CouleursSW.texte,
            size: 20,
          ),
        ),
      ),
    );
  }
}

class _CarteVide extends StatelessWidget {
  final String texte;
  const _CarteVide({required this.texte});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          texte,
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _MessageCentre extends StatelessWidget {
  final IconData icone;
  final String texte;
  final Future<void> Function()? surReessayer;

  const _MessageCentre({
    required this.icone,
    required this.texte,
    this.surReessayer,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      // ListView pour rester compatible avec RefreshIndicator
      padding: sousLaBarre(context, const EdgeInsets.all(24)),
      children: [
        const SizedBox(height: 120),
        Icon(icone, size: 48, color: CouleursSW.texteSecondaire),
        const SizedBox(height: 16),
        Text(
          texte,
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
        if (surReessayer != null) ...[
          const SizedBox(height: 16),
          Center(
            child: TextButton(
              onPressed: () => surReessayer!(),
              child: const Text('Réessayer'),
            ),
          ),
        ],
      ],
    );
  }
}
