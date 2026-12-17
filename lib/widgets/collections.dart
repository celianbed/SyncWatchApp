// Collections : listes de séries et de films de l'utilisateur.
// Couverture en collage, bannière en éventail, carte, rangée horizontale,
// feuille « Ajouter à une collection » (depuis une fiche) et feuille de
// création / modification.
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../api/client_api.dart';
import '../modeles/modeles.dart';
import '../theme.dart';
import 'affiche_tmdb.dart';
import 'squelette.dart';

// --- couverture -----------------------------------------------------------------

/// Collage des affiches de la collection, dans l'ordre de ses titres : c'est en
/// réordonnant les titres qu'on choisit sa couverture. L'API en envoie 9 au
/// plus ; la grille n'en pose que ce qu'il faut pour rester pleine.
class CouvertureCollection extends StatelessWidget {
  final List<String> affiches;
  final double largeur;
  final double hauteur;
  final double rayon;

  const CouvertureCollection({
    super.key,
    required this.affiches,
    required this.largeur,
    double? hauteur,
    this.rayon = 12,
  }) : hauteur = hauteur ?? largeur;

  /// Combien d'affiches la grille pose pour [disponibles] : 1, 2, 3, 4 (2×2),
  /// 6 (3×2) ou 9 (3×3). 6 cases sur un carré donnent le format des affiches.
  static int nombrePose(int disponibles) => switch (disponibles) {
        <= 3 => disponibles,
        4 || 5 => 4,
        6 || 7 || 8 => 6,
        _ => 9,
      };

  @override
  Widget build(BuildContext context) {
    final poses = affiches.take(nombrePose(affiches.length)).toList();
    return ClipRRect(
      borderRadius: BorderRadius.circular(rayon),
      child: SizedBox(
        width: largeur,
        height: hauteur,
        child: ColoredBox(
          color: CouleursSW.fond,
          child: poses.isEmpty ? const _CouvertureVide() : _grille(poses),
        ),
      ),
    );
  }

  Widget _grille(List<String> a) {
    // un filet de fond entre les affiches : le collage se lit comme un tout
    const ecart = SizedBox(width: 1.5, height: 1.5);
    Widget rangee(List<String> chemins) => Expanded(
          child: Row(children: [
            for (var i = 0; i < chemins.length; i++) ...[
              if (i > 0) ecart,
              Expanded(child: _Case(chemins[i])),
            ],
          ]),
        );
    Widget grille(int colonnes) => Column(children: [
          for (var r = 0; r * colonnes < a.length; r++) ...[
            if (r > 0) ecart,
            rangee(a.sublist(r * colonnes, (r + 1) * colonnes)),
          ],
        ]);

    return switch (a.length) {
      1 => _Case(a[0]),
      2 => Row(children: [
          Expanded(child: _Case(a[0])),
          ecart,
          Expanded(child: _Case(a[1])),
        ]),
      // la première en grand, les deux suivantes empilées
      3 => Row(children: [
          Expanded(child: _Case(a[0])),
          ecart,
          Expanded(
            child: Column(children: [
              Expanded(child: _Case(a[1])),
              ecart,
              Expanded(child: _Case(a[2])),
            ]),
          ),
        ]),
      4 => grille(2),
      _ => grille(3),
    };
  }
}

class _Case extends StatelessWidget {
  final String chemin;
  const _Case(this.chemin);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, c) => AfficheTmdb(
            chemin: chemin,
            largeur: c.maxWidth,
            hauteur: c.maxHeight,
            rayon: 0,
            // une petite case n'a pas besoin de l'affiche en grand
            largeurTmdb: c.maxWidth > 120 ? 342 : 185),
      );
}

class _CouvertureVide extends StatelessWidget {
  const _CouvertureVide();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [CouleursSW.accent.withValues(alpha: .35), CouleursSW.surface],
        ),
      ),
      child: LayoutBuilder(
        builder: (_, c) => Center(
          child: Icon(Icons.collections_bookmark_outlined,
              size: math.min(c.maxWidth, c.maxHeight) * .32,
              color: CouleursSW.texte.withValues(alpha: .7)),
        ),
      ),
    );
  }
}

