// Statistiques : temps, activité, régularité et goûts, filtrés par période et
// par type de titre. Tout vient d'un seul appel, GET /stats/detail.
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../api/client_api.dart';
import '../modeles/modeles.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/marges.dart';
import '../util/rafraichissement.dart';
import '../widgets/affiche_tmdb.dart';
import '../widgets/graphiques_stats.dart';
import '../widgets/squelette.dart';
import '../widgets/verre.dart';
import 'ecran_fiche_film.dart';
import 'ecran_fiche_serie.dart';
import 'ecran_liste_resultats.dart';

/// (valeur de l'API, libellé du filtre, « sur… », « que… » pour comparer)
const _periodes = [
  ('7j', '7 jours', 'ces 7 derniers jours', 'les 7 jours d’avant'),
  ('30j', '30 jours', 'ces 30 derniers jours', 'les 30 jours d’avant'),
  ('12m', '12 mois', 'ces 12 derniers mois', 'l’année d’avant'),
  ('tout', 'Tout', 'depuis le début', ''),
];
const _types = [('tout', 'Tout'), ('serie', 'Séries'), ('film', 'Films')];

class EcranStats extends StatefulWidget {
  final bool actif;
  const EcranStats({super.key, this.actif = false});

  @override
  State<EcranStats> createState() => _EcranStatsState();
}

class _EcranStatsState extends State<EcranStats> with RafraichitSiPerime {
  int _periode = 1;
  int _type = 0;

  /// Filtres déjà vus : y revenir est immédiat. Vidé dès qu'un visionnage ou
  /// une note change les chiffres.
  final _pages = <(int, int), StatsDetail>{};
  StatsDetail? _stats;
  String? _erreur;
  bool _chargement = false;

  /// Numéro de la dernière demande : la réponse d'un filtre qu'on a déjà
  /// quitté ne doit pas remplacer celle du filtre affiché.
  int _demande = 0;

  @override
  bool get visible => widget.actif;

  @override
  void rafraichir() {
    _pages.clear();
    _charger();
  }

  @override
  void didUpdateWidget(EcranStats ancien) {
    super.didUpdateWidget(ancien);
    if (widget.actif && !ancien.actif) rafraichirSiNecessaire();
  }

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final cle = (_periode, _type);
    final demande = ++_demande;
    final connue = _pages[cle];
    setState(() {
      _erreur = null;
      _chargement = connue == null;
      if (connue != null) _stats = connue;
    });
    if (connue != null) return;

