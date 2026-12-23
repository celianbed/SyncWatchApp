// Le fond de l'app. Chaque page est peinte en bleu nuit par le thème, avec une
// lumière froide qui tombe du haut. Les écrans qui montrent un titre y ajoutent
// les couleurs de son affiche ([LumiereAffiche]).
//
// Rien ne défile : les cartes translucides passent devant la lumière.
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme.dart';
import 'affiche_tmdb.dart';

/// La transition d'iOS, avec le fond posé sous chaque page.
class PageGlace extends CupertinoPageTransitionsBuilder {
  const PageGlace();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => super.buildTransitions(
    route,
    context,
    animation,
    secondaryAnimation,
    CustomPaint(painter: const BleuNuit(), child: child),
  );
}

/// La même sur Android, avec la transition du système : son geste de retour
/// laisse voir la page d'avant.
class PageGlaceAndroid extends PredictiveBackPageTransitionsBuilder {
  const PageGlaceAndroid();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => super.buildTransitions(
    route,
    context,
    animation,
    secondaryAnimation,
    CustomPaint(painter: const BleuNuit(), child: child),
  );
}

/// Le bleu nuit de l'app et sa lumière froide.
class BleuNuit extends CustomPainter {
  const BleuNuit();

  @override
  void paint(Canvas canvas, Size taille) {
    final zone = Offset.zero & taille;
    const lueur = Color(0xFFA9BDE0);
    canvas
      ..drawRect(zone, Paint()..color = CouleursSW.fond)
      ..drawRect(
        zone,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-.5, -1.15),
            radius: 1.8,
            colors: [
              lueur.withValues(alpha: .17),
              lueur.withValues(alpha: .065),
              lueur.withValues(alpha: 0),
            ],
            stops: const [0, .45, 1],
          ).createShader(zone),
      );
  }

  @override
  bool shouldRepaint(BleuNuit ancien) => false;
}

/// Le bord d'une carte : une arête claire en haut à gauche, qui s'efface.
class AreteGlace extends RoundedRectangleBorder {
  const AreteGlace({super.borderRadius});

  // les boutons recopient leur forme : sans cela, ils perdraient l'arête
  @override
  AreteGlace copyWith({BorderSide? side, BorderRadiusGeometry? borderRadius}) =>
      AreteGlace(borderRadius: borderRadius ?? this.borderRadius);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final forme = borderRadius.resolve(textDirection).toRRect(rect);
    canvas.drawRRect(
      forme.deflate(.4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x42FFFFFF), Color(0x12FFFFFF), Color(0x1EFFFFFF)],
          stops: [0, .55, 1],
        ).createShader(rect),
    );
  }
}

/// Jusqu'où descendent les couleurs de l'affiche : leur force, du haut de
/// l'écran (0) au bas (1).
enum Portee {
  /// Accueil, profil : elles tombent du haut et se perdent à mi-écran.
  haut([.55, .45, .25, .08, 0], [0, .18, .38, .56, .72]),

  /// Fiche d'un titre : elles baignent toute la page.
  page([.38, .38, .26, .06], [0, .28, .6, 1]);

  const Portee(this._forces, this._arrets);
  final List<double> _forces;
  final List<double> _arrets;

  double force(double y) {
    for (var i = 1; i < _arrets.length; i++) {
      if (y > _arrets[i]) continue;
      final t = (y - _arrets[i - 1]) / (_arrets[i] - _arrets[i - 1]);
      return _forces[i - 1] + t * (_forces[i] - _forces[i - 1]);
    }
    return _forces.last;
  }
}

/// Pose [child] sur les couleurs d'une affiche, vue à travers un verre dépoli.
/// Sans affiche, ou si elle ne se charge pas, il reste le fond de la page.
class LumiereAffiche extends StatelessWidget {
  final String? chemin;
  final Portee portee;
  final Widget child;

  const LumiereAffiche({
    super.key,
    required this.chemin,
    this.portee = Portee.haut,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 700),
        child: chemin == null || chemin!.isEmpty
            ? null
            : _Couleurs(chemin!, portee, key: ValueKey(chemin)),
      ),
      child,
    ],
  );
}

/// La même, quand le titre est encore en route : la lumière arrive avec lui.
class LumiereAttendue<T> extends StatelessWidget {
  final Future<T>? source;
  final String? Function(T) affiche;
  final Portee portee;
  final Widget child;

  const LumiereAttendue({
    super.key,
    required this.source,
    required this.affiche,
    this.portee = Portee.haut,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: source,
    builder: (_, instantane) => LumiereAffiche(
      chemin: switch (instantane.data) {
        final T donnees => affiche(donnees),
        _ => null,
      },
      portee: portee,
      child: child,
    ),
  );
}

class _Couleurs extends StatefulWidget {
  final String chemin;
  final Portee portee;
  const _Couleurs(this.chemin, this.portee, {super.key});

  @override
  State<_Couleurs> createState() => _CouleursState();
}

class _CouleursState extends State<_Couleurs> {
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    _peindre();
  }

