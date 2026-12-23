// Coquille de navigation : Accueil · Extraits · Recherche · Calendrier · Stats · Profil.
// 6 onglets → on n'affiche que le label sélectionné (sinon les labels de longueurs
// différentes rendent la barre visuellement mal répartie sur écran étroit).
import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/material.dart';

import '../services/liens_recus.dart';
import '../theme.dart';

import 'ecran_accueil.dart';
import 'ecran_calendrier.dart';
import 'ecran_decouverte.dart';
import 'ecran_lien.dart';
import 'ecran_profil.dart';
import 'ecran_recherche.dart';
import 'ecran_stats.dart';
import '../widgets/verre.dart';

class Coquille extends StatefulWidget {
  const Coquille({super.key});

  @override
  State<Coquille> createState() => _CoquilleState();
}

/// Onglets de la barre d'iOS 26, dans l'ordre : la recherche n'en fait pas
/// partie, elle a son propre bouton de verre au bout de la barre, comme dans
/// les apps d'Apple. Valeur : index de l'écran dans l'IndexedStack.
const _ecransDesOnglets = [0, 1, 3, 4, 5];
const _ecranRecherche = 2;

class _CoquilleState extends State<Coquille> {
  int _index = 0;

  final _recherche = CNTabBarSearchController();

  /// Dernier onglet ouvert dans la barre. Pendant la recherche, il ne change
  /// pas : la barre sélectionne elle-même son bouton de recherche, et lui
  /// demander un autre onglet la ferait sauter sur celui-là.
  late int _onglet = _ecransDesOnglets.contains(_index)
      ? _ecransDesOnglets.indexOf(_index)
      : 0;

  @override
  void initState() {
    super.initState();
    lienEnAttente.addListener(_ouvrirLien);
    // un lien a pu lancer l'app, ou attendre que la personne se connecte
    WidgetsBinding.instance.addPostFrameCallback((_) => _ouvrirLien());
  }

