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

/// Fonds mats, dans les tons des affiches. Les dessins sont à l'encre noire :
/// sans fond, ils disparaîtraient sur le bleu nuit de l'app.
const _fonds = ['5c80ab', 'c89b6c', '5f918a', 'b96a5c', '8d96a9', '9f9764'];

/// URL d'un avatar DiceBear. La taille couvre le plus grand affichage (84 px)
/// en écran haute densité.
String urlAvatarDiceBear(String style, String graine, String fond) =>
    '$_base/$style/png?seed=${Uri.encodeComponent(graine)}'
    '&size=256&backgroundColor=$fond';

/// Une famille de dessins DiceBear, avec ce que sa licence demande de citer.
class FamilleAvatars {
  final String nom; // nom de l'œuvre d'origine
  final String auteur;
  final String licence;
  const FamilleAvatars(this.nom, this.auteur, this.licence);
}

/// Les deux familles proposées, et celles d'avant la 1.4 : plus au choix, mais
/// des profils les portent encore, et leur licence demande de les citer.
/// Auteurs et licences : métadonnées des SVG DiceBear.
const famillesAvatars = <FamilleAvatars>[
  FamilleAvatars('Notionists', 'Zoish', 'CC0 1.0'),
  FamilleAvatars('Lorelei', 'Lisa Wischofsky', 'CC0 1.0'),
  FamilleAvatars('Fun Emoji Set', 'Davis Uche', 'CC BY 4.0'),
  FamilleAvatars(
      'Bottts', 'Pablo Stanley', 'libre d’usage personnel et commercial'),
  FamilleAvatars('Adventurer', 'Lisa Wischofsky', 'CC BY 4.0'),
  FamilleAvatars('Thumbs', 'DiceBear', 'CC0 1.0'),
  FamilleAvatars(
      'Avataaars', 'Pablo Stanley', 'libre d’usage personnel et commercial'),
  FamilleAvatars('Custom Avatar', 'Ashley Seo', 'CC BY 4.0'),
  FamilleAvatars('Open Peeps', 'Pablo Stanley', 'CC0 1.0'),
  FamilleAvatars('Pixel Art', 'DiceBear', 'CC0 1.0'),
];

const _notionists = [
  'Arthur', 'Clara', 'Elio', 'Jade', 'Louis', 'Mila', 'Nora', 'Sacha', //
  'Lucas', 'Emma', 'Hugo', 'Alice', 'Paul', 'Lena', 'Marius',
];
const _lorelei = [
  'Chloe', 'Felix', 'Iris', 'Noah', 'Rose', 'Victor', 'Adam', 'Zelie', //
  'Simon', 'Juliette', 'Malo', 'Ines', 'Oscar', 'Romy', 'Basile',
];

/// Les URLs proposées, dans l'ordre d'affichage de la grille.
final avatarsProposes = <String>[
  for (final (decalage, (style, graines))
      in const [('notionists', _notionists), ('lorelei', _lorelei)].indexed)
    for (final (i, graine) in graines.indexed)
      urlAvatarDiceBear(style, graine, _fonds[(i + decalage * 3) % _fonds.length]),
];
