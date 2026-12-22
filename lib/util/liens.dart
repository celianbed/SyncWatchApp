// Les liens de syncwatch.fr, dans les deux sens : ceux que l'app envoie, et
// ceux qui l'ouvrent.
//
//   /u/{pseudo}         un profil (?i=1 : une invitation)
//   /s/{ref}  /f/{ref}  une série, un film (référence TMDB)
//   /c/{id}-{signature} une collection publique (lien fourni par l'API)
//
// Ces formes sont figées : l'API sert les pages (services/partage_service.py)
// et des liens déjà envoyés en dépendent. La page web ouvre aussi l'app par
// `syncwatch://u/pseudo`, quand iOS n'a pas pris le lien au passage.

const urlSite = 'https://syncwatch.fr';

String lienProfil(String pseudo, {bool invitation = false}) =>
    // un pseudo admet espaces et accents
    '$urlSite/u/${Uri.encodeComponent(pseudo)}${invitation ? '?i=1' : ''}';

/// [type] : « serie » ou « film », comme partout dans l'API.
String lienTitre(String type, int referenceTmdb) =>
    '$urlSite/${type == 'film' ? 'f' : 's'}/$referenceTmdb';

/// Ce qu'un lien reçu demande d'ouvrir.
sealed class LienRecu {
  const LienRecu();

  /// null si ce n'est pas un lien de SyncWatch, ou s'il est abîmé : un lien
  /// vient de l'extérieur, il peut contenir n'importe quoi.
  static LienRecu? lire(Uri uri) {
    final List<String> morceaux;
    try {
      morceaux = switch (uri.scheme) {
        'https' ||
        'http' when _hotes.contains(uri.host) => [...uri.pathSegments],
        'syncwatch' => [uri.host, ...uri.pathSegments],
        _ => const [],
      };
    } on ArgumentError {
      return null; // « %ZZ » : impossible à décoder
    } on FormatException {
      return null;
    }
    if (morceaux case [final cible, final cle] || [final cible, final cle, '']
        when cle.isNotEmpty) {
      return switch (cible) {
        'u' => LienProfil(cle, invitation: uri.queryParameters['i'] == '1'),
        's' => _titre('serie', cle),
        'f' => _titre('film', cle),
        'c' => _collection(cle),
        _ => null,
      };
    }
    return null;
  }

  static const _hotes = {'syncwatch.fr', 'www.syncwatch.fr'};

  static final _nombre = RegExp(r'^[0-9]{1,9}$');

  static LienRecu? _titre(String type, String cle) =>
      _nombre.hasMatch(cle) ? LienTitre(type, int.parse(cle)) : null;

  /// La signature ne sert qu'à la page web : dans l'app, on est connecté, et
  /// l'API vérifie elle-même que la collection est publique.
  static LienRecu? _collection(String cle) {
    final id = cle.split('-').first;
    return _nombre.hasMatch(id) ? LienCollection(int.parse(id)) : null;
  }
}

class LienProfil extends LienRecu {
  final String pseudo;

  /// L'app propose alors de suivre la personne dès l'ouverture.
  final bool invitation;
  const LienProfil(this.pseudo, {this.invitation = false});
}

class LienTitre extends LienRecu {
  final String type; // "serie" | "film"
  final int referenceTmdb;
  const LienTitre(this.type, this.referenceTmdb);
}

class LienCollection extends LienRecu {
  final int idCollection;
  const LienCollection(this.idCollection);
}