  Future<void> _peindre() async {
    final image = await peindreLumiere(widget.chemin, widget.portee);
    if (!mounted) {
      image?.dispose();
    } else if (image != null) {
      setState(() => _image = image);
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: _image == null ? 0 : 1,
    duration: const Duration(milliseconds: 500),
    child: LumierePeinte(_image),
  );
}

/// Une lumière déjà peinte, étirée sur la place disponible.
class LumierePeinte extends StatelessWidget {
  final ui.Image? image;
  const LumierePeinte(this.image, {super.key});

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: RawImage(
      image: image,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
    ),
  );
}

/// Peint une fois pour toutes les couleurs floutées d'une affiche : refaire le
/// flou à chaque image ferait ramer le défilement. Rend null si l'affiche ne se
/// charge pas.
Future<ui.Image?> peindreLumiere(String? chemin, Portee portee) async {
  final url = urlImageTmdb(chemin, largeur: 300);
  if (url == null) return null;
  final affiche = await _charger(url);
  if (affiche == null) return null;

  final apercu = await _flouter(affiche.image, const Size(26, 56));
  final pixels = await apercu.toByteData();
  apercu.dispose();
  if (pixels == null) {
    affiche.dispose();
    return null;
  }
  final forces = forcesLisibles(pixels.buffer.asUint8List(), 26, portee);

  // un point par point d'écran : plus petite, l'image étirée montre une trame
  const zone = Rect.fromLTWH(0, 0, 390, 845);
  final floue = await _flouter(affiche.image, zone.size);
  affiche.dispose();
  final image = await _dessiner(zone.size, (toile) {
    toile
      ..drawImage(floue, Offset.zero, Paint())
      ..drawRect(
        zone,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [for (final f in forces) Colors.black.withValues(alpha: f)],
            stops: [
              for (var i = 0; i < forces.length; i++) i / (forces.length - 1),
            ],
          ).createShader(zone),
      );
  });
  floue.dispose();
  return image;
}

/// La force des couleurs, rangée par rangée, baissée là où l'affiche est si
/// claire que les textes gris s'y perdraient. [rgba] : l'affiche déjà floutée.
@visibleForTesting
List<double> forcesLisibles(Uint8List rgba, int largeur, Portee portee) {
  // les textes gris gardent un contraste de 5,5, et de 4,5 sur une carte
  const maximum = .05;
  // le bleu nuit, là où sa lumière froide est la plus forte
  const nuit = Color(0xFF273144);
  final hauteur = rgba.length ~/ (4 * largeur);
  return [
    for (var y = 0; y < hauteur; y++)
      () {
        var force = portee.force(y / (hauteur - 1));
        for (var x = 0; x < largeur; x++) {
          final i = 4 * (y * largeur + x);
          final teinte = Color.fromARGB(255, rgba[i], rgba[i + 1], rgba[i + 2]);
          while (force > 0 &&
              Color.lerp(nuit, teinte, force)!.computeLuminance() > maximum) {
            force -= .01;
          }
        }
        return force < 0 ? 0.0 : force;
      }(),
  ];
}

Future<ui.Image> _flouter(ui.Image affiche, Size taille) =>
    _dessiner(taille, (toile) {
      final flou = taille.width * .146; // 57 points sur un écran de 390
      toile.saveLayer(
        Offset.zero & taille,
        Paint()
          ..imageFilter = ui.ImageFilter.blur(
            sigmaX: flou,
            sigmaY: flou,
            tileMode: TileMode.mirror,
          )
          // des couleurs plus franches, et des blancs assombris
          ..colorFilter = const ColorFilter.matrix([
            1.04, -.29, -.05, 0, 0, //
            -.11, .86, -.05, 0, 0,
            -.11, -.29, 1.10, 0, 0,
            0, 0, 0, 1, 0,
          ]),
      );
      paintImage(
        canvas: toile,
        rect: Offset.zero & taille,
        image: affiche,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
      );
      toile.restore();
    });

Future<ui.Image> _dessiner(Size taille, void Function(Canvas) peindre) async {
  final carnet = ui.PictureRecorder();
  peindre(Canvas(carnet, Offset.zero & taille));
  final dessin = carnet.endRecording();
  final image = await dessin.toImage(
    taille.width.toInt(),
    taille.height.toInt(),
  );
  dessin.dispose();
  return image;
}

Future<ImageInfo?> _charger(String url) {
  final fini = Completer<ImageInfo?>();
  final flux = CachedNetworkImageProvider(
    url,
  ).resolve(ImageConfiguration.empty);
  late final ImageStreamListener ecoute;
  void finir(ImageInfo? info) {
    flux.removeListener(ecoute);
    if (fini.isCompleted) {
      info?.dispose();
    } else {
      fini.complete(info);
    }
  }

  ecoute = ImageStreamListener(
    (info, _) => finir(info),
    onError: (_, _) => finir(null),
  );
  flux.addListener(ecoute);
  return fini.future;
}
