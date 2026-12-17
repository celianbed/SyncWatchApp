// Pagination du feed Découverte : sans fin, sans doublon, sans cul-de-sac.
import '../modeles/modeles.dart';

/// Donne la suite du feed, page de tendances après page de tendances.
///
/// Une page vide ne veut pas dire « fin » : l'API écarte les titres déjà
/// suivis, et une page peut n'avoir que ceux-là. L'API peut aussi lire
/// plusieurs pages d'un coup pour en remplir une : les titres déjà montrés
/// sont donc écartés ici. Au-delà de [pageMax] (TMDB ne sert pas plus loin),
/// on reprend à la page 1, et les redites redeviennent permises.
class FilExtraits {
  FilExtraits({required this.chargerPage, required int premierePage})
      : _prochaine = premierePage.clamp(1, pageMax);

  /// Appelle l'API ; peut lever ExceptionApi, que [suivants] laisse passer.
  final Future<List<ExtraitFeed>> Function(int page) chargerPage;

  /// Dernière page de tendances que l'API accepte.
  static const pageMax = 500;

  /// Pages lues au plus par appel à [suivants], avant de recommencer à zéro.
  static const essaisMax = 5;

  int _prochaine;
  final _vus = <String>{};

  int get prochainePage => _prochaine;

  /// Les prochains extraits jamais montrés. Ne rend une liste vide que si
  /// l'API n'a vraiment plus rien, même en repartant du début.
  Future<List<ExtraitFeed>> suivants() async {
    for (var tour = 0; tour < 2; tour++) {
      for (var essai = 0; essai < essaisMax; essai++) {
        final page = _prochaine;
        final items = await chargerPage(page);
        _prochaine = page >= pageMax ? 1 : page + 1;
        if (page >= pageMax) _vus.clear(); // un tour complet : redites permises
        final nouveaux = [
          for (final e in items)
            if (_vus.add('${e.type}:${e.referenceTmdb}')) e
        ];
        if (nouveaux.isNotEmpty) return nouveaux;
      }
      // Que des titres déjà vus ou des pages vides : on repart du début,
      // en acceptant de remontrer des titres plutôt que de s'arrêter.
      _vus.clear();
      _prochaine = 1;
    }
    return [];
  }
}
