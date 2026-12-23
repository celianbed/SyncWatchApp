// Ma communauté — abonnés / abonnements d'un utilisateur, avec bouton Suivre.
import 'package:flutter/material.dart';

import '../api/client_api.dart';
import '../widgets/squelette.dart';
import '../widgets/verre.dart';
import '../modeles/modeles.dart';
import '../widgets/chargeur_async.dart';
import '../widgets/rangee_utilisateur.dart';
import 'ecran_profil_public.dart';

class EcranCommunaute extends StatefulWidget {
  final int idUtilisateur;
  final String titre;
  final bool abonnesDabord;

  const EcranCommunaute({
    super.key,
    required this.idUtilisateur,
    this.titre = 'Ma communauté',
    this.abonnesDabord = true,
  });

  @override
  State<EcranCommunaute> createState() => _EcranCommunauteState();
}

class _EcranCommunauteState extends State<EcranCommunaute> {
  late bool _abonnesActif = widget.abonnesDabord;
  late final Future<List<ResumeUtilisateur>> _abonnes = _charger('abonnes');
  late final Future<List<ResumeUtilisateur>> _abonnements = _charger('abonnements');

  Future<List<ResumeUtilisateur>> _charger(String type) async {
    final donnees =
        await api.get('/utilisateurs/${widget.idUtilisateur}/$type') as List;
    return [
      for (final u in donnees)
        ResumeUtilisateur.depuisJson(u as Map<String, dynamic>)
    ];
  }

  /// Sous-titre = relation (« Te suit »…), sinon compteurs.
  String _sousTitre(ResumeUtilisateur u) {
    if (u.estAbonne && u.meSuit) return 'Vous vous suivez';
    if (u.estAbonne) return 'Tu suis';
    if (u.meSuit) return 'Te suit';
    return '${u.nbSeries} séries · ${u.nbFilms} films';
  }

  void _ouvrir(ResumeUtilisateur u) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => EcranProfilPublic(idUtilisateur: u.idUtilisateur)));
  }

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.titre)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
            child: SelecteurVerre(
              libelles: const ['Abonnés', 'Abonnements'],
              choisi: _abonnesActif ? 0 : 1,
              surChoix: (i) => setState(() => _abonnesActif = i == 0),
            ),
          ),
          Expanded(
            child: ChargeurAsync<List<ResumeUtilisateur>>(
              future: _abonnesActif ? _abonnes : _abonnements,
              squelette: const SqueletteListe(nombre: 6, hauteur: 64),
              enfant: (liste) {
                if (liste.isEmpty) {
                  return Center(
                    child: Text(
                        _abonnesActif
                            ? 'Pas encore d’abonnés.'
                            : 'Pas encore d’abonnements.',
                        style: typo.bodySmall),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  itemCount: liste.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => RangeeUtilisateur(
                    utilisateur: liste[i],
                    sousTitre: _sousTitre(liste[i]),
                    surOuvrir: () => _ouvrir(liste[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