/// En-tête de l'écran d'une collection : le collage flouté en fond, et les
/// affiches en éventail par-dessus.
class BanniereCollection extends StatelessWidget {
  final List<String> affiches;
  const BanniereCollection({super.key, required this.affiches});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (_, c) {
      return Stack(
        fit: StackFit.expand,
        children: [
          if (affiches.isEmpty)
            const _CouvertureVide()
          else
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
              child: CouvertureCollection(
                  affiches: affiches,
                  largeur: c.maxWidth,
                  hauteur: c.maxHeight,
                  rayon: 0),
            ),
          // assombrit le flou et fond le bas dans la page
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  CouleursSW.fond.withValues(alpha: .55),
                  CouleursSW.fond.withValues(alpha: .35),
                  CouleursSW.fond,
                ],
                stops: const [0, .55, 1],
              ),
            ),
          ),
          if (affiches.isNotEmpty)
            Align(
              alignment: const Alignment(0, .55),
              child: _Eventail(affiches: affiches, largeurDispo: c.maxWidth),
            ),
        ],
      );
    });
  }
}

class _Eventail extends StatelessWidget {
  final List<String> affiches;
  final double largeurDispo;
  const _Eventail({required this.affiches, required this.largeurDispo});

  static const _maximum = 7;
  static const _l = 88.0, _h = 132.0;

  @override
  Widget build(BuildContext context) {
    final n = math.min(affiches.length, _maximum);
    final centre = (n - 1) / 2;
    // le pas se resserre pour que l'éventail tienne dans la largeur
    final pas = n < 2 ? 0.0 : math.min(54.0, (largeurDispo - 48 - _l) / (n - 1));
    final largeur = _l + pas * (n - 1);
    // les affiches du bord d'abord : celle du centre passe par-dessus
    final ordre = List.generate(n, (i) => i)
      ..sort((a, b) => (b - centre).abs().compareTo((a - centre).abs()));

    return SizedBox(
      width: largeur,
      height: _h + 24,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final i in ordre)
            Positioned(
              left: i * pas,
              top: (i - centre).abs() * 7,
              child: Transform.rotate(
                angle: (i - centre) * .06,
                child: Transform.scale(
                  scale: 1 - (i - centre).abs() * .05,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x99000000),
                            blurRadius: 18,
                            offset: Offset(0, 8)),
                      ],
                    ),
                    child: AfficheTmdb(
                        chemin: affiches[i], largeur: _l, hauteur: _h, rayon: 10),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// --- cartes et rangées --------------------------------------------------------------

/// « 12 titres · 3 ♥ ».
String resumeCollection(CollectionResume c) {
  final titres = '${c.nombreElements} titre${c.nombreElements > 1 ? 's' : ''}';
  final likes = c.nombreLikes > 0 ? ' · ${c.nombreLikes} ♥' : '';
  return '$titres$likes';
}

class CarteCollection extends StatelessWidget {
  final CollectionResume collection;
  final VoidCallback surTape;
  final bool afficherAuteur;

  const CarteCollection({
    super.key,
    required this.collection,
    required this.surTape,
    this.afficherAuteur = false,
  });

  static const largeur = 148.0;

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return GestureDetector(
      onTap: surTape,
      child: SizedBox(
        width: largeur,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(children: [
              CouvertureCollection(
                  affiches: collection.affiches, largeur: largeur, rayon: 14),
              if (!collection.estPublique)
                const Positioned(top: 8, right: 8, child: _PastillePrivee()),
            ]),
            const SizedBox(height: 8),
            Text(collection.nom,
                style: typo.labelLarge?.copyWith(fontSize: 14),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text(
                afficherAuteur
                    ? 'par ${collection.auteur.pseudo} · ${resumeCollection(collection)}'
                    : resumeCollection(collection),
                style: typo.labelSmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}

/// Petit cadenas posé sur la couverture d'une collection privée.
class _PastillePrivee extends StatelessWidget {
  const _PastillePrivee();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: CouleursSW.fond.withValues(alpha: .75),
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.lock, size: 12, color: CouleursSW.texte),
    );
  }
}

/// Rangée horizontale de collections branchée sur un futur. Vide, elle
/// affiche [vide] (rien par défaut, titre compris) : une section sans contenu
/// sur le profil d'un autre n'apprendrait rien à personne.
class RangeeCollections extends StatelessWidget {
  final Future<List<CollectionResume>> collections;
  final void Function(CollectionResume) surOuvrir;
  final Widget? entete;
  final Widget? vide;
  final bool afficherAuteur;

