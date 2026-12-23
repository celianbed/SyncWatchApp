// Extraits — feed vertical (façon Reels) des bandes-annonces des titres en
// tendance. Un seul lecteur YouTube partagé : on change de vidéo au swipe
// (loadVideoById) plutôt que d'instancier une WebView par page.
import 'dart:async';
import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../api/client_api.dart';
import '../modeles/modeles.dart';
import '../services/fil_extraits.dart';
import '../theme.dart';
import '../util/marges.dart';
import '../widgets/verre.dart';
import '../widgets/squelette.dart';
import '../widgets/affiche_tmdb.dart';
import '../widgets/garde_bande_annonce.dart';
import 'ecran_fiche_film.dart';
import 'ecran_fiche_serie.dart';

class EcranDecouverte extends StatefulWidget {
  /// Vrai quand l'onglet est affiché : le lecteur ne joue que dans ce cas.
  final bool actif;
  const EcranDecouverte({super.key, required this.actif});

  @override
  State<EcranDecouverte> createState() => _EcranDecouverteState();
}

class _EcranDecouverteState extends State<EcranDecouverte>
    with WidgetsBindingObserver {
  List<ExtraitFeed> _items = [];
  YoutubePlayerController? _controleur;
  StreamSubscription<YoutubePlayerValue>? _sousEtat;
  int _index = 0;
  bool _muet = true;
  bool _devant = true; // faux quand une fiche couvre le feed : la vidéo attend
  bool _pleinEcran = false; // téléphone couché : heure et batterie masquées
  bool _demarrageForce = false; // évite de relancer play en boucle sur une même vidéo
  bool _videoIndisponible = false; // trailer avec intégration bloquée (erreur YouTube)
  bool _chargement = false;
  String? _erreur;
  late FilExtraits _fil; // pagination : sans fin, sans doublon
  bool _suiteEnEchec = false; // la suite n'a pas pu être chargée : « Réessayer »
  int _generation = 0; // change à chaque rechargement complet du feed

  /// Les « tendances de la semaine » de TMDB ne bougent qu'une fois par
  /// semaine : démarrer toujours à la page 1 montrait les mêmes vingt titres
  /// pendant sept jours. On entre dans la liste au hasard.
  static const _pagesTendances = 20;
  final _premierePage = Random().nextInt(_pagesTendances) + 1;
  bool _chargeSuivant = false; // garde-fou : un seul préchargement à la fois
  final Set<String> _ajoutes = {}; // "type:reference" déjà suivis pendant la session

  /// Décide quand montrer le repli « Regarder sur YouTube » (erreur du
  /// lecteur, ou vidéo qui ne démarre jamais).
  late final _garde = GardeBandeAnnonce(surChangement: (indisponible) {
    if (mounted) setState(() => _videoIndisponible = indisponible);
  });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.actif) {
      _autoriserRotation(true);
      _charger();
    }
  }

  /// L'app est verrouillée en portrait (cf. main.dart) : seul le feed le
  /// déverrouille, pour qu'une bande-annonce puisse passer en plein écran.
  /// Le verrou revient dès qu'on quitte l'onglet, sinon la fiche suivante
  /// s'ouvrirait en paysage sans avoir été dessinée pour.
  void _autoriserRotation(bool oui) {
    SystemChrome.setPreferredOrientations(oui
        ? const [
            DeviceOrientation.portraitUp,
            DeviceOrientation.landscapeLeft,
            DeviceOrientation.landscapeRight,
          ]
        : const [DeviceOrientation.portraitUp]);
  }

  @override
  void didUpdateWidget(EcranDecouverte ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.actif == widget.actif) return;
    _autoriserRotation(widget.actif && _devant);
    if (widget.actif) {
      if (_items.isEmpty && !_chargement) {
        _charger(); // chargement paresseux : à la première ouverture de l'onglet
      } else {
        _reprendre();
      }
    } else {
      _controleur?.pauseVideo(); // onglet quitté : on met en pause
      _garde.suspendre();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState etat) {
    if (etat != AppLifecycleState.resumed) {
      _controleur?.pauseVideo();
      _garde.suspendre();
    } else {
      _reprendre();
    }
  }

  /// Relance la vidéo au retour sur l'onglet, dans l'app ou d'une fiche. Ne se
  /// fie pas à l'état du lecteur : il est forcément en pause, c'est nous qui
  /// l'y avons mis.
  void _reprendre() {
    if (!widget.actif || !_devant || _courant == null) return;
    _controleur?.playVideo();
    _garde.reprendre();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Couché, la bande-annonce prend tout l'écran : l'heure et la batterie
    // s'effacent, puis reviennent quand on redresse le téléphone.
    final couche =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    if (couche != _pleinEcran) {
      _pleinEcran = couche;
      SystemChrome.setEnabledSystemUIMode(
          couche ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
    }
    // Une fiche s'ouvre par-dessus, depuis le feed, une notification ou un
    // lien : la vidéo se tait, et l'écran reste droit (les fiches ne sont
    // dessinées que pour le portrait). Tout repart quand elle se ferme.
    final devant = ModalRoute.isCurrentOf(context) ?? true;
    if (devant == _devant) return;
    _devant = devant;
    if (!widget.actif) return;
    _autoriserRotation(devant);
    if (devant) {
      _reprendre();
    } else {
      _controleur?.pauseVideo();
      _garde.suspendre();
    }
  }

  @override
  void dispose() {
    _autoriserRotation(false);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    WidgetsBinding.instance.removeObserver(this);
    _garde.dispose();
    _sousEtat?.cancel();
    _controleur?.close();
    super.dispose();
  }

  /// Suit l'état réel du lecteur : détecte les vidéos non intégrables, et force
  /// le démarrage si le lecteur reste « cued ».
  void _surEtatLecteur(YoutubePlayerValue valeur) {
    _garde.surValeur(valeur);
    final etat = valeur.playerState;

    // Coup de pouce : certains WKWebView chargent la vidéo en pause (cued) malgré
    // autoPlay. Dès qu'elle est prête et que l'onglet est actif, on lance.
    if (!_demarrageForce &&
        widget.actif &&
        (etat == PlayerState.cued || etat == PlayerState.unStarted)) {
      _demarrageForce = true;
      _controleur?.playVideo();
      if (_muet) _controleur?.mute();
    }
  }

  Future<void> _charger() async {
    setState(() {
      _chargement = true;
      _erreur = null;
    });
    try {
      final fil =
          FilExtraits(chargerPage: _chargerPage, premierePage: _premierePage);
      final items = await fil.suivants();
      if (!mounted) return;
      _sousEtat?.cancel();
      _controleur?.close();
      final ctrl = items.isEmpty
          ? null
          : YoutubePlayerController.fromVideoId(
              videoId: items.first.cleYoutube,
              autoPlay: widget.actif,
              params: const YoutubePlayerParams(
                showControls: false,
                showFullscreenButton: false,
                mute: true, // démarrage muet = autoplay fiable ; l'utilisateur active le son
                enableCaption: false,
                loop: false,
                // origin: null → aucun param origin. La vraie origine est le
                // serveur local 127.0.0.1 (cf. patch de la lib) : on reproduit
                // exactement le test navigateur qui fonctionne.
                origin: null,
              ),
            );
      _sousEtat = ctrl?.stream.listen(_surEtatLecteur);
      setState(() {
        _items = items;
        _generation++;
        _fil = fil;
        _suiteEnEchec = false;
        _controleur = ctrl;
        _index = 0;
        _demarrageForce = false;
        _videoIndisponible = false;
        _chargement = false;
      });
      if (ctrl != null) _garde.nouvelleVideo(actif: widget.actif);
    } on ExceptionApi catch (e) {
      if (!mounted) return;
      setState(() {
        _erreur = e.message;
        _chargement = false;
      });
    }
  }

  /// Récupère une page du feed (bandes-annonces des tendances).
  Future<List<ExtraitFeed>> _chargerPage(int page) async {
    final donnees =
        await api.get('/decouverte/extraits', params: {'page': '$page'}) as List;
    return [
      for (final e in donnees) ExtraitFeed.depuisJson(e as Map<String, dynamic>)
    ];
  }

  /// L'extrait affiché, ou null sur la page de chargement en bout de feed.
  ExtraitFeed? get _courant => _index < _items.length ? _items[_index] : null;

  /// Précharge la suite et l'ajoute au feed (scroll infini). Un échec n'est
  /// pas silencieux : la page de bout de feed propose de réessayer, sinon on
  /// restait bloqué sur la dernière vidéo, sans swipe pour relancer.
  Future<void> _chargerSuivant() async {
    if (_chargeSuivant) return;
    _chargeSuivant = true;
    if (_suiteEnEchec) setState(() => _suiteEnEchec = false);
    var attendue = false; // l'utilisateur attend sur la page de chargement
    try {
      final nouveaux = await _fil.suivants();
      if (!mounted) return;
      attendue = _index >= _items.length && nouveaux.isNotEmpty;
      setState(() {
        _items = [..._items, ...nouveaux];
        _suiteEnEchec = nouveaux.isEmpty;
      });
    } on ExceptionApi {
      if (mounted) setState(() => _suiteEnEchec = true);
    } finally {
      _chargeSuivant = false;
    }
    // la page de chargement est devenue un extrait : on lance sa vidéo
    if (attendue && mounted) _changerPage(_index);
  }

  void _changerPage(int i) {
    setState(() {
      _index = i;
      _videoIndisponible = false;
    });
    if (i >= _items.length) {
      // page de chargement : rien à lire en attendant la suite
      _controleur?.pauseVideo();
      _garde.nouvelleVideo(actif: false);
      _chargerSuivant();
      return;
    }
    _demarrageForce = false; // nouvelle vidéo → un nouveau coup de pouce autorisé
    // Le contrôleur garde l'erreur de la vidéo précédente jusqu'à ce qu'une
    // vidéo joue : on l'efface, sinon elle déciderait du sort de la suivante.
    _controleur?.update(error: YoutubeError.none);
    _garde.nouvelleVideo(actif: widget.actif);
    _controleur?.loadVideoById(videoId: _items[i].cleYoutube);
    if (_muet) _controleur?.mute(); // loadVideoById peut réactiver le son
    _controleur?.playVideo(); // reprend après une pause sur la page de chargement
    // feed infini : précharge la suite quand on approche de la fin
    if (i >= _items.length - 3) _chargerSuivant();
  }

  Future<void> _ouvrirYoutube(String cle) async {
    final uri = Uri.parse('https://www.youtube.com/watch?v=$cle');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) _message("Impossible d'ouvrir YouTube.");
    }
  }

  void _basculerSon() {
    setState(() => _muet = !_muet);
    _muet ? _controleur?.mute() : _controleur?.unMute();
  }

  Future<void> _suivre(ExtraitFeed e) async {
    final cle = '${e.type}:${e.referenceTmdb}';
    final chemin = e.estSerie
        ? '/series/${e.referenceTmdb}/suivre'
        : '/films/${e.referenceTmdb}/suivre';
    setState(() => _ajoutes.add(cle)); // optimiste : le bouton bascule tout de suite
    try {
      await api.post(chemin);
      // sans statut, l'API range série comme film dans « À voir »
      _message(e.estSerie
          ? 'Ajoutée à ta liste « À voir »'
          : 'Ajouté à ta liste « À voir »');
    } on ExceptionApi catch (ex) {
      if (!mounted) return;
      if (ex.code == 409) {
        _message('Déjà dans ta liste'); // déjà suivi = objectif atteint
      } else {
        setState(() => _ajoutes.remove(cle)); // rollback
        _message(ex.message);
      }
    }
  }

  void _ouvrirFiche(ExtraitFeed e) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => e.estSerie
          ? EcranFicheSerie(referenceTmdb: e.referenceTmdb)
          : EcranFicheFilm(referenceTmdb: e.referenceTmdb),
    ));
  }

  void _message(String texte) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texte)));
  }

  @override
  Widget build(BuildContext context) {
    if (_chargement) return const _SqueletteExtrait();

    // Paysage : la bande-annonce prend tout l'écran, sans les surcouches ni la
    // barre d'onglets — c'est le geste attendu quand on tourne le téléphone.
    final paysage =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    if (_erreur != null) {
      return _Erreur(message: _erreur!, surReessayer: _charger);
    }
    if (_items.isEmpty) {
      return const _MessageVide();
    }
    final courant = _courant;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: paysage ? Colors.black : CouleursSW.fond),
        // Lecteur unique, centré, non interactif : tous les gestes vont au
        // PageView. Il garde la même place dans les deux sens : déplacé, il
        // serait recréé, la page YouTube rechargée et la vidéo arrêtée.
        Center(
          child: IgnorePointer(
            child: YoutubePlayer(controller: _controleur!, aspectRatio: 16 / 9),
          ),
        ),
        // Les surcouches restent toujours dans la pile, vides au besoin : en
        // insérer une avant le PageView le décalait, Flutter le recréait et le
        // feed repartait au premier extrait dès qu'une vidéo était indisponible.
        // Vidéo non intégrable : on masque le lecteur cassé par l'affiche du titre.
        Positioned.fill(
          child: IgnorePointer(
            child: _videoIndisponible && courant != null
                ? _FondIndisponible(extrait: courant)
                : const SizedBox.shrink(),
          ),
        ),
        // Couché, rien par-dessus la vidéo : un tap coupe ou remet le son, le
        // reste attend le retour à la verticale.
        if (paysage)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _basculerSon,
            child: courant == null
                ? const ColoredBox(
                    color: Colors.black,
                    child: Center(child: CircularProgressIndicator()),
                  )
                : null,
          )
        else
          PageView.builder(
            // garde la position si le feed est reconstruit (rotation…) ; la
            // génération change à chaque rechargement complet, qui repart en haut
            key: PageStorageKey('extraits-$_generation'),
            scrollDirection: Axis.vertical,
            onPageChanged: _changerPage,
            // une page de plus en bout de feed : chargement, ou « Réessayer »
            itemCount: _items.length + 1,
            itemBuilder: (context, i) {
              if (i == _items.length) {
                return _PageSuite(echec: _suiteEnEchec, surReessayer: _chargerSuivant);
              }
              final e = _items[i];
              return _PageInfos(
                extrait: e,
                deja: _ajoutes.contains('${e.type}:${e.referenceTmdb}'),
                surTap: _basculerSon, // tap = couper/remettre le son (la vidéo reste en lecture)
                surSuivre: () => _suivre(e),
                surDetail: () => _ouvrirFiche(e),
              );
            },
          ),
        // Repli quand la bande-annonce refuse l'intégration : ouvrir sur YouTube.
        Align(
          alignment: const Alignment(0, -0.2),
          child: _videoIndisponible && courant != null
              ? _RepliYoutube(
                  surOuvrir: () => _ouvrirYoutube(courant.cleYoutube),
                )
              : const SizedBox.shrink(),
        ),
        // Bouton son en haut à droite (au-dessus du PageView → cliquable).
        if (!paysage)
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(12),
                // verre clair d'iOS 26 : la vidéo se voit à travers
                child: verreNatif
                    ? BoutonVideoVerre(
                        symbole:
                            _muet ? 'speaker.slash.fill' : 'speaker.wave.2.fill',
                        libelle: _muet ? 'Activer le son' : 'Couper le son',
                        surTap: _basculerSon,
                      )
                    : _BoutonRond(
                        icone: _muet
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        surTap: _basculerSon,
                      ),
              ),
            ),
          ),
      ],
    );
  }
}

