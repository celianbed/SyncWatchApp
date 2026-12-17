// Décide si la bande-annonce du feed Découverte est lisible, pour afficher à
// temps le repli « Regarder sur YouTube ».
import 'dart:async';

import 'package:youtube_player_iframe/youtube_player_iframe.dart';

/// Deux signaux, parce que YouTube n'en donne pas toujours un :
/// - l'erreur du lecteur (vidéo non intégrable, supprimée, bloquée…) ;
/// - un délai de garde : certaines vidéos affichent l'écran « Vidéo
///   indisponible » de YouTube sans jamais lever d'erreur. Une vidéo qui n'a
///   pas démarré au bout de [delai] est donc traitée comme indisponible.
///
/// Si elle finit par jouer (réseau lent), le repli disparaît de lui-même.
class GardeBandeAnnonce {
  GardeBandeAnnonce({
    required this.surChangement,
    this.delai = const Duration(seconds: 10),
  });

  /// Appelé à chaque bascule lisible ↔ indisponible.
  final void Function(bool indisponible) surChangement;
  final Duration delai;

  bool _erreur = false;
  bool _delaiDepasse = false;
  bool _aJoue = false;
  Timer? _minuteur;

  bool get indisponible => _erreur || _delaiDepasse;

  /// Une nouvelle vidéo est chargée : on oublie tout de la précédente.
  /// [actif] : l'écran est visible, le délai peut courir.
  void nouvelleVideo({required bool actif}) {
    final avant = indisponible;
    _erreur = false;
    _delaiDepasse = false;
    _aJoue = false;
    _minuteur?.cancel();
    _minuteur = null;
    if (actif) _armer();
    _signaler(avant);
  }

  /// État du lecteur, tel que le flux du contrôleur le donne.
  void surValeur(YoutubePlayerValue valeur) {
    final avant = indisponible;
    if (valeur.playerState == PlayerState.playing) {
      _aJoue = true;
      _erreur = false;
      _delaiDepasse = false;
      _minuteur?.cancel();
      _minuteur = null;
    } else if (valeur.hasError) {
      _erreur = true;
      _minuteur?.cancel(); // l'erreur suffit, inutile d'attendre le délai
      _minuteur = null;
    }
    _signaler(avant);
  }

  /// Écran masqué (onglet quitté, fiche ouverte, app en arrière-plan) : le
  /// délai ne court pas, sinon on déclarerait indisponible une vidéo en pause.
  void suspendre() {
    _minuteur?.cancel();
    _minuteur = null;
  }

  /// Écran de retour : le délai repart si la vidéo n'a toujours pas joué.
  void reprendre() {
    if (!_aJoue && !indisponible && _minuteur == null) _armer();
  }

  void dispose() => _minuteur?.cancel();

  void _armer() {
    _minuteur = Timer(delai, () {
      _minuteur = null;
      if (_aJoue) return;
      final avant = indisponible;
      _delaiDepasse = true;
      _signaler(avant);
    });
  }

  void _signaler(bool avant) {
    if (indisponible != avant) surChangement(indisponible);
  }
}
