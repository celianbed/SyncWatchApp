// Profil public d'un utilisateur : header, bouton Suivre, compteurs (cliquables
// vers la communauté), séries suivies et derniers avis.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/client_api.dart';
import '../api/session.dart';
import '../widgets/squelette.dart';
import '../modeles/modeles.dart';
import '../theme.dart';
import '../widgets/verre.dart';
import '../widgets/avatar_utilisateur.dart';
import '../widgets/moderation.dart';
import '../widgets/badge_ami.dart';
import '../widgets/chargeur_async.dart';
import '../widgets/collections.dart';
import '../widgets/feuille_verre.dart';
import '../widgets/fond_glace.dart';
import '../widgets/rangee_resultats.dart';
import '../widgets/vitrine.dart';
import 'ecran_collection.dart';
import 'ecran_communaute.dart';
import 'ecran_fiche_film.dart';
import 'ecran_fiche_serie.dart';
import 'ecran_liste_resultats.dart';

const _moisPleins = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet',
  'août', 'septembre', 'octobre', 'novembre', 'décembre',
];

class EcranProfilPublic extends StatefulWidget {
  final int idUtilisateur;

  /// Déjà chargé par un lien, qui l'a cherché par pseudo : inutile de le relire.
  final ProfilPublic? profil;

  /// Ouvert par une invitation : on propose tout de suite de suivre.
  final bool invitation;
  const EcranProfilPublic(
      {super.key,
      required this.idUtilisateur,
      this.profil,
      this.invitation = false});

  @override
  State<EcranProfilPublic> createState() => _EcranProfilPublicState();
}

class _EcranProfilPublicState extends State<EcranProfilPublic> {
  late Future<ProfilPublic> _profil = switch (widget.profil) {
    final p? => Future.value(p),
    null => _chargerProfil(),
  };
  late final Future<List<ResultatRecherche>> _series = _chargerSeries();
  late final Future<List<ResultatRecherche>> _films = _chargerFilms();
  late final Future<List<AvisProfil>> _avis = _chargerAvis();
  late Future<List<CollectionResume>> _collections = _chargerCollections();
  late ProfilPublic? _p = widget.profil;

  /// On peut ouvrir son propre lien : on se voit alors comme les autres nous
  /// voient, sans pouvoir se suivre ni se bloquer.
  late final bool _cestMoi =
      context.read<Session>().utilisateur?.id == widget.idUtilisateur;
  bool _enCours = false;

