// Une collection : sa couverture, ses titres, et selon qui regarde —
// le propriétaire la modifie, la réordonne, en retire des titres ;
// les autres la likent ou la signalent.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/client_api.dart';
import '../api/session.dart';
import '../modeles/modeles.dart';
import '../theme.dart';
import '../widgets/affiche_tmdb.dart';
import '../widgets/collections.dart';
import '../widgets/moderation.dart';
import '../widgets/squelette.dart';
import 'ecran_liste_resultats.dart';
import 'ecran_profil_public.dart';

class EcranCollection extends StatefulWidget {
  final int idCollection;
  const EcranCollection({super.key, required this.idCollection});

  @override
  State<EcranCollection> createState() => _EcranCollectionState();
}

class _EcranCollectionState extends State<EcranCollection> {
  CollectionDetail? _collection;
  List<ElementCollection> _elements = [];
  String? _erreur;
  // like géré localement : la réponse de l'API n'a pas à être attendue pour
  // que le cœur change
  bool _jeLike = false;
  int _likes = 0;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    try {
      final detail = CollectionDetail.depuisJson(
          await api.get('/collections/${widget.idCollection}') as Map<String, dynamic>);
      if (!mounted) return;
      setState(() {
        _collection = detail;
        _elements = List.of(detail.elements);
        _jeLike = detail.jeLike;
        _likes = detail.nombreLikes;
        _erreur = null;
      });
    } on ExceptionApi catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    }
  }

  bool get _estALui =>
      _collection?.auteur.idUtilisateur == context.read<Session>().utilisateur?.id;

  void _snack(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _basculerLike() async {
    final aimer = !_jeLike;
    setState(() {
      _jeLike = aimer;
      _likes += aimer ? 1 : -1;
    });
    try {
      final chemin = '/collections/${widget.idCollection}/like';
      await (aimer ? api.post(chemin) : api.delete(chemin));
    } on ExceptionApi catch (e) {
      if (!mounted) return;
      setState(() {
        _jeLike = !aimer;
        _likes += aimer ? -1 : 1;
      });
      _snack(e.message);
    }
  }

  Future<void> _modifier() async {
    final collection = _collection;
    if (collection == null) return;
    final saisie = await saisirCollection(context, initiale: collection);
    if (saisie == null) return;
    try {
      await api.patch('/collections/${widget.idCollection}', corps: {
        'nom': saisie.nom,
        'description': saisie.description,
        'est_publique': saisie.estPublique,
      });
      await _charger();
    } on ExceptionApi catch (e) {
      _snack(e.message);
    }
  }

  Future<void> _supprimer() async {
    final navigateur = Navigator.of(context);
    final confirme = await showDialog<bool>(
      context: context,
      builder: (contexteDialogue) => AlertDialog(
        title: Text('Supprimer « ${_collection?.nom} » ?'),
        content: const Text('Les titres restent dans ton suivi : seule la '
            'collection disparaît, avec ses likes.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(contexteDialogue).pop(false),
              child: const Text('Annuler')),
          TextButton(
              onPressed: () => Navigator.of(contexteDialogue).pop(true),
              child: const Text('Supprimer',
                  style: TextStyle(color: CouleursSW.danger))),
        ],
      ),
    );
    if (confirme != true) return;
    try {
      await api.delete('/collections/${widget.idCollection}');
      navigateur.pop();
    } on ExceptionApi catch (e) {
      _snack(e.message);
    }
  }

  Future<void> _signaler() async {
    final navigateur = Navigator.of(context);
    final envoye = await ouvrirSignalement(context,
        idCollection: widget.idCollection, quoi: 'cette collection');
    // le contenu signalé disparaît de la vue de qui l'a signalé
    if (envoye) navigateur.pop();
  }

  Future<void> _retirer(ElementCollection element) async {
    final index = _elements.indexOf(element);
    setState(() => _elements.remove(element));
    try {
      await api.delete(
          '/collections/${widget.idCollection}/elements/${element.idElement}');
    } on ExceptionApi catch (e) {
      if (mounted) setState(() => _elements.insert(index, element));
      _snack(e.message);
    }
  }

  Future<void> _reordonner(int ancien, int nouveau) async {
    final avant = List.of(_elements);
    setState(() {
      // convention de ReorderableListView : l'indice d'arrivée compte
      // l'élément déplacé
      if (nouveau > ancien) nouveau -= 1;
      _elements.insert(nouveau, _elements.removeAt(ancien));
    });
    try {
      await api.put('/collections/${widget.idCollection}/ordre',
          corps: {'ids_elements': [for (final e in _elements) e.idElement]});
    } on ExceptionApi catch (e) {
      if (mounted) setState(() => _elements = avant);
      _snack(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final collection = _collection;
    if (collection == null) {
      return Scaffold(
        appBar: AppBar(),
        body: _erreur == null
            ? const SqueletteListe(nombre: 6, hauteur: 72)
            : Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_erreur!,
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: TextAlign.center),
                ),
              ),
      );
    }

    final aLui = _estALui;
    final entete = _Entete(
        collection: collection,
        nombreTitres: _elements.length,
        likes: _likes,
        estALui: aLui);
    final vide = Padding(
      padding: const EdgeInsets.all(32),
      child: Text(
          aLui
              ? 'Ajoute des titres depuis leur fiche, avec le bouton ⊕.'
              : 'Cette collection est vide.',
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center),
    );

    return Scaffold(
      appBar: AppBar(
        actions: aLui
            ? [
                IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: 'Modifier',
                    onPressed: _modifier),
                PopupMenuButton<String>(
                  onSelected: (_) => _supprimer(),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                        value: 'supprimer',
                        child: Text('Supprimer la collection',
                            style: TextStyle(color: CouleursSW.danger))),
                  ],
                ),
              ]
            : [
                IconButton(
                  icon: Icon(_jeLike ? Icons.favorite : Icons.favorite_border,
                      color: _jeLike ? CouleursSW.danger : null),
                  tooltip: _jeLike ? 'Ne plus aimer' : 'J’aime',
                  onPressed: _basculerLike,
                ),
                PopupMenuButton<String>(
                  onSelected: (_) => _signaler(),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                        value: 'signaler', child: Text('Signaler la collection')),
                  ],
                ),
              ],
      ),
      body: RefreshIndicator(
        onRefresh: _charger,
        child: aLui
            ? ReorderableListView.builder(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                header: Column(children: [entete, if (_elements.isEmpty) vide]),
                itemCount: _elements.length,
                onReorder: _reordonner,
                itemBuilder: (_, i) {
                  final element = _elements[i];
                  return Dismissible(
                    key: ValueKey(element.idElement),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      color: CouleursSW.danger.withValues(alpha: .2),
                      child: const Icon(Icons.delete_outline,
                          color: CouleursSW.danger),
                    ),
                    onDismissed: (_) => _retirer(element),
                    child: _LigneElement(element: element),
                  );
                },
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                children: [
                  entete,
                  if (_elements.isEmpty) vide,
                  for (final element in _elements) _LigneElement(element: element),
                ],
              ),
      ),
    );
  }
}

