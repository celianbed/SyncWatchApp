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
  @override
  Future<bool> didPushRouteInformation(
    RouteInformation routeInformation,
  ) async {
    final lien = LienRecu.lire(routeInformation.uri);
    if (lien != null) lienEnAttente.value = lien;
    return true;
  }
}
