// Les commandes en vrai verre d'iOS 26 (Liquid Glass), dessinées par UIKit via
// cupertino_native_better. Le verre est réservé aux commandes qui flottent
// au-dessus du contenu : boutons, menus, confirmations. Jamais sur les cartes,
// les listes ni les affiches, qui sont le contenu.
//
// Avant iOS 26, chaque élément garde le rendu Flutter d'avant : rien ne change
// sur les anciens iPhone, et les tests (qui ne tournent pas sur iOS) passent
// par ce même chemin.
import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/material.dart';

import '../theme.dart';

/// Vrai verre d'iOS 26 disponible ?
bool get verreNatif => PlatformVersion.isIOS26OrLater;

/// Taille des symboles dans les boutons de verre : 24 pt par défaut, bien
/// plus gros que dans les apps d'Apple.
const _tailleSymbole = 17.0;

/// Bouton retour rond en verre, posé sur l'image de fond d'une fiche.
class BoutonRetourVerre extends StatelessWidget {
  const BoutonRetourVerre({super.key});

  @override
  Widget build(BuildContext context) => CNButton.icon(
    icon: const CNSymbol('chevron.left', size: _tailleSymbole),
    semanticLabel: 'Retour',
    onPressed: () => Navigator.of(context).maybePop(),
  );
}

/// Favori, ajout à une collection et recommandation, réunis sur un seul
/// morceau de verre, comme les actions d'une fiche dans l'app TV d'Apple.
class ActionsFicheVerre extends StatelessWidget {
  /// null : pas de favori possible (titre non suivi).
  final bool? favori;
  final VoidCallback? surFavori;
  final VoidCallback surAjouter;
  final VoidCallback surRecommander;

  const ActionsFicheVerre({
    super.key,
    required this.favori,
    required this.surFavori,
    required this.surAjouter,
    required this.surRecommander,
  });

  static const _union = CNButtonDataConfig(glassEffectUnionId: 'fiche');

  @override
  Widget build(BuildContext context) => CNGlassButtonGroup(
    buttons: [
      if (favori case final f?)
        CNButtonData.icon(
          icon: CNSymbol(
            f ? 'heart.fill' : 'heart',
            size: _tailleSymbole,
            color: f ? CouleursSW.danger : null,
          ),
          enabled: surFavori != null,
          onPressed: surFavori,
          config: _union,
        ),
      CNButtonData.icon(
        icon: const CNSymbol('text.badge.plus', size: _tailleSymbole),
        onPressed: surAjouter,
        config: _union,
      ),
      CNButtonData.icon(
        icon: const CNSymbol('paperplane', size: _tailleSymbole),
        onPressed: surRecommander,
        config: _union,
      ),
    ],
  );
}

/// Bouton rond en verre clair, fait pour être posé sur une vidéo.
class BoutonVideoVerre extends StatelessWidget {
  final String symbole;
  final String libelle;
  final VoidCallback surTap;

  const BoutonVideoVerre({
    super.key,
    required this.symbole,
    required this.libelle,
    required this.surTap,
  });

  @override
  Widget build(BuildContext context) => CNButton.icon(
    icon: CNSymbol(symbole, size: _tailleSymbole),
    semanticLabel: libelle,
    config: const CNButtonConfig(style: CNButtonStyle.clearGlass),
    onPressed: surTap,
  );
}

/// Bouton d'action principal, sur toute la largeur : verre teinté de violet
/// sur iOS 26, le bouton plein du thème sinon.
class BoutonPrincipalVerre extends StatelessWidget {
  final String libelle;
  final VoidCallback surTap;

  const BoutonPrincipalVerre({
    super.key,
    required this.libelle,
    required this.surTap,
  });

  @override
  Widget build(BuildContext context) {
    if (!verreNatif) {
      return ElevatedButton(onPressed: surTap, child: Text(libelle));
    }
    return CNButton(
      label: libelle,
      tint: CouleursSW.accent,
      config: const CNButtonConfig(
        style: CNButtonStyle.prominentGlass,
        minHeight: 48,
        labelFontWeight: FontWeight.w600,
      ),
      onPressed: surTap,
    );
  }
}

/// Bouton secondaire discret, à la taille de son texte : verre sur iOS 26,
/// bouton texte gris sinon.
class BoutonDiscretVerre extends StatelessWidget {
  final String libelle;
  final VoidCallback surTap;

  const BoutonDiscretVerre({
    super.key,
    required this.libelle,
    required this.surTap,
  });