  @override
  void initState() {
    super.initState();
    final p = widget.profil;
    if (widget.invitation && p != null && !p.estAbonne && !_cestMoi) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _proposerDeSuivre(p));
    }
  }

  Future<void> _proposerDeSuivre(ProfilPublic p) async {
    if (!mounted) return;
    final oui = await afficherFeuille<bool>(
        context: context, builder: (_) => _FeuilleInvitation(profil: p));
    // entre-temps, le bouton « Suivre » de la page a pu servir
    if (oui == true && mounted && !p.estAbonne) await _basculerAbonnement(p);
  }

  Future<ProfilPublic> _chargerProfil() async {
    final p = ProfilPublic.depuisJson(
        await api.get('/utilisateurs/${widget.idUtilisateur}') as Map<String, dynamic>);
    _p = p;
    return p;
  }

  Future<List<ResultatRecherche>> _chargerSeries() async {
    final d = await api.get('/utilisateurs/${widget.idUtilisateur}/series-suivies') as List;
    return [for (final s in d) ResultatRecherche.depuisJson(s as Map<String, dynamic>)];
  }

  Future<List<ResultatRecherche>> _chargerFilms() async {
    final d = await api.get('/utilisateurs/${widget.idUtilisateur}/films-vus') as List;
    return [for (final f in d) ResultatRecherche.depuisJson(f as Map<String, dynamic>)];
  }

  Future<List<AvisProfil>> _chargerAvis() async {
    final d = await api.get('/utilisateurs/${widget.idUtilisateur}/avis') as List;
    return [for (final a in d) AvisProfil.depuisJson(a as Map<String, dynamic>)];
  }

  Future<List<CollectionResume>> _chargerCollections() =>
      chargerCollections('/utilisateurs/${widget.idUtilisateur}/collections');

  Future<void> _ouvrirCollection(CollectionResume c) async {
    final avant = api.revision.value;
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => EcranCollection(idCollection: c.idCollection)));
    // un like ou un signalement change la rangée : on ne la recharge que
    // s'il y a eu une écriture
    if (mounted && api.revision.value != avant) {
      setState(() { _collections = _chargerCollections(); });
    }
  }

  Future<void> _basculerAbonnement(ProfilPublic p) async {
    final avant = p.estAbonne;
    setState(() {
      p.estAbonne = !avant;
      p.nbAbonnes += avant ? -1 : 1;
      _enCours = true;
    });
    try {
      final chemin = '/utilisateurs/${p.idUtilisateur}/abonner';
      avant ? await api.delete(chemin) : await api.post(chemin);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(avant
                ? 'Tu ne suis plus ${p.pseudo}'
                : 'Tu suis ${p.pseudo}')));
      }
    } on ExceptionApi catch (e) {
      if (!mounted) return;
      setState(() {
        p.estAbonne = avant;
        p.nbAbonnes += avant ? 1 : -1;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  void _ouvrirCommunaute(bool abonnes) {
    final p = _p;
    if (p == null) return;
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => EcranCommunaute(
            idUtilisateur: p.idUtilisateur,
            titre: 'Communauté de ${p.pseudo}',
            abonnesDabord: abonnes)));
  }

  void _ouvrirEnCommun(ProfilPublic p) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => EcranListeResultats.paginee(
            titre: 'En commun avec ${p.pseudo}',
            // une seule page ; la forme paginée sait relancer après un échec
            chargerPage: (page) async => page > 1
                ? const []
                : [
                    for (final t in await api.get(
                        '/utilisateurs/${p.idUtilisateur}/en-commun') as List)
                      ResultatRecherche.depuisJson(t as Map<String, dynamic>)
                  ])));
  }

  void _ouvrirAvis(AvisProfil a) {
    if (a.referenceTmdb == null) return;
    final page = a.type == 'film'
        ? EcranFicheFilm(referenceTmdb: a.referenceTmdb!)
        : EcranFicheSerie(referenceTmdb: a.referenceTmdb!);
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return LumiereAttendue(
      source: _profil,
      affiche: (p) => p.vitrine.affichePreferee,
      child: Scaffold(
        appBar: AppBar(actions: [if (!_cestMoi) _menuModeration()]),
        body: ChargeurAsync<ProfilPublic>(
          future: _profil,
          squelette: const SqueletteListe(nombre: 5),
          surReessayer: () => setState(() { _profil = _chargerProfil(); }),
          enfant: _contenu,
        ),
      ),
    );
  }

  /// Signaler et bloquer, exigés par la directive 1.2 de l'App Store. Rangés
  /// dans un menu plutôt qu'exposés : ce sont des gestes rares, et les mettre
  /// en avant sur chaque profil donnerait le ton d'un lieu hostile.
  Widget _menuModeration() {
    return MenuVerre<String>(
      iconeRepli: Icons.more_vert,
      couleurRepli: CouleursSW.texteSecondaire,
      entrees: const [
        EntreeMenu('Signaler cette personne', 'signaler', symbole: 'flag'),
        EntreeMenu('Bloquer', 'bloquer',
            symbole: 'hand.raised', destructif: true),
      ],
      surChoix: (choix) async {
        final p = _p;
        if (p == null) return;
        if (choix == 'signaler') {
          await ouvrirSignalement(context,
              idVise: p.idUtilisateur, quoi: p.pseudo);
        } else if (await confirmerBlocage(context,
            idUtilisateur: p.idUtilisateur, pseudo: p.pseudo)) {
          // le profil n'existe plus pour nous : rester dessus n'aurait pas de sens
          if (mounted) Navigator.of(context).pop();
        }
      },
    );
  }

  Widget _contenu(ProfilPublic p) {
    final typo = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: [
        Center(child: AvatarUtilisateur(pseudo: p.pseudo, avatar: p.avatar, taille: 84)),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(p.pseudo,
                  style: typo.titleLarge,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis),
            ),
            if (p.estAmi) ...[const SizedBox(width: 8), const BadgeAmi()],
          ],
        ),
        const SizedBox(height: 4),
        Center(
          child: Text('Membre depuis ${_moisPleins[p.dateInscription.month - 1]} '
              '${p.dateInscription.year}', style: typo.bodySmall),
        ),
        if (p.vitrine.genres.isNotEmpty) ...[
          const SizedBox(height: 14),
          GenresVitrine(genres: p.vitrine.genres),
        ],
        if (!_cestMoi && p.titresEnCommun > 0) ...[
          const SizedBox(height: 14),
          Center(
            child: _BoutonEnCommun(
                nombre: p.titresEnCommun, surTape: () => _ouvrirEnCommun(p)),
          ),
        ],
        const SizedBox(height: 22),
        if (!_cestMoi) ...[
          _BoutonSuivrePlein(
              abonne: p.estAbonne, enCours: _enCours, surTape: () => _basculerAbonnement(p)),
          const SizedBox(height: 20),
        ],
        Row(
            spacing: 8,
          children: [
            _Compteur(valeur: p.nbAbonnes, libelle: 'Abonnés',
                surTape: () => _ouvrirCommunaute(true)),
            _Compteur(valeur: p.nbAbonnements, libelle: 'Abonnements',
                surTape: () => _ouvrirCommunaute(false)),
            _Compteur(valeur: p.nbSeries, libelle: 'Séries'),
            // la recherche annonçait « N films » et le profil n'en disait rien
            _Compteur(valeur: p.nbFilms, libelle: 'Films'),
          ],
        ),
        if (!p.vitrine.epingles.vide) ...[
          const SizedBox(height: 28),
          SectionPreferes(epingles: p.vitrine.epingles),
        ],
        const SizedBox(height: 28),
        Text('Séries suivies', style: typo.titleMedium),
        const SizedBox(height: 12),
        CarrouselResultats(
            resultats: _series, surOuvrir: (r) => ouvrirFiche(context, r)),
        const SizedBox(height: 28),
        Text('Films vus', style: typo.titleMedium),
        const SizedBox(height: 12),
        CarrouselResultats(
            resultats: _films, surOuvrir: (r) => ouvrirFiche(context, r)),
        // masquée s'il n'a aucune collection publique
        RangeeCollections(
          collections: _collections,
          surOuvrir: _ouvrirCollection,
          entete: Padding(
            padding: const EdgeInsets.only(top: 28, bottom: 12),
            child: Text('Collections', style: typo.titleMedium),
          ),
        ),
        const SizedBox(height: 28),
        Text('Derniers avis', style: typo.titleMedium),
        const SizedBox(height: 12),
        FutureBuilder<List<AvisProfil>>(
          future: _avis,
          builder: (_, snap) {
            if (!snap.hasData) return const SizedBox(height: 40);
            final avis = snap.data!;
            if (avis.isEmpty) {
              return Text('Aucun avis pour l’instant.', style: typo.bodySmall);
            }
            return Column(
              children: [
                for (final a in avis)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _CarteAvis(avis: a, surTape: () => _ouvrirAvis(a)),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// « kenan t'invite » : la question d'une invitation, posée une seule fois.
class _FeuilleInvitation extends StatelessWidget {
  final ProfilPublic profil;
  const _FeuilleInvitation({required this.profil});

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: AvatarUtilisateur(
                  pseudo: profil.pseudo, avatar: profil.avatar, taille: 72),
            ),
            const SizedBox(height: 14),
            Text('${profil.pseudo} t’invite',
                style: typo.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(
                'Suis ce profil pour retrouver ses séries, ses films et ses '
                'avis dans ton activité.',
                style: typo.bodySmall, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text('Suivre ${profil.pseudo}',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Plus tard'),
            ),
          ],
        ),
      ),
    );
  }
}