    StatsDetail? stats;
    String? erreur;
    try {
      stats = StatsDetail.depuisJson(
        await api.get(
              '/stats/detail',
              params: {
                'periode': _periodes[cle.$1].$1,
                'type': _types[cle.$2].$1,
              },
            )
            as Map<String, dynamic>,
      );
    } catch (e) {
      erreur = e is ExceptionApi ? e.message : 'Ça n’a pas marché.';
    }
    if (!mounted || demande != _demande) return;
    setState(() {
      _chargement = false;
      _erreur = erreur;
      if (stats != null) _stats = _pages[cle] = stats;
    });
  }

  Future<void> _tirerPourRafraichir() {
    _pages.clear();
    return _charger();
  }

  void _filtrer({int? periode, int? type}) {
    if ((periode ?? _periode) == _periode && (type ?? _type) == _type) return;
    _periode = periode ?? _periode;
    _type = type ?? _type;
    _charger();
  }

  void _ouvrir(TitreRegarde t) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => t.type == 'film'
          ? EcranFicheFilm(referenceTmdb: t.referenceTmdb)
          : EcranFicheSerie(referenceTmdb: t.referenceTmdb),
    ),
  );

  /// Les titres derrière un genre ou un acteur, avec les filtres affichés.
  void _ouvrirTitres(String titre, String filtre, int id) {
    final params = {
      'periode': _periodes[_periode].$1,
      'type': _types[_type].$1,
      filtre: '$id',
    };
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EcranListeResultats.paginee(
          titre: titre,
          // une seule page ; la forme paginée sait relancer après un échec
          chargerPage: (page) async => page > 1
              ? const []
              : [
                  for (final t
                      in await api.get('/stats/titres', params: params) as List)
                    ResultatRecherche.depuisJson(t as Map<String, dynamic>),
                ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    final stats = _stats;
    return SafeArea(
      bottom: false, // la liste défile sous la barre d'onglets flottante
      child: RefreshIndicator(
        onRefresh: _tirerPourRafraichir,
        child: ListView(
          // peu de contenu ne doit pas empêcher de tirer pour rafraîchir
          physics: const AlwaysScrollableScrollPhysics(),
          padding: sousLaBarre(
            context,
            const EdgeInsets.fromLTRB(24, 24, 24, 24),
          ),
          children: [
            Text('Mes stats', style: typo.headlineMedium),
            const SizedBox(height: 16),
            SelecteurVerre(
              libelles: [for (final p in _periodes) p.$2],
              choisi: _periode,
              surChoix: (i) => _filtrer(periode: i),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final (i, t) in _types.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(t.$2),
                    labelStyle: typo.bodySmall?.copyWith(
                      color: i == _type ? Colors.white : CouleursSW.texte,
                      fontWeight: FontWeight.w600,
                    ),
                    selected: i == _type,
                    showCheckmark: false,
                    backgroundColor: CouleursSW.surface,
                    selectedColor: CouleursSW.accent,
                    side: BorderSide.none,
                    shape: const StadiumBorder(),
                    onSelected: (_) => _filtrer(type: i),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 20),
            if (_erreur case final erreur?)
              _Erreur(message: erreur, surReessayer: _charger)
            else if (stats == null)
              const AvecMentionReveil(child: _Ossature())
            else
              // au changement de filtre, l'ancien contenu reste en place,
              // estompé : pas d'écran qui saute à chaque appui
              AnimatedOpacity(
                duration: const Duration(milliseconds: 150),
                opacity: _chargement ? .4 : 1,
                child: IgnorePointer(
                  ignoring: _chargement,
                  child: _Contenu(
                    stats: stats,
                    periode: _periode,
                    type: _types[_type].$1,
                    surOuvrir: _ouvrir,
                    surFiltre: _ouvrirTitres,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Contenu extends StatelessWidget {
  final StatsDetail stats;
  final int periode;
  final String type;
  final ValueChanged<TitreRegarde> surOuvrir;
  final void Function(String titre, String filtre, int id) surFiltre;
  const _Contenu({
    required this.stats,
    required this.periode,
    required this.type,
    required this.surOuvrir,
    required this.surFiltre,
  });

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    final s = stats;
    final commencees = BarreStatuts.parts.fold(
      0,
      (n, p) => n + (s.statuts[p.$1] ?? 0),
    );
    final totalNotes = s.notes.fold(0, (n, v) => n + v);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Resume(stats: s, periode: periode, type: type),
        if (s.activite.any((b) => b.visionnages > 0))
          _Bloc(
            titre: 'Activité',
            sousTitre: switch (s.unite) {
              'jour' => 'Par jour',
              'mois' => 'Par mois',
              _ => 'Par an',
            },
            pied: s.jourPrefere == null || periode == 0
                ? null
                : 'Tu regardes surtout le ${nomJour(s.jourPrefere!)}.',
            enfant: GraphiqueActivite(barres: s.activite, unite: s.unite),
          ),
        if (s.meilleurJour case final meilleur?)
          _Bloc(
            titre: 'Régularité',
            sousTitre: 'Depuis le début',
            enfant: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Chiffre(
                      valeur: '${s.joursConsecutifs}',
                      libelle: s.joursConsecutifs > 1
                          ? 'jours d’affilée'
                          : 'jour d’affilée',
                    ),
                    _Chiffre(
                      valeur: '${s.recordConsecutifs}',
                      libelle: 'ton record',
                    ),
                    _Chiffre(
                      valeur: formatDuree(meilleur.minutes),
                      libelle:
                          'le ${formatDateCourte(meilleur.jour)}, '
                          'ta plus grosse journée',
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text('Les 6 derniers mois', style: typo.labelSmall),
                const SizedBox(height: 8),
                CalendrierActivite(jours: s.calendrier),
              ],
            ),
          ),
        if (s.titres.isNotEmpty) ...[
          const _TitreSection('Les plus regardés'),
          _Rangee(
            enfants: [
              for (final t in s.titres)
                _CarteTitre(titre: t, surTape: () => surOuvrir(t)),
            ],
          ),
        ],
        if (s.genres.isNotEmpty)
          _Bloc(
            titre: 'Genres préférés',
            sousTitre: 'Un titre compte dans tous ses genres',
            enfant: Column(
              children: [
                for (final (i, g) in s.genres.indexed) ...[
                  if (i > 0) const SizedBox(height: 14),
                  _LigneGenre(
                    genre: g,
                    surTape: () => surFiltre(g.libelle, 'id_genre', g.idGenre),
                  ),
                ],
              ],
            ),
          ),
        if (s.acteurs.isNotEmpty) ...[
          const _TitreSection('Les acteurs que tu vois le plus'),
          _Rangee(
            enfants: [
              for (final a in s.acteurs)
                _CarteActeur(
                  acteur: a,
                  surTape: () => surFiltre(a.nom, 'id_acteur', a.idActeur),
                ),
            ],
          ),
        ],
        if (totalNotes > 0)
          _Bloc(
            titre: 'Tes notes',
            sousTitre:
                '$totalNotes note${totalNotes > 1 ? 's' : ''} · '
                '★ ${formatDecimal(s.noteMoyenne!)} en moyenne',
            pied: _severite(s.ecartTmdb),
            enfant: GraphiqueNotes(repartition: s.notes),
          ),
        if (commencees > 0)
          _Bloc(
            titre: 'Où en sont tes séries',
            sousTitre:
                '${s.statuts['terminee'] ?? 0} terminée'
                '${(s.statuts['terminee'] ?? 0) > 1 ? 's' : ''} sur $commencees '
                'commencée${commencees > 1 ? 's' : ''}',
            enfant: BarreStatuts(statuts: s.statuts),
          ),
        if (s.titres.isEmpty && totalNotes == 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              periode == _periodes.length - 1
                  ? 'Rien pour l’instant. Coche un épisode ou un film et ça '
                        'se remplira.'
                  : 'Tu n’as rien regardé ${_periodes[periode].$3}.',
              style: typo.bodySmall,
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }

  static String? _severite(double? ecart) {
    if (ecart == null) return null;
    final points =
        '${formatDecimal(ecart.abs())} point'
        '${ecart.abs() >= 2 ? 's' : ''}';
    if (ecart.abs() < .3) return 'Tu notes pareil que la moyenne TMDB.';
    return ecart < 0
        ? 'Tu notes dur : $points sous la moyenne TMDB.'
        : 'Tu notes large : $points au-dessus de la moyenne TMDB.';
  }
}

/// Le temps passé, en grand, comparé à la période d'avant.
class _Resume extends StatelessWidget {
  final StatsDetail stats;
  final int periode;
  final String type;
  const _Resume({
    required this.stats,
    required this.periode,
    required this.type,
  });

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    final s = stats;
    final ecart = s.minutesPrecedentes == null || s.minutesPrecedentes == 0
        ? null
        : s.minutes - s.minutesPrecedentes!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Devant l’écran ${_periodes[periode].$3}',
              style: typo.bodySmall,
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatDureeLongue(s.minutes),
                style: typo.headlineMedium?.copyWith(fontSize: 44, height: 1.2),
              ),
            ),
            if (ecart != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    ecart == 0
                        ? Icons.drag_handle_rounded
                        : ecart > 0
                        ? Icons.arrow_upward_rounded
                        : Icons.arrow_downward_rounded,
                    size: 15,
                    color: CouleursSW.accentSecondaire,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      ecart == 0
                          ? 'Autant que ${_periodes[periode].$4}'
                          : '${formatDureeLongue(ecart.abs())} de '
                                '${ecart > 0 ? 'plus' : 'moins'} que '
                                '${_periodes[periode].$4}',
                      style: typo.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (type != 'film') ...[
                  _Chiffre(
                    valeur: '${s.episodes}',
                    libelle: s.episodes > 1 ? 'épisodes' : 'épisode',
                  ),
                  _Chiffre(
                    valeur: '${s.series}',
                    libelle: s.series > 1 ? 'séries' : 'série',
                  ),
                ],
                if (type != 'serie')
                  _Chiffre(
                    valeur: '${s.films}',
                    libelle: s.films > 1 ? 'films' : 'film',
                  ),
              ],
            ),
            if (s.episodesRattrapes > 0) ...[
              const SizedBox(height: 14),
              Text(
                s.minutesPrecedentes == null
                    ? 'Dont ${s.episodesRattrapes} épisodes cochés d’un coup, '
                          'absents du graphique.'
                    : 'Sans compter ${s.episodesRattrapes} épisodes cochés '
                          'd’un coup.',
                style: typo.labelSmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Chiffre extends StatelessWidget {
  final String valeur;
  final String libelle;
  const _Chiffre({required this.valeur, required this.libelle});

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(valeur, style: typo.titleLarge),
            ),
            const SizedBox(height: 2),
            Text(libelle, style: typo.labelSmall),
          ],
        ),
      ),
    );
  }
}

class _TitreSection extends StatelessWidget {
  final String titre;
  const _TitreSection(this.titre);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 12),
    child: Text(titre, style: Theme.of(context).textTheme.titleMedium),
  );
}

/// Une dizaine d'éléments au plus, à la hauteur du plus grand : une hauteur
/// fixe déborderait chez qui agrandit le texte dans les réglages d'iOS.
class _Rangee extends StatelessWidget {
  final List<Widget> enfants;
  const _Rangee({required this.enfants});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    clipBehavior: Clip.none,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, enfant) in enfants.indexed) ...[
          if (i > 0) const SizedBox(width: 12),
          enfant,
        ],
      ],
    ),
  );
}

