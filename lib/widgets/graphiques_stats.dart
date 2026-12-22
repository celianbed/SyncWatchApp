// Les graphiques de l'écran Statistiques, dessinés à la main : quatre formes
// simples ne justifient pas un paquet de graphiques.
//
// Règles communes : la couleur suit ce qu'elle désigne (épisodes en violet,
// films en cyan, quel que soit le filtre), les textes gardent les couleurs de
// texte, et toucher une barre ou un jour affiche sa valeur exacte.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../modeles/modeles.dart';
import '../theme.dart';
import '../util/format.dart';

/// Couleurs vérifiées sur le fond des cartes : contraste, et distinction pour
/// les daltoniens. Le cyan de la charte y est trop clair à côté du violet.
abstract final class CouleursStats {
  static const episodes = CouleursSW.accent;
  static const films = Color(0xFF0EA5B7);
  static const pause = Color(0xFFD97706);
  static const abandon = Color(0xFF64748B);

  /// Case d'un jour sans visionnage, et piste vide d'une jauge.
  static const vide = Color(0xFF2B3850);

  /// Du moins au plus : une seule teinte, de plus en plus claire.
  static const intensites = [
    Color(0xFF4C3A8C),
    Color(0xFF6D4BC9),
    Color(0xFF8B5CF6),
    Color(0xFFB79CFB),
  ];
}

/// « 3 ép. · 1 film · 2 h 10 » (les parts à zéro ne s'affichent pas).
String detailVisionnages({
  required int episodes,
  required int films,
  required int minutes,
}) => episodes + films == 0
    ? 'rien de vu'
    : [
        if (episodes > 0) '$episodes ép.',
        if (films > 0) '$films film${films > 1 ? 's' : ''}',
        formatDuree(minutes),
      ].join(' · ');

/// Pastille + nom, pour les légendes.
class Legende extends StatelessWidget {
  final Color couleur;
  final String libelle;
  const Legende({super.key, required this.couleur, required this.libelle});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: couleur,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 6),
      Text(libelle, style: Theme.of(context).textTheme.labelSmall),
    ],
  );
}

/// Barres d'activité, épisodes et films empilés.
class GraphiqueActivite extends StatefulWidget {
  final List<BarreActivite> barres;
  final String unite; // "jour" | "mois" | "annee"
  const GraphiqueActivite({
    super.key,
    required this.barres,
    required this.unite,
  });

  @override
  State<GraphiqueActivite> createState() => _GraphiqueActiviteState();
}

class _GraphiqueActiviteState extends State<GraphiqueActivite> {
  static const _hauteur = 120.0;
  int? _touchee;

  @override
  void didUpdateWidget(GraphiqueActivite ancien) {
    super.didUpdateWidget(ancien);
    // nouvelles données : l'ancienne barre touchée ne désigne plus rien
    if (ancien.barres != widget.barres) _touchee = null;
  }

  String _nom(BarreActivite b) => switch (widget.unite) {
    'jour' => '${nomJour(b.debut.weekday)} ${formatDateCourte(b.debut)}',
    'mois' => '${nomMoisCourt(b.debut.month)} ${b.debut.year}',
    _ => '${b.debut.year}',
  };

  /// Repère sous la barre, ou null pour ne pas tout écrire quand c'est serré.
  String? _repere(int i) {
    final d = widget.barres[i].debut;
    final n = widget.barres.length;
    switch (widget.unite) {
      case 'jour' when n <= 7:
        return nomJour(d.weekday).substring(0, 1).toUpperCase();
      case 'jour':
        // un repère par semaine, calé sur aujourd'hui (la dernière barre)
        return (n - 1 - i) % 7 == 0 ? '${d.day}/${d.month}' : null;
      case 'mois' when n <= 12:
        return nomMoisCourt(d.month).substring(0, 1).toUpperCase();
      case 'mois':
        return (n - 1 - i) % 6 == 0 ? nomMoisCourt(d.month) : null;
      default:
        return '${d.year}';
    }
  }

