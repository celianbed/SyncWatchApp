// Avatars proposés dans « Modifier le profil ».
//
// L'avatar était une URL à coller à la main : personne n'en met, et rien ne
// garantit que le lien pointe sur une image. DiceBear génère l'image à la
// volée depuis une graine, donc une URL stable suffit — aucun fichier à
// héberger, aucun envoi d'image depuis le téléphone.
library;

/// Base de l'API DiceBear. `png` plutôt que `svg` : le reste de l'app affiche
/// les avatars avec CachedNetworkImage, qui ne sait pas rendre du SVG.
/// L'API n'accepte que des avatars sous ce préfixe (schemas/utilisateur.py).
const _base = 'https://api.dicebear.com/9.x';

/// URL d'un avatar DiceBear. La taille couvre le plus grand affichage (84 px)
/// en écran haute densité.
String urlAvatarDiceBear(String style, String graine) =>
    '$_base/$style/png?seed=${Uri.encodeComponent(graine)}&size=256';

/// Une famille de dessins DiceBear, avec ce que sa licence demande de citer.
class FamilleAvatars {
  final String style; // identifiant DiceBear
  final String nom; // nom de l'œuvre d'origine
  final String auteur;
  final String licence;
  final List<String> graines;

  const FamilleAvatars(
      this.style, this.nom, this.auteur, this.licence, this.graines);
}

/// Le choix offert. Les quatre premières familles et leurs quatre premières
/// graines sont celles d'origine : leurs URLs ne doivent pas changer, des
/// profils les portent. Auteurs et licences : métadonnées des SVG DiceBear.
const famillesAvatars = <FamilleAvatars>[
  FamilleAvatars('fun-emoji', 'Fun Emoji Set', 'Davis Uche', 'CC BY 4.0',
      ['Aneka', 'Bandit', 'Cuddles', 'Milo', 'Peanut', 'Zoe']),
  FamilleAvatars('bottts-neutral', 'Bottts', 'Pablo Stanley',
      'libre d’usage personnel et commercial',
      ['Chester', 'Gizmo', 'Nova', 'Pixel', 'Bolt', 'Orbit']),
  FamilleAvatars('adventurer', 'Adventurer', 'Lisa Wischofsky', 'CC BY 4.0',
      ['Alba', 'Jasper', 'Robin', 'Sasha', 'Nina', 'Oscar']),
  FamilleAvatars('thumbs', 'Thumbs', 'DiceBear', 'CC0 1.0',
      ['Coco', 'Loki', 'Mango', 'Ziggy', 'Kiwi', 'Pepper']),
  FamilleAvatars('avataaars', 'Avataaars', 'Pablo Stanley',
      'libre d’usage personnel et commercial',
      ['Leo', 'Maya', 'Hugo', 'Ines', 'Theo', 'Lina']),
  FamilleAvatars('lorelei', 'Lorelei', 'Lisa Wischofsky', 'CC0 1.0',
      ['Chloe', 'Felix', 'Iris', 'Noah', 'Rose', 'Victor']),
  FamilleAvatars('notionists', 'Notionists', 'Zoish', 'CC0 1.0',
      ['Arthur', 'Clara', 'Elio', 'Jade', 'Louis', 'Mila']),
  FamilleAvatars('big-smile', 'Custom Avatar', 'Ashley Seo', 'CC BY 4.0',
      ['Anna', 'Basile', 'Celia', 'Dario', 'Emma', 'Gabin']),
  FamilleAvatars('open-peeps', 'Open Peeps', 'Pablo Stanley', 'CC0 1.0',
      ['Adele', 'Bruno', 'Camille', 'Diego', 'Elsa', 'Jules']),
  FamilleAvatars('pixel-art', 'Pixel Art', 'DiceBear', 'CC0 1.0',
      ['Ada', 'Byte', 'Echo', 'Glitch', 'Nyx', 'Ruby']),
];

/// Les URLs proposées, dans l'ordre d'affichage de la grille.
final avatarsProposes = <String>[
  for (final famille in famillesAvatars)
    for (final graine in famille.graines)
      urlAvatarDiceBear(famille.style, graine)
];