/// Carte d'un graphique : titre, légende, contenu, et parfois une conclusion.
class _Bloc extends StatelessWidget {
  final String titre;
  final String sousTitre;
  final String? pied;
  final Widget enfant;
  const _Bloc({
    required this.titre,
    required this.sousTitre,
    required this.enfant,
    this.pied,
  });

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(titre, style: typo.titleMedium),
              const SizedBox(height: 2),
              Text(sousTitre, style: typo.labelSmall),
              const SizedBox(height: 16),
              enfant,
              if (pied case final pied?) ...[
                const SizedBox(height: 14),
                Text(
                  pied,
                  style: typo.bodySmall?.copyWith(color: CouleursSW.texte),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CarteTitre extends StatelessWidget {
  final TitreRegarde titre;
  final VoidCallback surTape;
  const _CarteTitre({required this.titre, required this.surTape});

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return GestureDetector(
      onTap: surTape,
      child: SizedBox(
        width: 108,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AfficheTmdb(chemin: titre.affiche, largeur: 108, hauteur: 162),
            const SizedBox(height: 6),
            Text(
              titre.titre,
              style: typo.bodySmall?.copyWith(color: CouleursSW.texte),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(formatDureeLongue(titre.minutes), style: typo.labelSmall),
          ],
        ),
      ),
    );
  }
}

class _LigneGenre extends StatelessWidget {
  final GenreRegarde genre;
  final VoidCallback surTape;
  const _LigneGenre({required this.genre, required this.surTape});

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    final contenu = Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                genre.libelle,
                style: typo.bodySmall?.copyWith(color: CouleursSW.texte),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 12),
            Text('${genre.part} %', style: typo.bodySmall),
            const Icon(
              Icons.chevron_right,
              size: 18,
              color: CouleursSW.texteSecondaire,
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: genre.part / 100,
            minHeight: 6,
            color: CouleursSW.accent,
            backgroundColor: CouleursStats.vide,
          ),
        ),
      ],
    );
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: surTape,
        child: contenu,
      ),
    );
  }
}

