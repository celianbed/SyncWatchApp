// Choix des 3 séries et 3 films préférés, dans ce qu'on a déjà vu ou suivi.
import 'package:flutter/material.dart';

import '../api/client_api.dart';
import '../modeles/modeles.dart';
import '../theme.dart';
import '../widgets/affiche_tmdb.dart';
import '../widgets/chargeur_async.dart';
import '../widgets/verre.dart';

const _types = ['serie', 'film'];

class EcranEpingles extends StatefulWidget {
  final Epingles epingles;
  final String type; // onglet ouvert en premier
  const EcranEpingles({super.key, required this.epingles, this.type = 'serie'});

  @override
  State<EcranEpingles> createState() => _EcranEpinglesState();
}

class _EcranEpinglesState extends State<EcranEpingles> {
  late String _type = widget.type;
  late final Map<String, List<ResultatRecherche>> _choisis = {
    'serie': [...widget.epingles.series],
    'film': [...widget.epingles.films],
  };
  final _biblio = <String, Future<List<ResultatRecherche>>>{};
  final _filtre = TextEditingController();
  bool _enregistre = false;

  List<ResultatRecherche> get _miens => _choisis[_type]!;

  @override
  void initState() {
    super.initState();
    _biblio[_type] = _charger(_type);
  }

  @override
  void dispose() {
    _filtre.dispose();
    super.dispose();
  }

  // ignore : l'erreur est affichée par ChargeurAsync (cf. ecran_lien.dart)
  Future<List<ResultatRecherche>> _charger(String type) =>
      _lire(type)..ignore();

  Future<List<ResultatRecherche>> _lire(String type) async {
    final d =
        await api.get('/utilisateurs/moi/epinglables', params: {'type': type})
            as List;
    return [
      for (final t in d)
        ResultatRecherche.depuisJson(t as Map<String, dynamic>),
    ];
  }

  void _changerType(int i) => setState(() {
    _type = _types[i];
    _filtre.clear();
    _biblio[_type] ??= _charger(_type);
  });

