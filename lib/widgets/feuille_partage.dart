// Feuille « Partager ton profil » : le lien, l'invitation, l'image de story, et
// le réglage qui décide de ce que voit quelqu'un qui n'a pas l'app.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/client_api.dart';
import '../api/session.dart';
import '../ecrans/ecran_story.dart';
import '../services/partage.dart';
import '../theme.dart';
import '../util/liens.dart';
import 'feuille_verre.dart';

Future<void> ouvrirPartageProfil(BuildContext context) => afficherFeuille(
  context: context,
  isScrollControlled: true,
  builder: (_) => const _FeuillePartage(),
);

class _FeuillePartage extends StatefulWidget {
  const _FeuillePartage();

  @override
  State<_FeuillePartage> createState() => _FeuillePartageState();
}

class _FeuillePartageState extends State<_FeuillePartage> {
  bool _enCours = false;
  String? _erreur;

  Future<void> _basculerWeb(bool ouvert) async {
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      await context.read<Session>().mettreAJourProfil(profilPartage: ouvert);
    } on ExceptionApi catch (e) {
      // dans la feuille : un message du bas de l'écran serait caché derrière
      _erreur = e.message;
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    final moi = context.watch<Session>().utilisateur;
    if (moi == null) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(8, 20, 8, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('Partager ton profil', style: typo.titleLarge),
            ),
            _Choix(
              icone: Icons.link,
              titre: 'Envoyer mon profil',
              detail: lienProfil(moi.pseudo).replaceFirst('https://', ''),
              surTape: () => partagerLien(lienProfil(moi.pseudo)),
            ),
            _Choix(
              icone: Icons.person_add_alt_outlined,
              titre: 'Inviter un ami',
              detail: 'Son app lui proposera de te suivre',
              surTape: () => inviterUnAmi(moi.pseudo),
            ),
            _Choix(
              icone: Icons.auto_awesome_outlined,
              titre: 'Créer une image pour ta story',
              detail: 'Avec tes préférés et un code à scanner',
              surTape: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(
                  builder: (_) => EcranStory(idUtilisateur: moi.id),
                ),
              ),
            ),
            const Divider(height: 24, indent: 16, endIndent: 16),
            SwitchListTile.adaptive(
              value: moi.profilPartage,
              onChanged: _enCours ? null : _basculerWeb,
              activeTrackColor: CouleursSW.accent,
              title: Text('Visible sans l’app', style: typo.bodyMedium),
              subtitle: Text(
                moi.profilPartage
                    ? 'Toute personne qui a ton lien voit ton avatar, tes '
                          'chiffres, tes genres, tes préférés, tes collections '
                          'publiques et tes dernières notes.'
                    : 'Pour l’instant, seuls les membres de SyncWatch voient '
                          'ton profil.',
                style: typo.bodySmall,
              ),
            ),
            if (_erreur case final erreur?)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  erreur,
                  style: typo.bodySmall?.copyWith(color: CouleursSW.danger),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Choix extends StatelessWidget {
  final IconData icone;
  final String titre;
  final String detail;
  final VoidCallback surTape;
  const _Choix({
    required this.icone,
    required this.titre,
    required this.detail,
    required this.surTape,
  });

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return ListTile(
      leading: Icon(icone, color: CouleursSW.texteSecondaire, size: 24),
      title: Text(titre, style: typo.bodyMedium),
      subtitle: Text(
        detail,
        style: typo.bodySmall,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: surTape,
    );
  }
}