  const RangeeCollections({
    super.key,
    required this.collections,
    required this.surOuvrir,
    this.entete,
    this.vide,
    this.afficherAuteur = false,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<CollectionResume>>(
      future: collections,
      builder: (context, instantane) {
        final enTete = entete;
        if (instantane.connectionState == ConnectionState.waiting) {
          // une rangée qui peut disparaître apparaît une fois chargée, plutôt
          // que d'afficher un squelette qui s'effacerait aussitôt
          if (vide == null) return const SizedBox.shrink();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ?enTete,
              const SqueletteCarrousel(),
            ],
          );
        }
        final liste = instantane.data ?? const <CollectionResume>[];
        if (liste.isEmpty) {
          final substitut = vide;
          if (substitut == null) return const SizedBox.shrink();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [?enTete, substitut],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?enTete,
            SizedBox(
              height: CarteCollection.largeur + 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: liste.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) => CarteCollection(
                  collection: liste[i],
                  afficherAuteur: afficherAuteur,
                  surTape: () => surOuvrir(liste[i]),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

Future<List<CollectionResume>> chargerCollections(String chemin,
    {Map<String, String>? params}) async {
  final donnees = await api.get(chemin, params: params) as List;
  return [
    for (final c in donnees) CollectionResume.depuisJson(c as Map<String, dynamic>)
  ];
}

// --- feuilles : éléments communs ------------------------------------------------

const _formeFeuille = RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)));

class _Poignee extends StatelessWidget {
  const _Poignee();

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 36,
          height: 4,
          margin: const EdgeInsets.only(top: 10, bottom: 16),
          decoration: BoxDecoration(
            color: CouleursSW.texteSecondaire.withValues(alpha: .4),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      );
}

/// Ferme la feuille quand on tire son contenu vers le bas alors qu'il est déjà
/// en haut, comme une feuille iOS. Sans cela, dès que le contenu défile
/// (clavier ouvert, longue liste), le défilement capte le geste et la feuille
/// ne se ferme plus.
class _FermerEnTirant extends StatefulWidget {
  final Widget child;
  const _FermerEnTirant({required this.child});

  /// Distance tirée au-delà du haut qui ferme la feuille.
  static const seuil = 80.0;

  @override
  State<_FermerEnTirant> createState() => _FermerEnTirantState();
}

class _FermerEnTirantState extends State<_FermerEnTirant> {
  double _tire = 0; // cumul des débordements vers le bas (défilement Android)
  bool _fermee = false;

  void _fermer() {
    if (_fermee) return;
    _fermee = true;
    Navigator.of(context).maybePop();
  }

  bool _surDefilement(ScrollNotification n) {
    if (n.depth != 0) return false;
    if (n is ScrollUpdateNotification &&
        n.dragDetails != null &&
        n.metrics.pixels < n.metrics.minScrollExtent - _FermerEnTirant.seuil) {
      _fermer(); // rebond iOS au-delà du haut
    } else if (n is OverscrollNotification &&
        n.dragDetails != null &&
        n.overscroll < 0) {
      _tire -= n.overscroll;
      if (_tire > _FermerEnTirant.seuil) _fermer();
    } else if (n is ScrollEndNotification) {
      _tire = 0;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollNotification>(
      onNotification: _surDefilement, child: widget.child);
}

// --- création et modification ------------------------------------------------

/// Ce que l'utilisateur a saisi dans la feuille de collection.
typedef SaisieCollection = ({String nom, String? description, bool estPublique});

/// Feuille de création (sans [initiale]) ou de modification d'une collection.
Future<SaisieCollection?> saisirCollection(BuildContext context,
    {CollectionResume? initiale}) {
  return showModalBottomSheet<SaisieCollection>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: CouleursSW.surface,
    shape: _formeFeuille,
    builder: (_) => _FeuilleSaisie(initiale: initiale),
  );
}

class _FeuilleSaisie extends StatefulWidget {
  final CollectionResume? initiale;
  const _FeuilleSaisie({this.initiale});

  @override
  State<_FeuilleSaisie> createState() => _FeuilleSaisieState();
}

class _FeuilleSaisieState extends State<_FeuilleSaisie> {
  late final _nom = TextEditingController(text: widget.initiale?.nom);
  late final _description =
      TextEditingController(text: widget.initiale?.description);
  late bool _publique = widget.initiale?.estPublique ?? false;

  @override
  void dispose() {
    _nom.dispose();
    _description.dispose();
    super.dispose();
  }

  void _valider() {
    final nom = _nom.text.trim();
    if (nom.isEmpty) return;
    final description = _description.text.trim();
    Navigator.of(context).pop<SaisieCollection>((
      nom: nom,
      description: description.isEmpty ? null : description,
      estPublique: _publique,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    final initiale = widget.initiale;
    final creation = initiale == null;
    // les champs ressortent sur le fond de la feuille
    const champ = InputDecoration(fillColor: CouleursSW.fond);

    return Padding(
      // la feuille remonte au-dessus du clavier
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // En-tête fixe, hors du défilement : on peut toujours le tirer vers
          // le bas pour fermer, même clavier ouvert.
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _Poignee(),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Annuler'),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 12, top: 4),
                  child: Row(
                    children: [
                      CouvertureCollection(
                          affiches: initiale?.affiches ?? const [], largeur: 64),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                creation
                                    ? 'Nouvelle collection'
                                    : 'Modifier la collection',
                                style: typo.titleLarge),
                            const SizedBox(height: 4),
                            Text(
                                'La couverture rassemble les affiches de tes premiers titres.',
                                style: typo.bodySmall),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: _FermerEnTirant(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Nom', style: typo.labelLarge),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _nom,
                      autofocus: creation,
                      maxLength: 80,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      style: typo.bodyMedium,
                      decoration: champ.copyWith(hintText: 'Ex. Séries de Noël'),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 8),
                    Text('Description', style: typo.labelLarge),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _description,
                      maxLength: 500,
                      maxLines: 4,
                      minLines: 2,
                      textCapitalization: TextCapitalization.sentences,
                      style: typo.bodyMedium,
                      decoration: champ.copyWith(
                          hintText: 'Ce qui les rassemble (facultatif)'),
                    ),
                    const SizedBox(height: 8),
                    Text('Visibilité', style: typo.labelLarge),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _OptionVisibilite(
                            icone: Icons.lock_outline,
                            titre: 'Privée',
                            detail: 'Toi seul la vois',
                            choisie: !_publique,
                            surTape: () => setState(() => _publique = false),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _OptionVisibilite(
                            icone: Icons.public,
                            titre: 'Publique',
                            detail: 'Sur ton profil, à liker',
                            choisie: _publique,
                            surTape: () => setState(() => _publique = true),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _nom.text.trim().isEmpty ? null : _valider,
                      child: Text(creation ? 'Créer la collection' : 'Enregistrer'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionVisibilite extends StatelessWidget {
  final IconData icone;
  final String titre;
  final String detail;
  final bool choisie;
  final VoidCallback surTape;

  const _OptionVisibilite({
    required this.icone,
    required this.titre,
    required this.detail,
    required this.choisie,
    required this.surTape,
  });

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return Semantics(
      selected: choisie,
      button: true,
      child: InkWell(
        onTap: surTape,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: choisie
                ? CouleursSW.accent.withValues(alpha: .14)
                : CouleursSW.fond,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: choisie ? CouleursSW.accent : Colors.transparent,
                width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icone,
                  size: 20,
                  color: choisie ? CouleursSW.accent : CouleursSW.texteSecondaire),
              const SizedBox(height: 8),
              Text(titre, style: typo.labelLarge),
              const SizedBox(height: 2),
              Text(detail, style: typo.labelSmall),
            ],
          ),
        ),
      ),
    );
  }
}

/// Crée une collection après saisie. Renvoie son id, ou null si annulé/refusé.
Future<int?> creerCollection(BuildContext context) async {
  final messager = ScaffoldMessenger.of(context);
  final saisie = await saisirCollection(context);
  if (saisie == null) return null;
  try {
    final detail = await api.post('/collections', corps: {
      'nom': saisie.nom,
      'description': saisie.description,
      'est_publique': saisie.estPublique,
    }) as Map<String, dynamic>;
    return detail['id_collection'] as int;
  } on ExceptionApi catch (e) {
    messager.showSnackBar(SnackBar(content: Text(e.message)));
    return null;
  }
}

// --- « Ajouter à une collection » depuis une fiche -----------------------------

Future<void> ouvrirAjoutCollection(BuildContext context,
    {required String type, required int referenceTmdb}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: CouleursSW.surface,
    shape: _formeFeuille,
    builder: (_) => _FeuilleAjout(type: type, referenceTmdb: referenceTmdb),
  );
}

class _FeuilleAjout extends StatefulWidget {
  final String type;
  final int referenceTmdb;
  const _FeuilleAjout({required this.type, required this.referenceTmdb});

  @override
  State<_FeuilleAjout> createState() => _FeuilleAjoutState();
}

class _FeuilleAjoutState extends State<_FeuilleAjout> {
  List<CollectionResume>? _collections;
  String? _erreur;
  // cases cochées, appliquées tout de suite (optimiste) puis confirmées
  final _coches = <int>{};
  final _enCours = <int>{};

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    try {
      final liste = await chargerCollections('/collections/moi', params: {
        'type': widget.type,
        'reference_tmdb': '${widget.referenceTmdb}',
      });
      if (!mounted) return;
      setState(() {
        _collections = liste;
        _coches
          ..clear()
          ..addAll([for (final c in liste) if (c.contient == true) c.idCollection]);
      });
    } on ExceptionApi catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    }
  }

  Future<void> _ajouter(int idCollection) => api.post(
      '/collections/$idCollection/elements',
      corps: {'type': widget.type, 'reference_tmdb': widget.referenceTmdb});

  /// Retirer demande l'id de l'élément, que la liste ne porte pas : on le
  /// cherche dans le détail. Rare, donc un aller-retour de plus est acceptable.
  Future<void> _retirer(int idCollection) async {
    final detail = CollectionDetail.depuisJson(
        await api.get('/collections/$idCollection') as Map<String, dynamic>);
    for (final e in detail.elements) {
      if (e.titre.type == widget.type &&
          e.titre.referenceTmdb == widget.referenceTmdb) {
        await api.delete('/collections/$idCollection/elements/${e.idElement}');
      }
    }
  }

  Future<void> _basculer(CollectionResume c) async {
    final id = c.idCollection;
    if (_enCours.contains(id)) return;
    final ajout = !_coches.contains(id);
    final messager = ScaffoldMessenger.of(context);
    setState(() {
      _enCours.add(id);
      ajout ? _coches.add(id) : _coches.remove(id);
    });
    try {
      await (ajout ? _ajouter(id) : _retirer(id));
    } on ExceptionApi catch (e) {
      if (mounted) setState(() => ajout ? _coches.remove(id) : _coches.add(id));
      messager.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _enCours.remove(id));
    }
  }

  Future<void> _nouvelle() async {
    final messager = ScaffoldMessenger.of(context);
    final id = await creerCollection(context);
    if (id == null || !mounted) return;
    try {
      await _ajouter(id);
      messager.showSnackBar(const SnackBar(content: Text('Ajouté à la collection ✓')));
    } on ExceptionApi catch (e) {
      messager.showSnackBar(SnackBar(content: Text(e.message)));
    }
    await _charger();
  }

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    final collections = _collections;
    final erreur = _erreur;

    final Widget liste;
    if (erreur != null) {
      liste = Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(erreur, style: typo.bodySmall, textAlign: TextAlign.center));
    } else if (collections == null) {
      liste = const SqueletteListe(nombre: 3, hauteur: 64);
    } else {
      liste = ListView(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        children: [
          _LigneNouvelle(surTape: _nouvelle),
          for (final c in collections)
            _LigneCollection(
              collection: c,
              cochee: _coches.contains(c.idCollection),
              enCours: _enCours.contains(c.idCollection),
              surTape: () => _basculer(c),
            ),
          if (collections.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
              child: Text(
                  'Tu n\'as pas encore de collection : crée la première, '
                  'ce titre y sera ajouté.',
                  style: typo.bodySmall),
            ),
        ],
      );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Poignee(),
            Text('Ajouter à une collection', style: typo.titleLarge),
            const SizedBox(height: 4),
            Text('Coche ou décoche : c\'est enregistré tout de suite.',
                style: typo.bodySmall),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * .55),
              child: _FermerEnTirant(child: liste),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Terminé')),
          ],
        ),
      ),
    );
  }
}