class _BoutonSuivrePlein extends StatelessWidget {
  final bool abonne;
  final bool enCours;
  final VoidCallback surTape;
  const _BoutonSuivrePlein(
      {required this.abonne, required this.enCours, required this.surTape});

  @override
  Widget build(BuildContext context) {
    final enfant = enCours
        ? const SizedBox(
            width: 18, height: 18,
            child: CircularProgressIndicator(strokeWidth: 2))
        : Text(abonne ? 'Abonné' : 'Suivre');
    final surPresse = enCours ? null : surTape;
    return abonne
        ? OutlinedButton(onPressed: surPresse, child: enfant)
        : FilledButton(onPressed: surPresse, child: enfant);
  }
}

/// « 14 titres en commun » : un sujet de discussion, à ouvrir d'un geste.
class _BoutonEnCommun extends StatelessWidget {
  final int nombre;
  final VoidCallback surTape;
  const _BoutonEnCommun({required this.nombre, required this.surTape});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleMedium;
    return TextButton(
      onPressed: surTape,
      style: TextButton.styleFrom(
        backgroundColor: CouleursSW.glace,
        padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$nombre titre${nombre > 1 ? 's' : ''} en commun',
              style: style),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right,
              size: 20, color: CouleursSW.texteSecondaire),
        ],
      ),
    );
  }
}

class _Compteur extends StatelessWidget {
  final int valeur;
  final String libelle;
  final VoidCallback? surTape;
  const _Compteur({required this.valeur, required this.libelle, this.surTape});

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: surTape,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(
              children: [
                Text('$valeur', style: typo.titleLarge),
                const SizedBox(height: 2),
                Text(libelle, style: typo.labelSmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CarteAvis extends StatelessWidget {
  final AvisProfil avis;
  final VoidCallback surTape;
  const _CarteAvis({required this.avis, required this.surTape});

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: surTape,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Text(avis.titre,
                    style: typo.bodyMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
              if (avis.note != null) ...[
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: CouleursSW.etoile.withValues(alpha: .18),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('★ ${avis.note}/10',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: CouleursSW.etoile)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
