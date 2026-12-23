// Bouton « Bande-annonce » des fiches série et film.
//
// La clé YouTube vient de l'API, qui applique le même classement que le feed
// « Extraits » (Trailer avant Teaser, officiel avant amateur, VF avant VO) :
// les deux montrent ainsi la même vidéo pour un titre donné.
//
// Le bouton ne s'affiche pas tant que la clé n'est pas connue : proposer une
// bande-annonce puis annoncer qu'il n'y en a pas serait pire que se taire.
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../api/client_api.dart';
import '../theme.dart';
import 'garde_bande_annonce.dart';

class BoutonBandeAnnonce extends StatefulWidget {
  /// « series » ou « films » — le segment de l'API.
  final String type;
  final int referenceTmdb;
  final String titre;

  const BoutonBandeAnnonce({
    super.key,
    required this.type,
    required this.referenceTmdb,
    required this.titre,
  });

  @override
  State<BoutonBandeAnnonce> createState() => _BoutonBandeAnnonceState();
}

class _BoutonBandeAnnonceState extends State<BoutonBandeAnnonce> {
  String? _cle;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    try {
      final donnees = await api
          .get('/${widget.type}/${widget.referenceTmdb}/bande-annonce');
      if (mounted) {
        setState(() => _cle = (donnees as Map<String, dynamic>)['cle_youtube']
            as String?);
      }
    } on ExceptionApi {
      // 404 = ce titre n'a pas de bande-annonce ; le bouton reste absent
    }
  }

  void _ouvrir() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FeuilleLecteur(cle: _cle!, titre: widget.titre),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_cle == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: OutlinedButton.icon(
        onPressed: _ouvrir,
        icon: const Icon(Icons.play_circle_outline, size: 20),
        label: const Text('Bande-annonce'),
      ),
    );
  }
}

/// Le lecteur, dans une feuille qu'on referme d'un geste. Le contrôleur est
/// créé et détruit ici : sortir de la feuille arrête la lecture, sans quoi le
/// son continuerait derrière la fiche.
class _FeuilleLecteur extends StatefulWidget {
  final String cle;
  final String titre;

  const _FeuilleLecteur({required this.cle, required this.titre});

  @override
  State<_FeuilleLecteur> createState() => _FeuilleLecteurState();
}

class _FeuilleLecteurState extends State<_FeuilleLecteur> {
  late final YoutubePlayerController _controleur;
  bool _indisponible = false;

  /// Vidéo refusée par YouTube, ou qui ne démarre jamais : comme dans le feed.
  late final _garde = GardeBandeAnnonce(surChangement: (indisponible) {
    if (mounted) setState(() => _indisponible = indisponible);
  });

  @override
  void initState() {
    super.initState();
    _controleur = YoutubePlayerController.fromVideoId(
      videoId: widget.cle,
      autoPlay: true,
      params: const YoutubePlayerParams(
        showFullscreenButton: true,
        enableCaption: false,
        // origin: null → aucun param origin. La vraie origine est le serveur
        // local de la lib (cf. vendor/youtube_player_iframe).
        origin: null,
      ),
    );
    _controleur.stream.listen(_garde.surValeur);
    _garde.nouvelleVideo(actif: true);
  }

  @override
  void dispose() {
    _garde.dispose();
    _controleur.close();
    super.dispose();
  }

  /// Secours : certaines vidéos refusent de jouer intégrées (choix de l'ayant
  /// droit, contrôle anti-robot de YouTube…), parfois sans renvoyer d'erreur.
  /// L'app YouTube, elle, les lit toujours. C'est la seule sortie vers YouTube,
  /// et elle n'est proposée que dans ce cas : sous une vidéo qui marche, on
  /// touchait le bouton sans le vouloir.
  Future<void> _ouvrirYoutube() async {
    final uri = Uri.parse('https://www.youtube.com/watch?v=${widget.cle}');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text("Impossible d'ouvrir YouTube.")));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(widget.titre,
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: CouleursSW.texte),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              // le lecteur reste dessous : une vidéo lente finit par jouer, et
              // le message s'efface
              child: Stack(
                children: [
                  YoutubePlayer(controller: _controleur, aspectRatio: 16 / 9),
                  if (_indisponible)
                    Positioned.fill(
                      child: ColoredBox(
                        color: CouleursSW.fond,
                        child: Center(
                          child: Text(
                              'Impossible de lire cette bande-annonce ici',
                              style: Theme.of(context).textTheme.bodySmall,
                              textAlign: TextAlign.center),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (_indisponible)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _ouvrirYoutube,
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('Ouvrir dans YouTube'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
