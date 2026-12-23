// Réception des liens qui ouvrent l'app (https://syncwatch.fr/… et
// syncwatch://…). Flutter les transmet comme une demande de navigation ; on la
// prend avant lui, car l'app n'a pas de routes nommées.
import 'package:flutter/widgets.dart';

import '../util/liens.dart';

/// Le lien reçu et pas encore ouvert. Il attend ici tant que l'app démarre ou
/// que la personne n'est pas connectée ; la coquille l'ouvre ensuite.
final lienEnAttente = ValueNotifier<LienRecu?>(null);

/// À poser avant `runApp` : Flutter interroge les observateurs dans l'ordre, et
/// MaterialApp chercherait sinon une route « /u/pseudo » qui n'existe pas.
class EcouteLiens with WidgetsBindingObserver {
  /// Un lien qui lance l'app n'arrive pas de la même façon partout : iOS
  /// l'envoie juste après le démarrage ([didPushRouteInformation]), Android le
  /// donne comme route de départ, à lire soi-même.
  EcouteLiens() {
    final depart = Uri.tryParse(
      WidgetsBinding.instance.platformDispatcher.defaultRouteName,
    );
    if (depart != null) _recevoir(depart);
  }

  void _recevoir(Uri uri) {
    final lien = LienRecu.lire(uri);
    if (lien != null) lienEnAttente.value = lien;
  }

  @override
  Future<bool> didPushRouteInformation(
    RouteInformation routeInformation,
  ) async {
    _recevoir(routeInformation.uri);
    return true;
  }
}
