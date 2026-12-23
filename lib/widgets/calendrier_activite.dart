// Le calendrier de l'écran Stats, dessiné à la main : des carrés de couleur ne
// justifient pas un paquet de graphiques.
import 'package:flutter/material.dart';

import '../modeles/modeles.dart';
import '../theme.dart';
import '../util/format.dart';

abstract final class CouleursStats {
  /// Case d'un jour sans visionnage, et piste vide d'une jauge.
  static const vide = Color(0x1FD6DEFF);

  /// Du moins au plus : une seule teinte, de plus en plus claire.
  static const intensites = [
    Color(0xFF4C3A8C),
    Color(0xFF6D4BC9),
    Color(0xFF8B5CF6),
    Color(0xFFB79CFB),
  ];
}

/// Un carré par jour sur 26 semaines, plus clair quand la journée est chargée.
/// Toucher un jour dit ce qui a été vu.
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
    final jour = parJour[touche];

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
                [
                  if (touche == null)
                    'Touche un jour pour le détail'
                  else
                    '${nomJour(touche.weekday)} ${formatDateCourte(touche)}',
                  if (jour != null) ...[
                    '${jour.visionnages} vu${jour.visionnages > 1 ? 's' : ''}',
                    formatDuree(jour.minutes),
                  ],
                ].join(' · '),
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
        if (touche != null) ...[
          const SizedBox(height: 4),
          Text(
            jour == null ? 'Rien de vu' : jour.titres.join(', '),
            style: typo.bodySmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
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