class _CarteActeur extends StatelessWidget {
  final ActeurRegarde acteur;
  final VoidCallback surTape;
  const _CarteActeur({required this.acteur, required this.surTape});

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    final url = urlImageTmdb(acteur.photo, largeur: 185);
    final contenu = SizedBox(
      width: 84,
      child: Column(
        children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: CouleursSW.surface,
            foregroundImage: url == null
                ? null
                : CachedNetworkImageProvider(url),
            child: const Icon(
              Icons.person_outline,
              color: CouleursSW.texteSecondaire,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            acteur.nom,
            style: typo.labelSmall?.copyWith(color: CouleursSW.texte),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          Text('${acteur.titres} titres', style: typo.labelSmall),
        ],
      ),
    );
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: surTape,
        child: contenu,
      ),
    );
  }
}

class _Erreur extends StatelessWidget {
  final String message;
  final VoidCallback surReessayer;
  const _Erreur({required this.message, required this.surReessayer});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48),
    child: Column(
      children: [
        const Icon(
          Icons.cloud_off_rounded,
          size: 44,
          color: CouleursSW.texteSecondaire,
        ),
        const SizedBox(height: 12),
        Text(
          message,
          style: Theme.of(context).textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: surReessayer,
          icon: const Icon(Icons.refresh),
          label: const Text('Réessayer'),
        ),
      ],
    ),
  );
}

/// Premier chargement : la forme de l'écran, avant ses chiffres.
class _Ossature extends StatelessWidget {
  const _Ossature();

  @override
  Widget build(BuildContext context) => const Column(
    children: [
      Squelette(hauteur: 190, rayon: 16),
      SizedBox(height: 14),
      Squelette(hauteur: 250, rayon: 16),
      SizedBox(height: 14),
      Squelette(hauteur: 250, rayon: 16),
    ],
  );
}
