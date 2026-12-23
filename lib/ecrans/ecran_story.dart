// Aperçu de l'image de story, puis partage.
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../api/client_api.dart';
import '../modeles/modeles.dart';
import '../services/partage.dart';
import '../widgets/chargeur_async.dart';
import '../widgets/fond_glace.dart';
import '../widgets/image_story.dart';
import '../widgets/verre.dart';
import 'ecran_epingles.dart';

class EcranStory extends StatefulWidget {
  final int idUtilisateur; // le sien : le profil est relu, toujours à jour
  const EcranStory({super.key, required this.idUtilisateur});

  @override
  State<EcranStory> createState() => _EcranStoryState();
}

class _EcranStoryState extends State<EcranStory> {
  final _cadre = GlobalKey();
  late Future<ProfilPublic> _profil = _charger();
  ui.Image? _lumiere;
  bool _envoi = false;

  // ignore : l'erreur est affichée par ChargeurAsync (cf. ecran_lien.dart)
  Future<ProfilPublic> _charger() => _lire()..ignore();

  Future<ProfilPublic> _lire() async {
    final profil = ProfilPublic.depuisJson(
      await api.get('/utilisateurs/${widget.idUtilisateur}')
          as Map<String, dynamic>,
    );
    // une image introuvable laisse sa place à un cadre gris : elle ne doit pas
    // empêcher de partager les autres
    await Future.wait([
      for (final url in ImageStory.images(profil))
        if (mounted)
          precacheImage(
            CachedNetworkImageProvider(url),
            context,
            onError: (_, _) {},
          ),
    ]);
    final lumiere = await peindreLumiere(
      profil.vitrine.affichePreferee,
      Portee.haut,
    );
    if (mounted) {
      _lumiere?.dispose();
      _lumiere = lumiere;
    } else {
      lumiere?.dispose();
    }
    return profil;
  }

  @override
  void dispose() {
    _lumiere?.dispose();
    super.dispose();
  }

  Future<void> _choisirPreferes(ProfilPublic profil) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EcranEpingles(epingles: profil.vitrine.epingles),
      ),
    );
    if (mounted) {
      setState(() {
        _profil = _charger();
      });
    }
  }

  Future<void> _partager() async {
    if (_envoi) return;
    setState(() => _envoi = true);
    try {
      final cadre =
          _cadre.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await cadre.toImage(pixelRatio: 3); // 1080 × 1920
      final octets = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await partagerImage(octets!.buffer.asUint8List());
    } catch (e) {
      debugPrint('Story : partage impossible ($e)');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('L’image n’a pas pu être créée.')),
        );
      }
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Ta story')),
      body: SafeArea(
        minimum: const EdgeInsets.only(bottom: 16),
        child: ChargeurAsync<ProfilPublic>(
          future: _profil,
          surReessayer: () => setState(() {
            _profil = _charger();
          }),
          enfant: (profil) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: FittedBox(
                        child: RepaintBoundary(
                          key: _cadre,
                          child: ImageStory(profil: profil, lumiere: _lumiere),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (profil.vitrine.epingles.vide) ...[
                  Text(
                    'Choisis tes préférés pour voir leurs affiches ici.',
                    style: typo.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                  TextButton(
                    onPressed: () => _choisirPreferes(profil),
                    child: const Text('Choisir mes préférés'),
                  ),
                ],
                BoutonPrincipalVerre(
                  libelle: 'Partager l’image',
                  surTap: _partager,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