class _PageInfos extends StatelessWidget {
  final ExtraitFeed extrait;
  final bool deja;
  final VoidCallback surTap;
  final VoidCallback surSuivre;
  final VoidCallback surDetail;

  const _PageInfos({
    required this.extrait,
    required this.deja,
    required this.surTap,
    required this.surSuivre,
    required this.surDetail,
  });

  String get _meta => [
        if (extrait.annee != null) '${extrait.annee}',
        extrait.estSerie ? 'Série' : 'Film',
      ].join('  ·  ');

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: surTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          Container(
            // au-dessus de la barre d'onglets flottante, qui couvrait les boutons
            padding: sousLaBarre(context, const EdgeInsets.fromLTRB(20, 40, 20, 24)),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x000D1424), Color(0xE60D1424), CouleursSW.fond],
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(extrait.titre,
                    style: typo.headlineMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 6),
                Text.rich(
                  TextSpan(text: _meta, children: [
                    if (extrait.noteMoyenne case final note?) ...[
                      const TextSpan(text: '  ·  '),
                      const TextSpan(
                          text: '★ ',
                          style: TextStyle(color: CouleursSW.etoile)),
                      TextSpan(text: note.toStringAsFixed(1)),
                    ],
                  ]),
                  style: typo.bodySmall,
                ),
                if (extrait.apercu != null) ...[
                  const SizedBox(height: 10),
                  Text(extrait.apercu!,
                      style: typo.bodySmall,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: deja ? null : surSuivre,
                        // fait : le bouton s'éteint, comme sur les fiches
                        style: ElevatedButton.styleFrom(
                          disabledBackgroundColor: CouleursSW.glaceActive,
                          disabledForegroundColor: CouleursSW.texte,
                        ),
                        icon: Icon(deja
                            ? Icons.check_rounded
                            : Icons.add_rounded),
                        label: Text(deja
                            ? 'Ajouté'
                            : (extrait.estSerie ? 'Suivre' : 'À voir')),
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      onPressed: surDetail,
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48)),
                      icon: const Icon(Icons.info_outline_rounded),
                      label: const Text('Détail'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BoutonRond extends StatelessWidget {
  final IconData icone;
  final VoidCallback surTap;
  const _BoutonRond({required this.icone, required this.surTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.45),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: surTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icone, color: Colors.white, size: 22),
        ),
      ),
    );
  }
}

