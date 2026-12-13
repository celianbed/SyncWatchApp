// Connexion Google après le passage à google_sign_in 7.
//
// La v7 a tout changé : singleton à initialiser exactement une fois,
// `authenticate()` au lieu de `signIn()`, l'annulation devenue une exception,
// `signOut()` interdit avant `initialize()`. Ces tests remplacent la seule
// couche native (GoogleSignInPlatform) : tout le reste — le plugin, la Session,
// l'appel à l'API, le trousseau — tourne pour de vrai.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncwatch_mobile/api/client_api.dart';
import 'package:syncwatch_mobile/api/session.dart';
import 'package:syncwatch_mobile/ecrans/ecran_connexion.dart';
import 'package:syncwatch_mobile/theme.dart';

const _cleJeton = 'jeton_syncwatch';
const _idTokenGoogle = 'id-token-google';
const _jetonApi = 'jeton-api-syncwatch';

/// Doublure de la couche native : ce que renverraient le SDK Google
/// (Credential Manager sur Android, GoogleSignIn sur iOS).
class FausseCoucheGoogle extends GoogleSignInPlatform {
  final initialisations = <InitParameters>[];
  int authentifications = 0;
  int deconnexions = 0;

  /// Ce que doit faire le prochain `authenticate` : rendre un id_token
  /// (éventuellement nul), ou lever cette exception.
  String? idToken = _idTokenGoogle;
  GoogleSignInException? erreur;
  Object? erreurInitialisation;

  @override
  Future<void> init(InitParameters params) async {
    initialisations.add(params);
    final e = erreurInitialisation;
    if (e != null) {
      erreurInitialisation = null; // échoue une fois, puis fonctionne
      throw e;
    }
  }

  @override
  Future<AuthenticationResults?>? attemptLightweightAuthentication(
          AttemptLightweightAuthenticationParameters params) =>
      null;

  @override
  bool supportsAuthenticate() => true;

  @override
  Future<AuthenticationResults> authenticate(
      AuthenticateParameters params) async {
    authentifications++;
    final e = erreur;
    if (e != null) throw e;
    return AuthenticationResults(
      user: const GoogleSignInUserData(email: 'lea@gmail.com', id: '42'),
      authenticationTokens: AuthenticationTokenData(idToken: idToken),
    );
  }

  @override
  bool authorizationRequiresUserInteraction() => false;

  @override
  Future<ClientAuthorizationTokenData?> clientAuthorizationTokensForScopes(
          ClientAuthorizationTokensForScopesParameters params) async =>
      null;

  @override
  Future<ServerAuthorizationTokenData?> serverAuthorizationTokensForScopes(
          ServerAuthorizationTokensForScopesParameters params) async =>
      null;

  @override
  Future<void> signOut(SignOutParams params) async => deconnexions++;

  @override
  Future<void> disconnect(DisconnectParams params) async {}
}

/// API doublée : enregistre les appels, répond comme la vraie.
class FausseApi {
  final appels = <String>[];
  final corpsGoogle = <Map<String, dynamic>>[];
  int statutGoogle = 200;