  void _ouvrirLien() {
    final lien = lienEnAttente.value;
    if (lien == null || !mounted) return;
    lienEnAttente.value = null;
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => ecranDuLien(lien)));
  }

  @override
  void dispose() {
    lienEnAttente.removeListener(_ouvrirLien);
    _recherche.dispose();
    super.dispose();
  }

  void _aller(int ecran) {
    setState(() {
      _index = ecran;
      if (_ecransDesOnglets.contains(ecran)) {
        _onglet = _ecransDesOnglets.indexOf(ecran);
      }
    });
    // le bouton de recherche se sélectionne seul quand on le touche ; quand
    // on arrive à la recherche par un autre chemin (le profil), il faut le
    // lui dire, et le relâcher quand on en sort
    if (ecran == _ecranRecherche) {
      _recherche.activateSearch();
    } else {
      _recherche.deactivateSearch();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Retour d'Android : il ramène à l'accueil avant de quitter l'app. iOS n'a
    // pas ce geste sur la première page.
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (parti, _) {
        if (!parti) _aller(0);
      },
      child: _pages(),
    );
  }

  Widget _pages() {
    return Scaffold(
      body: Stack(
        children: [
          IndexedStack(
            index: _index,
            // `actif` dit à chaque onglet s'il est à l'écran : l'IndexedStack les
            // construit tous, mais n'en montre qu'un. Sans cette information, un
            // onglet caché rechargerait ses données pour rien.
            children: [
              EcranAccueil(actif: _index == 0),
              EcranDecouverte(actif: _index == 1),
              const EcranRecherche(),
              EcranCalendrier(actif: _index == 3),
              EcranStats(actif: _index == 4),
              EcranProfil(
                actif: _index == 5,
                onOuvrirRecherche: () => _aller(_ecranRecherche),
              ),
            ],
          ),
          // iOS 26 : le contenu qui remonte sous l'heure et la batterie se
          // fond dans un léger flou, comme dans les apps d'Apple. Hors iOS 26,
          // le paquet ne dessine rien.
          if (_verre && !_lumiere && !_couche)
            CNScrollEdgeEffect(
              edge: CNScrollEdge.top,
              height: MediaQuery.paddingOf(context).top,
              backgroundColor: const Color(0xFF252D3E),
            ),
        ],
      ),
      // iOS 26 : la barre flotte, le contenu passe dessous et se voit à
      // travers le verre. Avant iOS 26, l'ancienne barre reste en place.
      extendBody: _verre,
      // En paysage, seul le feed d'extraits est atteignable (les autres écrans
      // restent verrouillés en portrait) : la barre masquerait le bas de la
      // bande-annonce sans donner accès à quoi que ce soit d'autre.
      bottomNavigationBar: _couche
          ? null
          : _verre
          ? _barreDeVerre()
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              labelBehavior:
                  NavigationDestinationLabelBehavior.onlyShowSelected,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: 'Accueil',
                ),
                NavigationDestination(
                  icon: Icon(Icons.play_circle_outline),
                  selectedIcon: Icon(Icons.play_circle),
                  label: 'Extraits',
                ),
                NavigationDestination(
                  icon: Icon(Icons.search),
                  label: 'Recherche',
                ),
                NavigationDestination(
                  icon: Icon(Icons.calendar_month_outlined),
                  selectedIcon: Icon(Icons.calendar_month),
                  label: 'Calendrier',
                ),
                NavigationDestination(
                  icon: Icon(Icons.bar_chart_outlined),
                  selectedIcon: Icon(Icons.bar_chart),
                  label: 'Stats',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  selectedIcon: Icon(Icons.person),
                  label: 'Profil',
                ),
              ],
            ),
    );
  }

  bool get _verre => verreNatif;

  /// Téléphone couché : seule la bande-annonce des extraits est à l'écran.
  bool get _couche =>
      MediaQuery.orientationOf(context) == Orientation.landscape;

  /// L'accueil et le profil ont leur propre lumière : pas de bande par-dessus.
  bool get _lumiere => _index == 0 || _index == 5;

  /// La vraie barre d'onglets d'iOS 26, dessinée par UIKit : verre, capsule
  /// flottante et animations sont ceux du système.
  Widget _barreDeVerre() => CNTabBar(
    tint: CouleursSW.accentClair,
    // 24 pt par défaut : bien plus gros que dans les apps d'Apple, où les
    // symboles de la barre font environ 18 pt
    iconSize: 18,
    items: const [
      CNTabBarItem(
        label: 'Accueil',
        icon: CNSymbol('house'),
        activeIcon: CNSymbol('house.fill'),
      ),
      CNTabBarItem(
        label: 'Extraits',
        icon: CNSymbol('play.rectangle'),
        activeIcon: CNSymbol('play.rectangle.fill'),
      ),
      CNTabBarItem(label: 'Agenda', icon: CNSymbol('calendar')),
      CNTabBarItem(
        label: 'Stats',
        icon: CNSymbol('chart.bar'),
        activeIcon: CNSymbol('chart.bar.fill'),
      ),
      CNTabBarItem(
        label: 'Profil',
        icon: CNSymbol('person.crop.circle'),
        activeIcon: CNSymbol('person.crop.circle.fill'),
      ),
    ],
    currentIndex: _onglet,
    onTap: (i) => _aller(_ecransDesOnglets[i]),
    searchController: _recherche,
    searchItem: CNTabBarSearchItem(
      label: 'Recherche',
      placeholder: 'Rechercher',
      // le champ de saisie est celui de l'écran de recherche
      automaticallyActivatesSearch: false,
      style: const CNTabBarSearchStyle(iconSize: 18),
      onSearchActiveChanged: (actif) {
        if (actif && _index != _ecranRecherche) {
          setState(() => _index = _ecranRecherche);
        }
      },
    ),
  );
}
