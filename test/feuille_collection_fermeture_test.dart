// Feuille « Nouvelle collection » : on doit toujours pouvoir la quitter, par
// le bouton Annuler ou en la tirant vers le bas comme une feuille iOS, même
// clavier ouvert sur un petit écran (le contenu défile alors et captait le
// geste : impossible de fermer).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syncwatch_mobile/theme.dart';
import 'package:syncwatch_mobile/widgets/collections.dart';

/// Ouvre la feuille et rend ce qu'elle renvoie, dans [resultat].
Future<void> ouvrir(WidgetTester tester, List<Object?> resultat,
    {bool clavier = false}) async {
  // iPhone SE : le plus petit écran, là où le contenu déborde.
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  if (clavier) {
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
  }
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: themeSyncWatch().copyWith(platform: TargetPlatform.iOS),
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () async => resultat.add(await saisirCollection(context)),
          child: const Text('ouvrir'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('ouvrir'));
  await tester.pumpAndSettle();
  expect(find.text('Nouvelle collection'), findsOneWidget);
}

void main() {
  testWidgets('le bouton Annuler ferme la feuille sans rien créer',
      (tester) async {
    final resultat = <Object?>[];
    await ouvrir(tester, resultat, clavier: true);
    await tester.enterText(find.byType(TextField).first, 'test');
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(find.text('Nouvelle collection'), findsNothing);
    expect(resultat, [null]);
  });

  testWidgets("tirer l'en-tête vers le bas ferme la feuille, clavier ouvert",
      (tester) async {
    final resultat = <Object?>[];
    await ouvrir(tester, resultat, clavier: true);
    await tester.fling(find.text('Nouvelle collection'), const Offset(0, 300), 1500);
    await tester.pumpAndSettle();
    expect(find.text('Nouvelle collection'), findsNothing);
    expect(resultat, [null]);
  });

  testWidgets('tirer le formulaire vers le bas depuis le haut ferme la feuille',
      (tester) async {
    final resultat = <Object?>[];
    await ouvrir(tester, resultat, clavier: true);
    await tester.drag(find.text('Nom'), const Offset(0, 250));
    await tester.pumpAndSettle();
    expect(find.text('Nouvelle collection'), findsNothing);
    expect(resultat, [null]);
  });

  testWidgets('faire défiler le formulaire vers le haut ne ferme pas la feuille',
      (tester) async {
    final resultat = <Object?>[];
    await ouvrir(tester, resultat, clavier: true);
    await tester.drag(find.text('Nom'), const Offset(0, -150));
    await tester.pumpAndSettle();
    expect(find.text('Nouvelle collection'), findsOneWidget);
    expect(resultat, isEmpty);
  });
}