/// Fond affiché à la place d'une bande-annonce non intégrable : l'affiche du
/// titre, assombrie, pour que l'écran reste soigné plutôt que « cassé ».
class _FondIndisponible extends StatelessWidget {
  final ExtraitFeed extrait;
  const _FondIndisponible({required this.extrait});

  @override
  Widget build(BuildContext context) {
    final url =
        urlImageTmdb(extrait.imageDeFond ?? extrait.affiche, largeur: 780);
    if (url == null) return const ColoredBox(color: CouleursSW.fond);
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      color: Colors.black.withValues(alpha: 0.45),
      colorBlendMode: BlendMode.darken,
      errorWidget: (_, _, _) => const ColoredBox(color: CouleursSW.fond),
    );
  }
}

/// Bouton de repli : ouvre la bande-annonce dans l'app YouTube.
class _RepliYoutube extends StatelessWidget {
  final VoidCallback surOuvrir;
  const _RepliYoutube({required this.surOuvrir});

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.videocam_off_outlined,
            color: Colors.white70, size: 40),
        const SizedBox(height: 10),
        Text('Impossible de lire cette bande-annonce ici',
            style: typo.bodySmall?.copyWith(color: Colors.white),
            textAlign: TextAlign.center),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: surOuvrir,
          icon: const Icon(Icons.smart_display_outlined),
          label: const Text('Regarder sur YouTube'),
        ),
      ],
    );
  }
}

