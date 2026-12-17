// Collections : listes de séries et de films de l'utilisateur.
// Mosaïque de couverture, carte, rangée horizontale, feuille « Ajouter à une
// collection » (depuis une fiche) et fenêtre de création / modification.
import 'package:flutter/material.dart';

import '../api/client_api.dart';
import '../modeles/modeles.dart';
import '../theme.dart';
import 'affiche_tmdb.dart';
import 'squelette.dart';

/// Couverture carrée : les 4 premières affiches en 2×2, une seule si la
/// collection n'en a qu'une, une icône si elle est vide.
class MosaiqueCollection extends StatelessWidget {
  final List<String> affiches;
  final double taille;
  final double rayon;

  const MosaiqueCollection(
      {super.key, required this.affiches, required this.taille, this.rayon = 12});

  @override
  Widget build(BuildContext context) {
    Widget contenu;
    if (affiches.isEmpty) {
      contenu = ColoredBox(
        color: CouleursSW.surface,
        child: Icon(Icons.collections_bookmark_outlined,
            size: taille * .35,
            color: CouleursSW.texteSecondaire.withValues(alpha: .6)),
      );
    } else if (affiches.length < 4) {
      contenu = AfficheTmdb(
          chemin: affiches.first, largeur: taille, hauteur: taille, rayon: 0);
    } else {
      final moitie = taille / 2;
      contenu = Wrap(children: [
        for (final chemin in affiches.take(4))
          AfficheTmdb(
              chemin: chemin,
              largeur: moitie,
              hauteur: moitie,
              rayon: 0,
              largeurTmdb: 185),
      ]);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(rayon),
      child: SizedBox(width: taille, height: taille, child: contenu),
    );
  }
}

/// « 12 titres · 3 ♥ », avec le cadenas d'une collection privée.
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

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return GestureDetector(
      onTap: surTape,
      child: SizedBox(
        width: 140,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MosaiqueCollection(affiches: collection.affiches, taille: 140),
            const SizedBox(height: 6),
            Row(children: [
              if (!collection.estPublique) ...[
                const Icon(Icons.lock_outline,
                    size: 12, color: CouleursSW.texteSecondaire),
                const SizedBox(width: 3),
              ],
              Expanded(
                child: Text(collection.nom,
                    style: typo.labelLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
            ]),
            const SizedBox(height: 2),
            Text(
                afficherAuteur
                    ? 'par ${collection.auteur.pseudo}'
                    : resumeCollection(collection),
                style: typo.labelSmall
                    ?.copyWith(color: CouleursSW.texteSecondaire),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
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
              height: 186,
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

// --- création et modification ------------------------------------------------

/// Ce que l'utilisateur a saisi dans la fenêtre de collection.
typedef SaisieCollection = ({String nom, String? description, bool estPublique});

/// Fenêtre de création (sans [initiale]) ou de modification d'une collection.
Future<SaisieCollection?> saisirCollection(BuildContext context,
    {CollectionResume? initiale}) {
  return showDialog<SaisieCollection>(
    context: context,
    builder: (_) => _DialogueCollection(initiale: initiale),
  );
}

class _DialogueCollection extends StatefulWidget {
  final CollectionResume? initiale;
  const _DialogueCollection({this.initiale});

  @override
  State<_DialogueCollection> createState() => _DialogueCollectionState();
}

class _DialogueCollectionState extends State<_DialogueCollection> {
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
    final creation = widget.initiale == null;
    return AlertDialog(
      title: Text(creation ? 'Nouvelle collection' : 'Modifier la collection'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nom,
              autofocus: creation,
              maxLength: 80,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Nom (ex. Séries de Noël)'),
              onChanged: (_) => setState(() {}),
            ),
            TextField(
              controller: _description,
              maxLength: 500,
              maxLines: 3,
              minLines: 1,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Description (facultative)'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _publique,
              onChanged: (valeur) => setState(() => _publique = valeur),
              title: const Text('Publique'),
              subtitle: Text(
                  _publique
                      ? 'Visible sur ton profil, les autres peuvent la liker.'
                      : 'Toi seul la vois.',
                  style: Theme.of(context).textTheme.bodySmall),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuler')),
        TextButton(
            onPressed: _nom.text.trim().isEmpty ? null : _valider,
            child: Text(creation ? 'Créer' : 'Enregistrer')),
      ],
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
    backgroundColor: CouleursSW.surface,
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
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Ajouter à une collection', style: typo.titleLarge),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.5),
              child: _erreur != null
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(_erreur!,
                          style: typo.bodySmall, textAlign: TextAlign.center))
                  : collections == null
                      ? const SqueletteListe(nombre: 3, hauteur: 56)
                      : ListView(
                          shrinkWrap: true,
                          children: [
                            for (final c in collections)
                              CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                value: _coches.contains(c.idCollection),
                                onChanged: _enCours.contains(c.idCollection)
                                    ? null
                                    : (_) => _basculer(c),
                                secondary: MosaiqueCollection(
                                    affiches: c.affiches, taille: 44, rayon: 8),
                                title: Text(c.nom, style: typo.titleSmall),
                                subtitle: Text(resumeCollection(c),
                                    style: typo.bodySmall),
                              ),
                          ],
                        ),
            ),
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: _nouvelle,
              icon: const Icon(Icons.add),
              label: const Text('Nouvelle collection'),
            ),
          ],
        ),
      ),
    );
  }
}
