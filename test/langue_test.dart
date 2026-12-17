// L'app déclarait l'anglais par défaut : les textes de Flutter lui-même
// (« Copy / Paste », bulle « Back ») sortaient en anglais au milieu d'une
// interface française. Ce test verrouille la déclaration du français.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syncwatch_mobile/util/langue.dart';

void main() {
  testWidgets('les textes système de Flutter sont en français', (tester) async {
    late MaterialLocalizations textes;
    await tester.pumpWidget(MaterialApp(
      locale: localeApp,
      supportedLocales: localesPrisesEnCharge,
      localizationsDelegates: deleguesLocalisation,
      home: Builder(builder: (context) {
        textes = MaterialLocalizations.of(context);
        return const SizedBox();
      }),
    ));
    expect(textes.backButtonTooltip, 'Retour');
    expect(textes.pasteButtonLabel, 'Coller');
  });

  test('le français est la seule langue déclarée', () {
    expect(localesPrisesEnCharge, [const Locale('fr')]);
  });
}
