// Signalement et blocage — exigés par la directive 1.2 de l'App Store dès
// qu'une app laisse ses utilisateurs publier du texte visible par d'autres.
//
// Les deux gestes ont des rôles distincts : le blocage agit immédiatement et
// n'engage que vous ; le signalement alerte l'éditeur, qui tranchera.
import 'package:flutter/material.dart';

import '../api/client_api.dart';
import '../theme.dart';

/// Motifs proposés, dans l'ordre de gravité. La liste est fermée côté API :
/// elle se traite plus vite qu'un texte libre, et elle guide la personne.
const _motifs = {
  'haine': 'Propos haineux',
  'harcelement': 'Harcèlement',
  'contenu_sexuel': 'Contenu sexuel',
  'spoiler': 'Spoiler non signalé',
  'spam': 'Spam ou publicité',
  'autre': 'Autre',
};

/// Ouvre la feuille de signalement : [idAvis], [idCollection] ou [idVise],
/// une seule cible. Renvoie vrai si le signalement est parti (le contenu
/// disparaît alors de la vue de celui qui l'a signalé).
Future<bool> ouvrirSignalement(
  BuildContext context, {
  int? idAvis,
  int? idCollection,
  int? idVise,
  required String quoi,
}) async {
  assert([idAvis, idCollection, idVise].where((c) => c != null).length == 1,
      'une cible et une seule');
  final messager = ScaffoldMessenger.of(context);

  final saisie = await showModalBottomSheet<({String motif, String? precision})>(
    context: context,
    // six motifs, le champ de précision et le clavier dépassent la hauteur
    // d'une feuille ordinaire : on la laisse grandir, et défiler.
    isScrollControlled: true,
    builder: (_) => _FeuilleSignalement(quoi: quoi),
  );
  if (saisie == null) return false;

  try {
    await api.post('/signalements', corps: {
      'id_avis': ?idAvis,
      'id_collection': ?idCollection,
      'id_vise': ?idVise,
      'motif': saisie.motif,
      'precision': ?saisie.precision,
    });
    messager.showSnackBar(const SnackBar(
        content: Text('Signalement envoyé. Nous l\'examinons sous 24 h.')));
    return true;
  } on ExceptionApi catch (e) {
    messager.showSnackBar(SnackBar(content: Text(e.message)));
    return false;
  }
}

/// Longueur maximale de la précision, la même que l'API.
const longueurPrecision = 500;

/// Le motif d'abord, puis une précision facultative : sans elle, un « Autre »
/// arrivait sans un mot d'explication.
class _FeuilleSignalement extends StatefulWidget {
  final String quoi;
  const _FeuilleSignalement({required this.quoi});

  @override
  State<_FeuilleSignalement> createState() => _FeuilleSignalementState();
}

class _FeuilleSignalementState extends State<_FeuilleSignalement> {
  String? _motif;
  final _precision = TextEditingController();

  @override
  void dispose() {
    _precision.dispose();
    super.dispose();
  }

  void _envoyer() {
    final texte = _precision.text.trim();
    Navigator.of(context)
        .pop((motif: _motif!, precision: texte.isEmpty ? null : texte));
  }

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return Padding(
      // la feuille remonte au-dessus du clavier
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 4),
                child: Text('Signaler ${widget.quoi}', style: typo.titleLarge),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                child: Text(
                    'Nous examinons les signalements sous 24 heures. '
                    'Le contenu disparaît de votre vue immédiatement.',
                    style: typo.bodySmall),
              ),
              RadioGroup<String>(
                groupValue: _motif,
                onChanged: (motif) => setState(() => _motif = motif),
                child: Column(
                  children: [
                    for (final entree in _motifs.entries)
                      RadioListTile<String>(
                        value: entree.key,
                        title: Text(entree.value),
                        activeColor: CouleursSW.accent,
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 12),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                child: TextField(
                  controller: _precision,
                  maxLength: longueurPrecision,
                  minLines: 2,
                  maxLines: 4,
                  style: typo.bodyMedium,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Précision (facultatif)',
                    hintText: 'Ce qui pose problème, en quelques mots',
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _motif == null ? null : _envoyer,
                    child: const Text('Envoyer le signalement'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Demande confirmation puis bloque. Renvoie vrai si le blocage a eu lieu.
Future<bool> confirmerBlocage(BuildContext context,
    {required int idUtilisateur, required String pseudo}) async {
  final messager = ScaffoldMessenger.of(context);
  final confirme = await showDialog<bool>(
    context: context,
    builder: (contexteDialogue) => AlertDialog(
      title: Text('Bloquer $pseudo ?'),
      content: const Text(
          'Vous ne verrez plus ses avis ni son profil, et cette personne ne '
          'verra plus les vôtres. Vos abonnements mutuels seront rompus. '
          'Elle n\'en sera pas informée.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(contexteDialogue).pop(false),
            child: const Text('Annuler')),
        TextButton(
            onPressed: () => Navigator.of(contexteDialogue).pop(true),
            child: const Text('Bloquer',
                style: TextStyle(color: CouleursSW.danger))),
      ],
    ),
  );
  if (confirme != true) return false;

  try {
    await api.post('/utilisateurs/$idUtilisateur/bloquer');
    messager.showSnackBar(SnackBar(content: Text('$pseudo est bloqué')));
    return true;
  } on ExceptionApi catch (e) {
    messager.showSnackBar(SnackBar(content: Text(e.message)));
    return false;
  }
}