class _Entete extends StatelessWidget {
  final CollectionDetail collection;
  final int nombreTitres;
  final int likes;
  final bool estALui;

  const _Entete({
    required this.collection,
    required this.nombreTitres,
    required this.likes,
    required this.estALui,
  });

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    final description = collection.description;
    final details = [
      '$nombreTitres titre${nombreTitres > 1 ? 's' : ''}',
      if (likes > 0) '$likes ♥',
      collection.estPublique ? 'Publique' : 'Privée',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MosaiqueCollection(affiches: collection.affiches, taille: 112),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(collection.nom, style: typo.headlineSmall),
                    const SizedBox(height: 6),
                    if (!estALui)
                      GestureDetector(
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => EcranProfilPublic(
                                idUtilisateur: collection.auteur.idUtilisateur))),
                        child: Text('par ${collection.auteur.pseudo}',
                            style: typo.bodyMedium
                                ?.copyWith(color: CouleursSW.accentSecondaire)),
                      ),
                    const SizedBox(height: 4),
                    Text(details, style: typo.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          if (description != null) ...[
            const SizedBox(height: 14),
            Text(description, style: typo.bodyMedium),
          ],
          if (collection.genres.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final genre in collection.genres)
                  Chip(
                    label: Text(genre, style: typo.labelSmall),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _LigneElement extends StatelessWidget {
  final ElementCollection element;
  const _LigneElement({required this.element});

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    final titre = element.titre;
    final annee = titre.dateSortie?.year;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      leading: AfficheTmdb(
          chemin: titre.affiche, largeur: 40, hauteur: 60, rayon: 6, largeurTmdb: 92),
      title: Text(titre.titre,
          style: typo.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
          [titre.type == 'serie' ? 'Série' : 'Film', ?annee?.toString()].join(' · '),
          style: typo.bodySmall),
      onTap: () => ouvrirFiche(context, titre),
    );
  }
}