  http.Client get client => MockClient((requete) async {
        appels.add('${requete.method} ${requete.url.path}');
        Map<String, Object?>? corps;
        switch ('${requete.method} ${requete.url.path}') {
          case 'POST /auth/google':
            corpsGoogle.add(jsonDecode(requete.body) as Map<String, dynamic>);
            if (statutGoogle != 200) {
              return http.Response(
                  jsonEncode({'detail': 'Jeton Google invalide'}), statutGoogle,
                  headers: {'content-type': 'application/json; charset=utf-8'});
            }
            corps = {'access_token': _jetonApi, 'token_type': 'bearer'};
          case 'GET /utilisateurs/moi':
            if (requete.headers['Authorization'] != 'Bearer $_jetonApi') {
              return http.Response('{"detail":"Jeton invalide"}', 401);
            }
            corps = {
              'id_utilisateur': 1,
              'adresse_mail': 'lea@gmail.com',
              'pseudo': 'lea',
              'avatar': null,
              'date_inscription': '2026-01-15T10:00:00',
              'statut_compte': 'actif',
              'est_verifie': true,
            };
        }
        if (corps == null) return http.Response('{"detail":"inattendu"}', 404);
        return http.Response(jsonEncode(corps), 200,
            headers: {'content-type': 'application/json; charset=utf-8'});
      });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FausseCoucheGoogle google;
  late FausseApi fausseApi;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    google = FausseCoucheGoogle();
    GoogleSignInPlatform.instance = google;
    reinitialiserGooglePourTests();
    fausseApi = FausseApi();
    api = ClientApi(client: fausseApi.client);
  });

  Future<String?> jetonAuTrousseau() =>
      const FlutterSecureStorage().read(key: _cleJeton);

  group('connexion', () {
    test("envoie l'id_token à l'API et range le jeton reçu au trousseau",
        () async {
      final session = Session();

      await session.connexionGoogle();

      expect(fausseApi.corpsGoogle, [
        {'id_token': _idTokenGoogle}
      ]);
      expect(session.connecte, isTrue);
      expect(session.utilisateur?.pseudo, 'lea');
      expect(await jetonAuTrousseau(), _jetonApi);
    });

    test('initialise avec le client « Web », audience vérifiée par l\'API',
        () async {
      await Session().connexionGoogle();

      expect(google.initialisations, hasLength(1));
      expect(google.initialisations.single.serverClientId,
          endsWith('.apps.googleusercontent.com'));
      // hors iOS, c'est google-services.json qui donne le client Android
      expect(google.initialisations.single.clientId, isNull);
    });

    test("sur iPhone, initialise aussi avec le client iOS", () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        await Session().connexionGoogle();
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
      expect(google.initialisations.single.clientId, googleClientIdIos);
    });

    test("n'initialise qu'une fois, même sur plusieurs connexions", () async {
      final session = Session();
      await session.connexionGoogle();
      await session.deconnexion();
      await Session().connexionGoogle();

      // v7 : initialize() doit être appelé exactement une fois
      expect(google.initialisations, hasLength(1));
      expect(google.authentifications, 2);
    });

    test("une initialisation ratée n'empêche pas de réessayer", () async {
      google.erreurInitialisation = const GoogleSignInException(
          code: GoogleSignInExceptionCode.unknownError);
      final session = Session();

      await expectLater(session.connexionGoogle(), throwsA(anything));
      await session.connexionGoogle();

      expect(google.initialisations, hasLength(2));
      expect(session.connecte, isTrue);
    });
  });

  group('échecs', () {
    test("annuler la feuille Google n'est pas une erreur", () async {
      google.erreur = const GoogleSignInException(
          code: GoogleSignInExceptionCode.canceled);
      final session = Session();

      await session.connexionGoogle(); // ne lève rien

      expect(session.connecte, isFalse);
      expect(fausseApi.appels, isEmpty, reason: "rien ne part vers l'API");
      expect(await jetonAuTrousseau(), isNull);
    });

    test('une erreur de configuration devient un message affichable',
        () async {
      google.erreur = const GoogleSignInException(
          code: GoogleSignInExceptionCode.clientConfigurationError);
      final session = Session();

      await expectLater(
          session.connexionGoogle(),
          throwsA(isA<ExceptionApi>().having(
              (e) => e.message, 'message', contains('Connexion Google'))));
      expect(session.connecte, isFalse);
      expect(await jetonAuTrousseau(), isNull);
    });

    test('sans id_token, on ne contacte pas l\'API', () async {
      google.idToken = null;
      final session = Session();

      await expectLater(session.connexionGoogle(), throwsA(isA<ExceptionApi>()));
      expect(fausseApi.appels, isEmpty);
      expect(session.connecte, isFalse);
    });

    test("un id_token refusé par l'API ne laisse aucune session", () async {
      fausseApi.statutGoogle = 401;
      final session = Session();

      await expectLater(session.connexionGoogle(), throwsA(isA<ExceptionApi>()));
      expect(session.connecte, isFalse);
      expect(await jetonAuTrousseau(), isNull);
    });
  });

  group('déconnexion', () {
    test('après Google : signOut, et le jeton quitte le trousseau', () async {
      final session = Session();
      await session.connexionGoogle();

      await session.deconnexion();
      await pumpEventQueue(); // signOut part sans être attendu

      expect(google.deconnexions, 1,
          reason: 'sinon le prochain « Continuer avec Google » reprend '
              "d'office le même compte");
      expect(session.connecte, isFalse);
      expect(await jetonAuTrousseau(), isNull);
    });

    test("sans avoir utilisé Google : ni initialize ni signOut", () async {
      // v7 interdit signOut avant initialize : un compte mot de passe ne doit
      // pas planter à la déconnexion
      FlutterSecureStorage.setMockInitialValues({_cleJeton: _jetonApi});
      final session = Session();
      await session.restaurer();

      await session.deconnexion();
      await pumpEventQueue();

      expect(google.initialisations, isEmpty);
      expect(google.deconnexions, 0);
      expect(await jetonAuTrousseau(), isNull);
    });
  });

  group('trousseau (flutter_secure_storage 10)', () {
    test('un jeton rangé par la version précédente rouvre la session',
        () async {
      // même clé qu'avant la montée de version : sinon tout le monde serait
      // déconnecté à la mise à jour, même sans souci de chiffrement
      FlutterSecureStorage.setMockInitialValues({_cleJeton: _jetonApi});
      final session = Session();

      await session.restaurer();

      expect(session.connecte, isTrue);
      expect(session.utilisateur?.pseudo, 'lea');
    });

    test('un jeton périmé renvoie proprement à la connexion', () async {
      FlutterSecureStorage.setMockInitialValues({_cleJeton: 'jeton-perime'});
      final session = Session();

      await session.restaurer();

      expect(session.connecte, isFalse);
      expect(session.pret, isTrue, reason: "l'écran de démarrage doit finir");
    });
  });

  group('écran de connexion', () {
    Future<void> ouvrir(WidgetTester tester) async {
      await tester.pumpWidget(ChangeNotifierProvider(
        create: (_) => Session(),
        child: MaterialApp(
            theme: themeSyncWatch(), home: const EcranConnexion()),
      ));
      await tester.pumpAndSettle();
    }

    Future<void> toucherGoogle(WidgetTester tester) async {
      final bouton = find.text('Continuer avec Google');
      await tester.ensureVisible(bouton);
      await tester.tap(bouton);
      await tester.pumpAndSettle();
    }

    testWidgets("annuler n'affiche aucun message", (tester) async {
      google.erreur = const GoogleSignInException(
          code: GoogleSignInExceptionCode.canceled);
      await ouvrir(tester);

      await toucherGoogle(tester);

      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('un échec affiche un message lisible', (tester) async {
      google.erreur = const GoogleSignInException(
          code: GoogleSignInExceptionCode.clientConfigurationError);
      await ouvrir(tester);

      await toucherGoogle(tester);

      expect(find.text('Connexion Google impossible. Réessaie.'),
          findsOneWidget);
    });
  });
}
