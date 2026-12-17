// Notifications : nombre de non lues partagé par toutes les pastilles, et
// écran à ouvrir au tap (depuis la liste comme depuis un push).
import 'package:flutter/material.dart';

import '../api/client_api.dart';
import '../ecrans/ecran_collection.dart';
import '../ecrans/ecran_fiche_film.dart';
import '../ecrans/ecran_fiche_serie.dart';
import '../ecrans/ecran_notifications.dart';
import '../ecrans/ecran_profil_public.dart';
import '../theme.dart';

/// Nombre de notifications non lues : une seule valeur pour la cloche de
/// l'accueil et la ligne du profil. Chacune gardait la sienne, et ouvrir une
/// notification depuis un push ne mettait aucune des deux à jour.
final nonLues = ValueNotifier<int>(0);

/// Relit le compteur. Une erreur réseau garde l'ancienne valeur : une
/// pastille un peu en retard vaut mieux qu'une pastille qui clignote.
Future<void> actualiserNonLues() async {
  try {
    final donnees = await api.get('/notifications/nombre-non-lues');
    nonLues.value = (donnees as Map<String, dynamic>)['nombre'] as int;
  } on ExceptionApi {
    // hors ligne ou session expirée : on réessaiera au prochain affichage
  }
}

/// Marque une notification lue (tap sur un push) et met la pastille à jour.
Future<void> marquerNotificationLue(int idNotification) async {
  try {
    await api.patch('/notifications/$idNotification/lue');
  } on ExceptionApi {
    return; // déjà supprimée, ou hors ligne : elle restera non lue
  }
  await actualiserNonLues();
}

/// L'écran qu'ouvre une notification : la collection aimée, la fiche
/// recommandée ou diffusée, sinon le profil de la personne à l'origine.
/// `null` pour une notification système, qui n'ouvre rien.
Widget? ecranDeNotification({
  String? cible,
  int? referenceTmdb,
  int? idCollection,
  int? idActeur,
}) {
  if (idCollection != null) return EcranCollection(idCollection: idCollection);
  if (referenceTmdb != null) {
    return cible == 'film'
        ? EcranFicheFilm(referenceTmdb: referenceTmdb)
        : EcranFicheSerie(referenceTmdb: referenceTmdb);
  }
  if (idActeur != null) return EcranProfilPublic(idUtilisateur: idActeur);
  return null;
}

/// Texte d'une pastille : au-delà de 9, « 9+ ».
String libellePastille(int nombre) => nombre > 9 ? '9+' : '$nombre';

/// La cloche de l'accueil, avec le nombre de non lues.
class ClocheNotifications extends StatefulWidget {
  const ClocheNotifications({super.key});

  @override
  State<ClocheNotifications> createState() => _ClocheNotificationsState();
}

class _ClocheNotificationsState extends State<ClocheNotifications>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    actualiserNonLues();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Retour au premier plan : des push ont pu arriver app en fond.
  @override
  void didChangeAppLifecycleState(AppLifecycleState etat) {
    if (etat == AppLifecycleState.resumed) actualiserNonLues();
  }

  Future<void> _ouvrir() async {
    await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const EcranNotifications()));
    actualiserNonLues();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: nonLues,
      builder: (context, nombre, _) => IconButton(
        tooltip: nombre == 0
            ? 'Notifications'
            : 'Notifications, $nombre non lue${nombre > 1 ? 's' : ''}',
        onPressed: _ouvrir,
        icon: Badge(
          isLabelVisible: nombre > 0,
          backgroundColor: CouleursSW.accent,
          label: Text(libellePastille(nombre)),
          child: const Icon(Icons.notifications_outlined,
              color: CouleursSW.texteSecondaire),
        ),
      ),
    );
  }
}
