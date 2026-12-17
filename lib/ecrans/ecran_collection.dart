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
import '../widgets/avatar_utilisateur.dart';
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
  // mode « Réorganiser » : les poignées n'apparaissent qu'à la demande
  bool _reorganiser = false;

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

  /// La couverture suit l'ordre des titres : elle doit suivre les retraits et
  /// les réorganisations sans attendre un rechargement.
  List<String> get _affiches => [for (final e in _elements) ?e.titre.affiche];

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
      // convention de ReorderableList : l'indice d'arrivée compte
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
    final typo = Theme.of(context).textTheme;
    const marge = EdgeInsets.symmetric(horizontal: 24);

    final Widget liste;
    if (_elements.isEmpty) {
      liste = SliverToBoxAdapter(
        child: Padding(
          padding: marge,
          child: _Vide(aLui: aLui),
        ),
      );
    } else if (aLui && _reorganiser) {
      liste = SliverPadding(
        padding: marge,
        sliver: SliverReorderableList(
          itemCount: _elements.length,
          onReorder: _reordonner,
          itemBuilder: (_, i) => _LigneElement(
            key: ValueKey(_elements[i].idElement),
            element: _elements[i],
            rang: i + 1,
            fin: ReorderableDragStartListener(
              index: i,
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(Icons.drag_handle, color: CouleursSW.texteSecondaire),
              ),
            ),
          ),
        ),
      );
    } else {
      liste = SliverPadding(
        padding: marge,
        sliver: SliverList.builder(
          itemCount: _elements.length,
          itemBuilder: (_, i) {
            final element = _elements[i];
            final ligne = _LigneElement(element: element, rang: i + 1);
            if (!aLui) return ligne;
            return Dismissible(
              key: ValueKey(element.idElement),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                decoration: BoxDecoration(
                  color: CouleursSW.danger.withValues(alpha: .18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.delete_outline, color: CouleursSW.danger),
              ),
              onDismissed: (_) => _retirer(element),
              child: ligne,
            );
          },
        ),
      );
    }

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _charger,
        edgeOffset: 280,
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 250,
              backgroundColor: CouleursSW.fond,
              actions: [_menu(aLui)],
              flexibleSpace: FlexibleSpaceBar(
                collapseMode: CollapseMode.parallax,
                background: BanniereCollection(affiches: _affiches),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
                child: _Entete(
                  collection: collection,
                  nombreTitres: _elements.length,
                  likes: _likes,
                  estALui: aLui,
                  actions: aLui
                      ? OutlinedButton.icon(
                          onPressed: _modifier,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: CouleursSW.accent,
                            side: const BorderSide(color: CouleursSW.accent),
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('Modifier'),
                        )
                      : _BoutonLike(
                          aime: _jeLike, likes: _likes, surTape: _basculerLike),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 12, 8),
                child: Row(
                  children: [
                    Expanded(child: Text('Titres', style: typo.titleMedium)),
                    if (aLui && _elements.length > 1)
                      TextButton.icon(
                        onPressed: () =>
                            setState(() => _reorganiser = !_reorganiser),
                        icon: Icon(_reorganiser ? Icons.check : Icons.swap_vert,
                            size: 18),
                        label: Text(_reorganiser ? 'Terminé' : 'Réorganiser'),
                      ),
                  ],
                ),
              ),
            ),
            if (aLui && _elements.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                  child: Text(
                      _reorganiser
                          ? 'Fais glisser les titres : les premiers composent la couverture.'
                          : 'Glisse un titre vers la gauche pour le retirer.',
                      style: typo.labelSmall),
                ),
              ),
            liste,
            const SliverToBoxAdapter(child: SizedBox(height: 40)),
          ],
        ),
      ),
    );
  }

  Widget _menu(bool aLui) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_horiz),
      color: CouleursSW.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onSelected: (choix) => choix == 'supprimer' ? _supprimer() : _signaler(),
      itemBuilder: (_) => [
        if (aLui)
          const PopupMenuItem(
            value: 'supprimer',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.delete_outline, color: CouleursSW.danger),
              title: Text('Supprimer la collection',
                  style: TextStyle(color: CouleursSW.danger)),
            ),
          )
        else
          const PopupMenuItem(
            value: 'signaler',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.flag_outlined),
              title: Text('Signaler la collection'),
            ),
          ),
      ],
    );
  }
}

class _Entete extends StatelessWidget {
  final CollectionDetail collection;
  final int nombreTitres;
  final int likes;
  final bool estALui;
  final Widget actions;

