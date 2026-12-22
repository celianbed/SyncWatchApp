// Ce qui s'ouvre quand on touche un lien de SyncWatch.
import 'package:flutter/material.dart';

import '../api/client_api.dart';
import '../modeles/modeles.dart';
import '../util/liens.dart';
import '../widgets/chargeur_async.dart';
import '../widgets/squelette.dart';
import 'ecran_collection.dart';
import 'ecran_fiche_film.dart';
import 'ecran_fiche_serie.dart';
import 'ecran_profil_public.dart';

Widget ecranDuLien(LienRecu lien) => switch (lien) {
  LienProfil(:final pseudo, :final invitation) => _EcranProfilParPseudo(
    pseudo: pseudo,
    invitation: invitation,
  ),
  LienTitre(type: 'film', :final referenceTmdb) => EcranFicheFilm(
    referenceTmdb: referenceTmdb,
  ),
  LienTitre(:final referenceTmdb) => EcranFicheSerie(
    referenceTmdb: referenceTmdb,
  ),
  LienCollection(:final idCollection) => EcranCollection(
    idCollection: idCollection,
  ),
};

/// Un lien porte un pseudo, le profil s'ouvre avec un numéro : on demande
/// d'abord à l'API de qui il s'agit.
class _EcranProfilParPseudo extends StatefulWidget {
  final String pseudo;
  final bool invitation;
  const _EcranProfilParPseudo({required this.pseudo, required this.invitation});

  @override
  State<_EcranProfilParPseudo> createState() => _EcranProfilParPseudoState();
}

class _EcranProfilParPseudoState extends State<_EcranProfilParPseudo> {
  ProfilPublic? _profil;
  late Future<void> _recherche = _chercher();

  // ignore : l'erreur est affichée par ChargeurAsync, mais il ne s'abonne qu'à
  // l'image suivante, et une réponse immédiate le devancerait
  Future<void> _chercher() => _lire()..ignore();

  Future<void> _lire() async {
    final json = await api.get(
      '/utilisateurs/par-pseudo/${Uri.encodeComponent(widget.pseudo)}',
    );
    if (!mounted) return;
    setState(
      () => _profil = ProfilPublic.depuisJson(json as Map<String, dynamic>),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profil = _profil;
    if (profil != null) {
      return EcranProfilPublic(
        idUtilisateur: profil.idUtilisateur,
        profil: profil,
        invitation: widget.invitation,
      );
    }
    return Scaffold(
      appBar: AppBar(),
      body: ChargeurAsync<void>(
        future: _recherche,
        squelette: const SqueletteListe(nombre: 5),
        surReessayer: () => setState(() {
          _recherche = _chercher();
        }),
        enfant: (_) => const SizedBox.shrink(),
      ),
    );
  }
}