  /// [repere] centré en [centre]. Une date ne sort pas du graphique : près
  /// d'un bord, elle s'y aligne ; une initiale, elle, tient sous sa barre.
  Widget _positionne(
    String repere,
    double centre,
    double largeur,
    TextTheme typo,
  ) {
    const demi = 20.0;
    final bord = repere.length == 1
        ? null
        : centre < demi
        ? TextAlign.left
        : centre > largeur - demi
        ? TextAlign.right
        : null;
    return Positioned(
      left: switch (bord) {
        TextAlign.left => 0,
        TextAlign.right => largeur - 2 * demi,
        _ => centre - demi,
      },
      width: 2 * demi,
      child: Text(
        repere,
        style: typo.labelSmall,
        textAlign: bord ?? TextAlign.center,
      ),
    );
  }

  void _toucher(double x, double largeur) {
    final i = (x / largeur * widget.barres.length).floor().clamp(
      0,
      widget.barres.length - 1,
    );
    if (i != _touchee) setState(() => _touchee = i);
  }

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    final barres = widget.barres;
    final maxi = barres.fold(0, (m, b) => math.max(m, b.visionnages));
    final touchee = _touchee == null ? null : barres[_touchee!];
    final record = barres.lastIndexWhere((b) => b.visionnages == maxi);
    final deuxTypes =
        barres.any((b) => b.episodes > 0) && barres.any((b) => b.films > 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 18,
          child: touchee == null
              ? deuxTypes
                    ? const Row(
                        children: [
                          Legende(
                            couleur: CouleursStats.episodes,
                            libelle: 'Épisodes',
                          ),
                          SizedBox(width: 14),
                          Legende(
                            couleur: CouleursStats.films,
                            libelle: 'Films',
                          ),
                        ],
                      )
                    : Text(
                        'Touche une barre pour le détail',
                        style: typo.labelSmall,
                      )
              : Text(
                  '${_nom(touchee)} · ${detailVisionnages(episodes: touchee.episodes, films: touchee.films, minutes: touchee.minutes)}',
                  style: typo.labelSmall?.copyWith(
                    color: CouleursSW.texte,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, contraintes) {
            final largeur = contraintes.maxWidth;
            final pas = largeur / barres.length;
            final epaisseur = math.min(24.0, math.max(2.0, pas - 3));
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _toucher(d.localPosition.dx, largeur),
              onHorizontalDragUpdate: (d) =>
                  _toucher(d.localPosition.dx, largeur),
              child: Column(
                children: [
                  SizedBox(
                    // la place du nombre au-dessus de la plus haute barre
                    height: _hauteur + 18,
                    // Les barres poussent ensemble depuis zéro. Les animer une
                    // à une les ferait partir de la hauteur du graphique
                    // précédent, qui n'a ni le même nombre de barres ni le
                    // même découpage.
                    child: TweenAnimationBuilder<double>(
                      key: ObjectKey(barres),
                      tween: Tween(begin: 0, end: 1),
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      builder: (_, pousse, _) => Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final (i, b) in barres.indexed)
                            SizedBox(
                              width: pas,
                              child: _Barre(
                                barre: b,
                                maxi: maxi,
                                epaisseur: epaisseur,
                                hauteur: _hauteur * pousse,
                                estompee: _touchee != null && _touchee != i,
                                valeur: maxi > 0 && i == (_touchee ?? record)
                                    ? '${b.visionnages}'
                                    : null,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 14,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        for (var i = 0; i < barres.length; i++)
                          if (_repere(i) case final repere?)
                            _positionne(repere, (i + .5) * pas, largeur, typo),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _Barre extends StatelessWidget {
  final BarreActivite barre;
  final int maxi;
  final double epaisseur;
  final double hauteur;
  final bool estompee;
  final String? valeur;
  const _Barre({
    required this.barre,
    required this.maxi,
    required this.epaisseur,
    required this.hauteur,
    required this.estompee,
    required this.valeur,
  });

  @override
  Widget build(BuildContext context) {
    final rayon = Radius.circular(math.min(4, epaisseur / 2));
    // un visionnage reste visible même à côté d'une très grosse journée
    double taille(int n) =>
        n == 0 ? 0 : math.max(3, hauteur * n / math.max(1, maxi));
    Widget bloc(double h, Color couleur, {required bool sommet}) => Container(
      width: epaisseur,
      height: h,
      decoration: BoxDecoration(
        color: couleur.withValues(alpha: estompee ? .4 : 1),
        borderRadius: sommet ? BorderRadius.vertical(top: rayon) : null,
      ),
    );
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (valeur != null)
          // plus large que la barre quand il y en a trente
          SizedBox(
            height: 16,
            child: OverflowBox(
              maxWidth: 40,
              child: Text(
                valeur!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: CouleursSW.texte,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        if (barre.films > 0)
          bloc(taille(barre.films), CouleursStats.films, sommet: true),
        if (barre.films > 0 && barre.episodes > 0) const SizedBox(height: 2),
        if (barre.episodes > 0)
          bloc(
            math.max(1, taille(barre.episodes) - (barre.films > 0 ? 2 : 0)),
            CouleursStats.episodes,
            sommet: barre.films == 0,
          ),
      ],
    );
  }
}

/// Un carré par jour sur 26 semaines, plus clair quand la journée est chargée.
class CalendrierActivite extends StatefulWidget {
  final List<JourActif> jours;
  final DateTime? aujourdhui; // fixé par les tests
  const CalendrierActivite({super.key, required this.jours, this.aujourdhui});

  @override
  State<CalendrierActivite> createState() => _CalendrierActiviteState();
}

class _CalendrierActiviteState extends State<CalendrierActivite> {
  static const _semaines = 26;
  static const _ecart = 2.5;
  DateTime? _touche;

  /// En UTC : ajouter des jours à une date locale déraille au changement d'heure.
  static DateTime _jour(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  @override
  void didUpdateWidget(CalendrierActivite ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.jours != widget.jours) _touche = null;
  }

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    final aujourdhui = _jour(widget.aujourdhui ?? DateTime.now());
    // première colonne : un lundi, 25 semaines avant la semaine en cours
    final debut = aujourdhui.subtract(
      Duration(days: aujourdhui.weekday - 1 + 7 * (_semaines - 1)),
    );
    final parJour = {for (final j in widget.jours) _jour(j.jour): j};
    final touche = _touche;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, contraintes) {
            final pas = (contraintes.maxWidth + _ecart) / _semaines;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 16,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (var s = 0; s < _semaines - 1; s++)
                        if (_nouveauMois(debut, s))
                          Positioned(
                            left: s * pas,
                            child: Text(
                              nomMoisCourt(
                                debut.add(Duration(days: 7 * s)).month,
                              ),
                              style: typo.labelSmall,
                            ),
                          ),
                    ],
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) {
                    final s = (d.localPosition.dx / pas).floor().clamp(
                      0,
                      _semaines - 1,
                    );
                    final j = (d.localPosition.dy / pas).floor().clamp(0, 6);
                    final jour = debut.add(Duration(days: 7 * s + j));
                    if (!jour.isAfter(aujourdhui)) {
                      setState(() => _touche = jour);
                    }
                  },
                  child: Semantics(
                    label:
                        'Calendrier d’activité : ${widget.jours.length} jours '
                        'actifs sur les six derniers mois',
                    child: CustomPaint(
                      size: Size(contraintes.maxWidth, pas * 7 - _ecart),
                      painter: _PeintreCalendrier(
                        debut: debut,
                        aujourdhui: aujourdhui,
                        parJour: parJour,
                        touche: touche,
                        pas: pas,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                touche == null
                    ? 'Touche un jour pour le détail'
                    : '${nomJour(touche.weekday)} ${formatDateCourte(touche)} · '
                          '${switch (parJour[touche]) {
                            final j? => '${j.visionnages} vu${j.visionnages > 1 ? 's' : ''} · ${formatDuree(j.minutes)}',
                            null => 'rien de vu',
                          }}',
                style: touche == null
                    ? typo.labelSmall
                    : typo.labelSmall?.copyWith(
                        color: CouleursSW.texte,
                        fontWeight: FontWeight.w600,
                      ),
              ),
            ),
            Text('Moins', style: typo.labelSmall),
            const SizedBox(width: 5),
            for (final couleur in [
              CouleursStats.vide,
              ...CouleursStats.intensites,
            ])
              Container(
                width: 9,
                height: 9,
                margin: const EdgeInsets.symmetric(horizontal: 1),
                decoration: BoxDecoration(
                  color: couleur,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            const SizedBox(width: 5),
            Text('Plus', style: typo.labelSmall),
          ],
        ),
      ],
    );
  }

  /// La colonne [s] est-elle la première du mois ? La toute première n'est
  /// nommée que si son mois a la place de s'écrire avant le suivant.
  static bool _nouveauMois(DateTime debut, int s) {
    int mois(int n) => debut.add(Duration(days: 7 * n)).month;
    return s == 0
        ? mois(0) == mois(1) && mois(1) == mois(2)
        : mois(s) != mois(s - 1);
  }
}

class _PeintreCalendrier extends CustomPainter {
  final DateTime debut;
  final DateTime aujourdhui;
  final Map<DateTime, JourActif> parJour;
  final DateTime? touche;
  final double pas;

  _PeintreCalendrier({
    required this.debut,
    required this.aujourdhui,
    required this.parJour,
    required this.touche,
    required this.pas,
  });

  static Color _couleur(int visionnages) => switch (visionnages) {
    0 => CouleursStats.vide,
    1 => CouleursStats.intensites[0],
    2 => CouleursStats.intensites[1],
    <= 4 => CouleursStats.intensites[2],
    _ => CouleursStats.intensites[3],
  };

  @override
  void paint(Canvas toile, Size taille) {
    final cote = pas - _CalendrierActiviteState._ecart;
    for (var i = 0; i < _CalendrierActiviteState._semaines * 7; i++) {
      final jour = debut.add(Duration(days: i));
      if (jour.isAfter(aujourdhui)) break;
      final forme = RRect.fromRectAndRadius(
        Rect.fromLTWH(i ~/ 7 * pas, i % 7 * pas, cote, cote),
        const Radius.circular(2.5),
      );
      toile.drawRRect(
        forme,
        Paint()..color = _couleur(parJour[jour]?.visionnages ?? 0),
      );
      if (jour == touche) {
        toile.drawRRect(
          forme.inflate(1),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = CouleursSW.texte,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PeintreCalendrier ancien) =>
      ancien.parJour != parJour ||
      ancien.touche != touche ||
      ancien.pas != pas ||
      ancien.aujourdhui != aujourdhui;
}

/// Combien de notes à 1, à 2… à 10.
class GraphiqueNotes extends StatelessWidget {
  final List<int> repartition;
  const GraphiqueNotes({super.key, required this.repartition});

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    final maxi = repartition.fold(1, math.max);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (i, n) in repartition.indexed)
          Expanded(
            child: Semantics(
              label: '$n note${n > 1 ? 's' : ''} à ${i + 1} sur 10',
              excludeSemantics: true,
              child: Column(
                children: [
                  if (n > 0)
                    Text(
                      '$n',
                      style: typo.labelSmall?.copyWith(color: CouleursSW.texte),
                    ),
                  const SizedBox(height: 3),
                  Container(
                    height: n == 0 ? 2 : math.max(4, 84 * n / maxi),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    constraints: const BoxConstraints(maxWidth: 24),
                    decoration: BoxDecoration(
                      color: n == 0 ? CouleursStats.vide : CouleursSW.accent,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('${i + 1}', style: typo.labelSmall),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Une barre fine découpée en parts : où en sont les séries commencées.
class BarreStatuts extends StatelessWidget {
  final Map<String, int> statuts;
  const BarreStatuts({super.key, required this.statuts});

  static const parts = [
    ('terminee', 'Terminées', CouleursStats.episodes),
    ('en_cours', 'En cours', CouleursStats.films),
    ('en_pause', 'En pause', CouleursStats.pause),
    ('abandonnee', 'Abandonnées', CouleursStats.abandon),
  ];

  @override
  Widget build(BuildContext context) {
    final presentes = [
      for (final (cle, libelle, couleur) in parts)
        if ((statuts[cle] ?? 0) > 0) (statuts[cle]!, libelle, couleur),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 8,
            child: Row(
              children: [
                for (final (i, (n, _, couleur)) in presentes.indexed) ...[
                  if (i > 0) const SizedBox(width: 2),
                  Expanded(
                    flex: n,
                    child: ColoredBox(
                      color: couleur,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            for (final (n, libelle, couleur) in presentes)
              Legende(couleur: couleur, libelle: '$libelle $n'),
          ],
        ),
      ],
    );
  }
}