/// Dernière page du feed, le temps que la suite arrive. Opaque : elle cache
/// le lecteur, en pause derrière.
class _PageSuite extends StatelessWidget {
  final bool echec;
  final VoidCallback surReessayer;
  const _PageSuite({required this.echec, required this.surReessayer});

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return ColoredBox(
      color: CouleursSW.fond,
      child: Center(
        child: echec
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('La suite n’a pas chargé.',
                      style: typo.bodyMedium, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(
                      onPressed: surReessayer, child: const Text('Réessayer')),
                ],
              )
            : const CircularProgressIndicator(),
      ),
    );
  }
}

class _MessageVide extends StatelessWidget {
  const _MessageVide();

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.movie_outlined,
                size: 48, color: CouleursSW.texteSecondaire),
            const SizedBox(height: 16),
            Text('Pas d’extraits pour le moment.',
                style: typo.bodyMedium, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _Erreur extends StatelessWidget {
  final String message;
  final VoidCallback surReessayer;
  const _Erreur({required this.message, required this.surReessayer});

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded,
                size: 44, color: CouleursSW.texteSecondaire),
            const SizedBox(height: 12),
            Text(message, style: typo.bodyMedium, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: surReessayer,
              icon: const Icon(Icons.refresh),
              label: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ossature du feed pendant le chargement : l'écran est occupé par une seule
/// vidéo, un disque au milieu du noir ne dit rien de ce qui arrive.
class _SqueletteExtrait extends StatelessWidget {
  const _SqueletteExtrait();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: CouleursSW.fond),
        const Center(
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Squelette(hauteur: double.infinity, rayon: 0),
          ),
        ),
        // les informations du titre, en bas, comme sur une vraie carte
        Positioned(
          left: 24,
          right: 24,
          bottom: 40 + MediaQuery.paddingOf(context).bottom,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: const [
              Squelette.ligne(largeur: 200, hauteur: 20),
              SizedBox(height: 10),
              Squelette.ligne(largeur: 120),
              SizedBox(height: 18),
              Squelette(largeur: 150, hauteur: 40, rayon: 20),
            ],
          ),
        ),
      ],
    );
  }
}
