// Feuilles du bas en verre, à la manière d'iOS 26 : la feuille flotte, à
// distance des bords de l'écran, et laisse deviner la page dessous à travers
// un fond flouté. Dessiné par Flutter : même rendu sur toutes les versions.
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme.dart';

const _rayon = BorderRadius.all(Radius.circular(32));

/// `showModalBottomSheet`, en verre. Mêmes paramètres : seuls le fond et la
/// forme changent, ils sont fixés ici pour que toutes les feuilles se
/// ressemblent.
Future<T?> afficherFeuille<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useSafeArea = false,
}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      useSafeArea: useSafeArea,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (contexte) => FeuilleDeVerre(child: builder(contexte)),
    );

/// Le panneau de verre lui-même : marges, coins arrondis, flou, liseré clair.
class FeuilleDeVerre extends StatelessWidget {
  final Widget child;
  const FeuilleDeVerre({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: ClipRRect(
          borderRadius: _rayon,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: CouleursSW.surface.withValues(alpha: .78),
                borderRadius: _rayon,
                border: Border.all(color: Colors.white.withValues(alpha: .08)),
              ),
              child: child,
            ),
          ),
        ),
      );
}