class _LigneNouvelle extends StatelessWidget {
  final VoidCallback surTape;
  const _LigneNouvelle({required this.surTape});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: surTape,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: CouleursSW.accent.withValues(alpha: .15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.add, color: CouleursSW.accent),
          ),
          const SizedBox(width: 14),
          Text('Nouvelle collection',
              style: Theme.of(context)
                  .textTheme
                  .labelLarge
                  ?.copyWith(color: CouleursSW.accent)),
        ]),
      ),
    );
  }
}

class _LigneCollection extends StatelessWidget {
  final CollectionResume collection;
  final bool cochee;
  final bool enCours;
  final VoidCallback surTape;

  const _LigneCollection({
    required this.collection,
    required this.cochee,
    required this.enCours,
    required this.surTape,
  });

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return Semantics(
      checked: cochee,
      child: InkWell(
        onTap: enCours ? null : surTape,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Row(children: [
            CouvertureCollection(
                affiches: collection.affiches, largeur: 52, rayon: 10),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Flexible(
                      child: Text(collection.nom,
                          style: typo.labelLarge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                    ),
                    if (!collection.estPublique) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.lock_outline,
                          size: 13, color: CouleursSW.texteSecondaire),
                    ],
                  ]),
                  const SizedBox(height: 2),
                  Text(resumeCollection(collection), style: typo.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 160),
              child: Icon(
                cochee ? Icons.check_circle : Icons.radio_button_unchecked,
                key: ValueKey(cochee),
                size: 26,
                color: cochee ? CouleursSW.accent : CouleursSW.texteSecondaire,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
