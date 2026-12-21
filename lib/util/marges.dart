import 'package:flutter/widgets.dart';

/// [marges] plus la place de la barre d'onglets flottante d'iOS 26.
///
/// Les onglets défilent sous cette barre, pour que le verre laisse voir le
/// contenu : la liste doit donc finir plus bas, sinon son dernier élément
/// resterait caché derrière. Avant iOS 26, la barre est posée sous le
/// contenu et la marge ajoutée vaut 0.
EdgeInsets sousLaBarre(BuildContext context, EdgeInsets marges) =>
    marges + EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom);