  void _basculer(ResultatRecherche titre) {
    final deja = _miens.indexWhere(
      (t) => t.referenceTmdb == titre.referenceTmdb,
    );
    if (deja < 0 && _miens.length == Epingles.maximum) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Tu en as déjà 3. Retires-en un d’abord.'),
          ),
        );
      return;
    }
    setState(() => deja < 0 ? _miens.add(titre) : _miens.removeAt(deja));
  }

  Future<void> _enregistrer() async {
    if (_enregistre) return;
    setState(() => _enregistre = true);
    final navigateur = Navigator.of(context);
    try {
      // l'écriture fait recharger le profil dessous (révision de l'API)
      await api.put(
        '/utilisateurs/moi/epingles',
        corps: {
          'series': [for (final t in _choisis['serie']!) t.referenceTmdb],
          'films': [for (final t in _choisis['film']!) t.referenceTmdb],
        },
      );
      navigateur.pop();
    } on ExceptionApi catch (e) {
      if (!mounted) return;
      setState(() => _enregistre = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final serie = _type == 'serie';
    return Scaffold(
      appBar: AppBar(title: const Text('Tes préférés')),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          children: [
            SelecteurVerre(
              libelles: const ['Séries', 'Films'],
              choisi: _types.indexOf(_type),
              surChoix: _changerType,
            ),
            const SizedBox(height: 16),
            _Places(choisis: _miens, surRetirer: _basculer),
            const SizedBox(height: 16),
            TextField(
              controller: _filtre,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: serie
                    ? 'Chercher dans tes séries'
                    : 'Chercher dans tes films',
                prefixIcon: const Icon(
                  Icons.search,
                  color: CouleursSW.texteSecondaire,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ChargeurAsync<List<ResultatRecherche>>(
                future: _biblio[_type]!,
                surReessayer: () =>
                    setState(() => _biblio[_type] = _charger(_type)),
                enfant: (titres) => _Grille(
                  titres: _filtres(titres),
                  choisis: _miens,
                  surTape: _basculer,
                  vide: titres.isNotEmpty
                      ? 'Aucun titre à ce nom.'
                      : serie
                      ? 'Tu ne suis pas encore de série.'
                      : 'Tu n’as pas encore marqué de film comme vu.',
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        child: BoutonPrincipalVerre(
          libelle: _enregistre ? 'Enregistrement…' : 'Enregistrer',
          surTap: _enregistrer,
        ),
      ),
    );
  }

  List<ResultatRecherche> _filtres(List<ResultatRecherche> titres) {
    final cherche = _sansAccent(_filtre.text.trim());
    if (cherche.isEmpty) return titres;
    return [
      for (final t in titres)
        if (_sansAccent(t.titre).contains(cherche)) t,
    ];
  }
}

/// « Élite » se trouve en tapant « elite ».
String _sansAccent(String texte) {
  const avec = 'àâäáãçéèêëíìîïñóòôöõúùûüÿ';
  const sans = 'aaaaaceeeeiiiinooooouuuuy';
  return texte.toLowerCase().split('').map((c) {
    final i = avec.indexOf(c);
    return i < 0 ? c : sans[i];
  }).join();
}

/// Les 3 places, dans l'ordre où elles paraîtront sur le profil.
class _Places extends StatelessWidget {
  final List<ResultatRecherche> choisis;
  final ValueChanged<ResultatRecherche> surRetirer;
  const _Places({required this.choisis, required this.surRetirer});

  static const _largeur = 72.0, _hauteur = 108.0;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 0; i < Epingles.maximum; i++)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: i < choisis.length
              ? Semantics(
                  button: true,
                  label: 'Retirer ${choisis[i].titre}',
                  child: GestureDetector(
                    onTap: () => surRetirer(choisis[i]),
                    child: Stack(
                      children: [
                        AfficheTmdb(
                          chemin: choisis[i].affiche,
                          largeur: _largeur,
                          hauteur: _hauteur,
                        ),
                        const Positioned(
                          top: 4,
                          right: 4,
                          child: CircleAvatar(
                            radius: 11,
                            backgroundColor: Colors.black87,
                            child: Icon(
                              Icons.close,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : Container(
                  width: _largeur,
                  height: _hauteur,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: CouleursSW.surface.withValues(alpha: .5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: .08),
                    ),
                  ),
                  child: Text(
                    '${i + 1}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: CouleursSW.texteSecondaire,
                    ),
                  ),
                ),
        ),
    ],
  );
}

class _Grille extends StatelessWidget {
  final List<ResultatRecherche> titres;
  final List<ResultatRecherche> choisis;
  final ValueChanged<ResultatRecherche> surTape;
  final String vide;
  const _Grille({
    required this.titres,
    required this.choisis,
    required this.surTape,
    required this.vide,
  });

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    if (titres.isEmpty) {
      return Center(
        child: Text(vide, style: typo.bodySmall, textAlign: TextAlign.center),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.only(bottom: 16),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 2 / 3,
      ),
      itemCount: titres.length,
      itemBuilder: (_, i) {
        final titre = titres[i];
        final rang = choisis.indexWhere(
          (t) => t.referenceTmdb == titre.referenceTmdb,
        );
        return Semantics(
          button: true,
          selected: rang >= 0,
          label: titre.titre,
          child: GestureDetector(
            onTap: () => surTape(titre),
            child: LayoutBuilder(
              builder: (_, contraintes) => Stack(
                children: [
                  // l'affiche manque parfois : le titre reste lisible dessous
                  AfficheTmdb(
                    chemin: titre.affiche,
                    largeur: contraintes.maxWidth,
                    hauteur: contraintes.maxHeight,
                  ),
                  if (titre.affiche == null)
                    Positioned(
                      left: 6,
                      right: 6,
                      bottom: 8,
                      child: Text(
                        titre.titre,
                        style: typo.labelSmall,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  if (rang >= 0)
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: .35),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: CouleursSW.accent,
                            width: 3,
                          ),
                        ),
                        child: Center(
                          child: CircleAvatar(
                            radius: 16,
                            backgroundColor: CouleursSW.accent,
                            child: Text(
                              '${rang + 1}',
                              style: typo.titleMedium?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