  @override
  Widget build(BuildContext context) {
    if (!verreNatif) {
      return TextButton(
        onPressed: surTap,
        child: Text(
          libelle,
          style: const TextStyle(color: CouleursSW.texteSecondaire),
        ),
      );
    }
    return CNButton(
      label: libelle,
      config: const CNButtonConfig(
        style: CNButtonStyle.glass,
        shrinkWrap: true,
      ),
      onPressed: surTap,
    );
  }
}

/// Choix entre quelques options courtes : le sélecteur natif en verre sur
/// iOS 26, le même dessiné par Flutter sinon.
class SelecteurVerre extends StatelessWidget {
  final List<String> libelles;
  final int choisi;
  final ValueChanged<int> surChoix;

  const SelecteurVerre({
    super.key,
    required this.libelles,
    required this.choisi,
    required this.surChoix,
  });

  @override
  Widget build(BuildContext context) {
    if (verreNatif) {
      return CNSegmentedControl(
        labels: libelles,
        selectedIndex: choisi,
        onValueChanged: surChoix,
      );
    }
    final typo = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: CouleursSW.glace,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          for (final (i, libelle) in libelles.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == choisi,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => surChoix(i),
                  child: Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: i == choisi ? CouleursSW.glaceActive : null,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      libelle,
                      style: typo.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: i == choisi ? CouleursSW.texte : null,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Une entrée de menu « … ».
class EntreeMenu<T> {
  final String libelle;
  final T valeur;
  final String? symbole;
  final bool destructif;
  const EntreeMenu(
    this.libelle,
    this.valeur, {
    this.symbole,
    this.destructif = false,
  });
}

/// Menu « … » : le menu natif en verre sur iOS 26, qui se déplie depuis le
/// bouton ; le menu Flutter d'avant sinon.
class MenuVerre<T> extends StatelessWidget {
  final List<EntreeMenu<T>> entrees;
  final ValueChanged<T> surChoix;
  final IconData iconeRepli;
  final Color? couleurRepli;

  const MenuVerre({
    super.key,
    required this.entrees,
    required this.surChoix,
    this.iconeRepli = Icons.more_horiz,
    this.couleurRepli,
  });

  @override
  Widget build(BuildContext context) {
    if (verreNatif) {
      return CNPopupMenuButton.icon(
        buttonIcon: const CNSymbol('ellipsis', size: _tailleSymbole),
        semanticLabel: 'Plus d\'options',
        items: [
          for (final e in entrees)
            CNPopupMenuItem(
              label: e.libelle,
              icon: e.symbole == null ? null : CNSymbol(e.symbole!),
              isDestructive: e.destructif,
            ),
        ],
        onSelected: (i) => surChoix(entrees[i].valeur),
      );
    }
    return PopupMenuButton<T>(
      icon: Icon(iconeRepli, color: couleurRepli),
      color: CouleursSW.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onSelected: surChoix,
      itemBuilder: (_) => [
        for (final e in entrees)
          PopupMenuItem<T>(
            value: e.valeur,
            child: Text(
              e.libelle,
              style: e.destructif
                  ? const TextStyle(color: CouleursSW.danger)
                  : null,
            ),
          ),
      ],
    );
  }
}

/// Demande confirmation d'une action. Vrai si elle est confirmée.
///
/// L'alerte native d'iOS 26, en verre ; la boîte de dialogue Flutter d'avant
/// sinon. [destructif] met l'action en rouge.
Future<bool> confirmer(
  BuildContext context, {
  required String titre,
  required String message,
  required String action,
  bool destructif = true,
}) async {
  if (verreNatif) {
    final resultat = await CNAlert.show<bool>(
      context: context,
      title: titre,
      message: message,
      actions: [
        const CNAlertAction(label: 'Annuler', isCancel: true),
        CNAlertAction(label: action, value: true, isDestructive: destructif),
      ],
    );
    return resultat?.value == true;
  }
  final confirme = await showDialog<bool>(
    context: context,
    builder: (contexteDialogue) => AlertDialog(
      backgroundColor: CouleursSW.surface,
      title: Text(titre),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(contexteDialogue).pop(false),
          child: const Text('Annuler'),
        ),
        TextButton(
          onPressed: () => Navigator.of(contexteDialogue).pop(true),
          child: Text(
            action,
            style: destructif
                ? const TextStyle(color: CouleursSW.danger)
                : null,
          ),
        ),
      ],
    ),
  );
  return confirme == true;
}