  const _Entete({
    required this.collection,
    required this.nombreTitres,
    required this.likes,
    required this.estALui,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    final description = collection.description;
    final auteur = collection.auteur;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(collection.nom,
            style: typo.headlineMedium?.copyWith(fontSize: 26)),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: estALui
              ? null
              : () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) =>
                      EcranProfilPublic(idUtilisateur: auteur.idUtilisateur))),
          child: Row(
            children: [
              AvatarUtilisateur(
                  pseudo: auteur.pseudo, avatar: auteur.avatar, taille: 26),
              const SizedBox(width: 8),
              Flexible(
                child: Text(estALui ? 'Ta collection' : 'par ${auteur.pseudo}',
                    style: typo.bodyMedium?.copyWith(
                        color: estALui
                            ? CouleursSW.texteSecondaire
                            : CouleursSW.accentSecondaire),
                    overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Info(
                icone: Icons.movie_filter_outlined,
                texte: '$nombreTitres titre${nombreTitres > 1 ? 's' : ''}'),
            if (likes > 0) _Info(icone: Icons.favorite, texte: '$likes'),
            collection.estPublique
                ? const _Info(icone: Icons.public, texte: 'Publique')
                : const _Info(icone: Icons.lock_outline, texte: 'Privée'),
          ],
        ),
        if (description != null) ...[
          const SizedBox(height: 16),
          Text(description, style: typo.bodyMedium?.copyWith(height: 1.45)),
        ],
        if (collection.genres.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(collection.genres.join(' · '),
              style: typo.bodySmall?.copyWith(color: CouleursSW.accent)),
        ],
        const SizedBox(height: 18),
        SizedBox(width: double.infinity, child: actions),
      ],
    );
  }
}

/// Pastille d'information : nombre de titres, likes, visibilité.
class _Info extends StatelessWidget {
  final IconData icone;
  final String texte;
  const _Info({required this.icone, required this.texte});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: CouleursSW.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icone, size: 14, color: CouleursSW.texteSecondaire),
        const SizedBox(width: 6),
        Text(texte,
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(fontSize: 12, color: CouleursSW.texte)),
      ]),
    );
  }
}

class _BoutonLike extends StatelessWidget {
  final bool aime;
  final int likes;
  final VoidCallback surTape;

  const _BoutonLike(
      {required this.aime, required this.likes, required this.surTape});

  @override
  Widget build(BuildContext context) {
    final icone = Icon(aime ? Icons.favorite : Icons.favorite_border, size: 20);
    final libelle = Text(aime ? 'Tu aimes cette collection' : 'J’aime');
    if (aime) {
      return ElevatedButton.icon(
        onPressed: surTape,
        style: ElevatedButton.styleFrom(
          backgroundColor: CouleursSW.danger.withValues(alpha: .16),
          foregroundColor: CouleursSW.danger,
          elevation: 0,
        ),
        icon: icone,
        label: libelle,
      );
    }
    return ElevatedButton.icon(onPressed: surTape, icon: icone, label: libelle);
  }
}

class _Vide extends StatelessWidget {
  final bool aLui;
  const _Vide({required this.aLui});

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: CouleursSW.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(children: [
        const Icon(Icons.playlist_add, color: CouleursSW.accent, size: 28),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
              aLui
                  ? 'Ajoute des titres depuis leur fiche, avec le bouton '
                      '« Ajouter à une collection ».'
                  : 'Cette collection est encore vide.',
              style: typo.bodySmall),
        ),
      ]),
    );
  }
}

class _LigneElement extends StatelessWidget {
  final ElementCollection element;
  final int rang;
  final Widget? fin;

  const _LigneElement({super.key, required this.element, required this.rang, this.fin});

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    final titre = element.titre;
    final annee = titre.dateSortie?.year;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: fin == null ? () => ouvrirFiche(context, titre) : null,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              SizedBox(
                width: 26,
                child: Text('$rang',
                    style: typo.labelLarge
                        ?.copyWith(color: CouleursSW.texteSecondaire)),
              ),
              AfficheTmdb(
                  chemin: titre.affiche,
                  largeur: 48,
                  hauteur: 72,
                  rayon: 8,
                  largeurTmdb: 92),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titre.titre,
                        style: typo.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text(
                        [titre.type == 'serie' ? 'Série' : 'Film', ?annee?.toString()]
                            .join(' · '),
                        style: typo.bodySmall),
                  ],
                ),
              ),
              fin ??
                  const Icon(Icons.chevron_right,
                      color: CouleursSW.texteSecondaire),
            ],
          ),
        ),
      ),
    );
  }
}
