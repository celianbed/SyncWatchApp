// Push notifications — Android (FCM) et iOS (FCM relayé vers APNs).
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../api/client_api.dart';
import '../widgets/notifications.dart';

/// Navigateur racine : permet d'ouvrir une fiche depuis un tap sur une notification.
final navigatorKey = GlobalKey<NavigatorState>();

/// Réception en arrière-plan / app terminée (doit être top-level).
/// Le système affiche la notif tout seul (payload « notification ») : rien à faire.
@pragma('vm:entry-point')
Future<void> _surMessageArrierePlan(RemoteMessage message) async {}

abstract final class Push {
  static bool _fait = false;
  static bool _ecouteurs = false; // posés une seule fois, même après un échec
  static int? _idAppareil; // pour désinscrire l'appareil à la déconnexion

  /// À appeler une fois connecté (le POST /appareils exige le jeton). Idempotent.
  static Future<void> initialiser() async {
    if (_fait) return;
    _fait = true;
    try {
      await Firebase.initializeApp();
      final messaging = FirebaseMessaging.instance;

      final autorisation = await messaging.requestPermission();
      if (autorisation.authorizationStatus == AuthorizationStatus.denied) {
        // refus : inutile d'enregistrer un appareil qui ne recevra rien.
        // Tracé, sinon l'absence de push est indiscernable d'une panne.
        // `_fait` repart à false pour qu'un réglage réactivé plus tard soit
        // pris en compte ; iOS ne repose pas la question, donc pas de risque
        // de redemander l'autorisation en boucle.
        _fait = false;
        debugPrint('Push : notifications refusées par l\'utilisateur '
            '(Réglages > SyncWatch > Notifications)');
        return;
      }
      debugPrint('Push : autorisation ${autorisation.authorizationStatus}');
      // sans ça, iOS n'affiche aucune notification quand l'app est au premier plan
      await messaging.setForegroundNotificationPresentationOptions(
          alert: true, badge: true, sound: true);

      if (!_ecouteurs) {
        _ecouteurs = true;
        FirebaseMessaging.onBackgroundMessage(_surMessageArrierePlan);
        // getToken/onTokenRefresh sont dépréciés (firebase_messaging 17) au
        // profit de register()/onRegistered, qui donnent un identifiant
        // d'installation (FID) et non plus un jeton FCM — l'API devrait alors
        // envoyer avec `fids=` au lieu de `tokens=`. C'est un changement de
        // protocole app ↔ API à mener d'un bloc (les anciennes versions de
        // l'app enverront encore des jetons) : pas dans une montée de version.
        // ignore: deprecated_member_use
        messaging.onTokenRefresh.listen(_enregistrer);
        // tap sur la notif → ouvre sa cible (app en fond, puis app à froid)
        FirebaseMessaging.onMessageOpenedApp.listen(_ouvrir);
        // reçue app ouverte : la pastille de la cloche doit la compter
        FirebaseMessaging.onMessage.listen((_) => actualiserNonLues());
      }

      final jeton = await _jetonFcm(messaging);
      if (jeton == null) {
        // rien n'a été enregistré : ne pas verrouiller l'état « fait », sinon
        // aucune nouvelle tentative n'a lieu de toute la vie du processus.
        _fait = false;
        debugPrint('Push : aucun jeton FCM, appareil non enregistré');
      } else {
        await _enregistrer(jeton);
      }

      final initial = await messaging.getInitialMessage();
      if (initial != null) _ouvrir(initial);
    } catch (e) {
      _fait = false; // on pourra réessayer (ex. Firebase pas encore configuré)
      debugPrint('Push : initialisation impossible ($e)');
    }
  }

  /// Nombre de tentatives d'obtention du jeton APNs, espacées d'une seconde.
  /// iOS ne démarre l'enregistrement qu'à `requestPermission()`, et le premier
  /// aller-retour avec Apple dépasse volontiers cinq secondes sur une
  /// installation neuve — c'était l'ancienne limite, et elle expirait.
  static const _essaisApns = 20;

  /// Sur iOS, FCM ne peut rien donner tant qu'APNs ne lui a pas remis son jeton.
  /// Le simulateur, lui, n'en fournit jamais : on abandonne proprement.
  static Future<String?> _jetonFcm(FirebaseMessaging messaging) async {
    if (Platform.isIOS) {
      var jetonApns = await messaging.getAPNSToken();
      for (var essai = 1; jetonApns == null && essai <= _essaisApns; essai++) {
        await Future.delayed(const Duration(seconds: 1));
        jetonApns = await messaging.getAPNSToken();
        if (jetonApns != null) {
          debugPrint('Push : jeton APNs obtenu après $essai s');
        }
      }
      if (jetonApns == null) {
        debugPrint('Push : aucun jeton APNs après $_essaisApns s — '
            'simulateur, appareil hors ligne, ou réseau bloquant APNs');
        return null;
      }
    }
    // ignore: deprecated_member_use — voir onTokenRefresh dans initialiser()
    return messaging.getToken();
  }

  static Future<void> _enregistrer(String jeton) async {
    try {
      final reponse = await api.post('/appareils', corps: {
        'jeton_notif': jeton,
        'plateforme': Platform.isIOS ? 'ios' : 'android',
      }) as Map<String, dynamic>;
      _idAppareil = reponse['id_appareil'] as int?;
      debugPrint('Push : appareil enregistré (id $_idAppareil)');
    } catch (e) {
      // l'app reste utilisable sans push, mais l'échec était jusqu'ici muet :
      // une table `appareil` vide ne disait pas si le POST avait échoué,
      // si le jeton manquait, ou si l'autorisation avait été refusée.
      debugPrint('Push : enregistrement de l\'appareil refusé — $e');
    }
  }

  /// À la déconnexion : cet appareil ne doit plus recevoir les notifs du compte
  /// quitté. À appeler tant que le jeton d'accès est encore valide.
  static Future<void> oublier() async {
    final id = _idAppareil;
    _idAppareil = null;
    _fait = false; // la prochaine connexion réenregistrera l'appareil
    if (id == null) return;
    try {
      await api.delete('/appareils/$id');
    } catch (_) {
      // hors ligne : le jeton sera de toute façon réattribué au prochain compte
    }
  }

  static void _ouvrir(RemoteMessage message) => ouvrirDepuisPush(message.data);

  /// Tap sur un push : la notification devient lue, puis sa cible s'ouvre.
  /// Seuls les push de diffusion et de recommandation (`reference_tmdb`)
  /// ouvraient quelque chose ; un push d'abonnement ne menait nulle part, et
  /// aucun ne marquait sa notification lue : la pastille la comptait encore.
  @visibleForTesting
  static void ouvrirDepuisPush(Map<String, dynamic> donnees) {
    int? entier(String cle) => int.tryParse('${donnees[cle] ?? ''}');
    final idNotification = entier('id_notification');
    if (idNotification != null) marquerNotificationLue(idNotification);
    final ecran = ecranDeNotification(
        cible: donnees['cible'] as String?,
        referenceTmdb: entier('reference_tmdb'),
        idCollection: entier('id_collection'),
        idActeur: entier('id_acteur'));
    if (ecran != null) {
      navigatorKey.currentState
          ?.push(MaterialPageRoute(builder: (_) => ecran));
    }
  }
}
