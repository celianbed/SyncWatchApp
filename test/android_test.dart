// Ce qu'Android fait autrement : le fond des pages, le bouton retour, et ce qui
// se règle hors du code Dart (liens, bandes-annonces) et ne casse qu'en version
// finale, une fois l'app installée depuis Google Play.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:syncwatch_mobile/api/client_api.dart';
import 'package:syncwatch_mobile/api/session.dart';
import 'package:syncwatch_mobile/ecrans/coquille.dart';
import 'package:syncwatch_mobile/services/liens_recus.dart';
import 'package:syncwatch_mobile/theme.dart';
import 'package:syncwatch_mobile/util/liens.dart';
import 'package:syncwatch_mobile/widgets/fond_glace.dart';

final _bleuNuit = find.byWidgetPredicate(
  (w) => w is CustomPaint && w.painter is BleuNuit,
);

/// Ne répond jamais : les écrans restent en chargement.
class _ApiMuette extends ClientApi {
  @override
  Future<dynamic> get(String chemin, {Map<String, String>? params}) =>
      Completer<dynamic>().future;
}

void main() {
  testWidgets(
    'chaque page a son fond bleu nuit',
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
    (testeur) async {
      final cle = GlobalKey<NavigatorState>();
      await testeur.pumpWidget(
        MaterialApp(
          theme: themeSyncWatch(),
          navigatorKey: cle,
          home: const Scaffold(body: Text('accueil')),
        ),
      );
      expect(_bleuNuit, findsOneWidget);

      cle.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('fiche')),
        ),
      );
      await testeur.pumpAndSettle();
      expect(
        find.ancestor(of: find.text('fiche'), matching: _bleuNuit),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'le retour d\'Android ramène à l\'accueil avant de quitter',
    variant: TargetPlatformVariant.only(TargetPlatform.android),
    (testeur) async {
      testeur.view.physicalSize = const Size(
        1080,
        2400,
      ); // debout : barre visible
      testeur.view.devicePixelRatio = 2.625;
      addTearDown(testeur.view.reset);
      api = _ApiMuette();
      await testeur.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => Session(),
          child: MaterialApp(theme: themeSyncWatch(), home: const Coquille()),
        ),
      );
      int onglet() => testeur
          .widget<NavigationBar>(find.byType(NavigationBar))
          .selectedIndex;

      await testeur.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.byIcon(Icons.search),
        ),
      );
      await testeur.pump();
      expect(onglet(), 2);

      // pris par l'app : on revient à l'accueil
      expect(await testeur.binding.handlePopRoute(), isTrue);
      await testeur.pump();
      expect(onglet(), 0);

      // laissé au système : l'app se ferme
      expect(await testeur.binding.handlePopRoute(), isFalse);
      await testeur.pump(const Duration(seconds: 1));
    },
  );

  testWidgets('un lien qui lance l\'app est gardé pour la suite', (
    testeur,
  ) async {
    addTearDown(() {
      testeur.platformDispatcher.clearDefaultRouteNameTestValue();
      lienEnAttente.value = null;
    });

    // ouverte depuis son icône : rien à retenir
    testeur.platformDispatcher.defaultRouteNameTestValue = '/';
    EcouteLiens();
    expect(lienEnAttente.value, isNull);

    // Android donne le lien comme route de départ
    testeur.platformDispatcher.defaultRouteNameTestValue =
        'https://syncwatch.fr/f/157336';
    EcouteLiens();
    expect((lienEnAttente.value! as LienTitre).referenceTmdb, 157336);

    // et Flutter ne s'en sert pas pour chercher une page à lui
    await testeur.pumpWidget(const MaterialApp(home: Text('accueil')));
    expect(find.text('accueil'), findsOneWidget);
    expect(testeur.takeException(), isNull);
  });

  group('le manifeste d\'Android', () {
    const dossier = 'android/app/src/main';
    final manifeste = File('$dossier/AndroidManifest.xml').readAsStringSync();

    test('demande les mêmes liens que ceux que l\'app sait ouvrir', () {
      final chemins = RegExp(
        'pathPrefix="([^"]+)"',
      ).allMatches(manifeste).map((m) => m[1]!).toSet();
      expect(chemins, {'/u/', '/s/', '/f/', '/c/'});
      for (final chemin in chemins) {
        expect(
          LienRecu.lire(Uri.parse('$urlSite${chemin}12')),
          isNotNull,
          reason: chemin,
        );
      }
      expect(manifeste, contains('android:autoVerify="true"'));
      expect(manifeste, contains('android:scheme="syncwatch"'));
    });

    test('laisse passer la page du lecteur, et rien d\'autre, sans HTTPS', () {
      expect(
        manifeste,
        contains('android:networkSecurityConfig="@xml/reseau"'),
      );
      expect(manifeste, isNot(contains('usesCleartextTraffic="true"')));
      final reseau = File('$dossier/res/xml/reseau.xml').readAsStringSync();
      expect(
        reseau,
        contains('<base-config cleartextTrafficPermitted="false"'),
      );
      expect(
        RegExp('<domain [^>]*>([^<]+)<').allMatches(reseau).map((m) => m[1]),
        ['127.0.0.1'],
      );
    });
  });
}
