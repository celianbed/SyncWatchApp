# SyncWatch App

Application mobile (Flutter, iOS et Android) du projet SyncWatch : suivi de séries et
de films, marquage des épisodes vus, prochain épisode à regarder, avis,
statistiques et notifications de diffusion.

Consomme l'API du dépôt séparé `SyncWatchAPI`.

## Stack

Flutter (iOS et Android) · Provider · flutter_secure_storage (JWT dans le trousseau) ·
charte graphique et maquettes Figma (dark, Sora/Inter).

## Lancer en local

```bash
flutter run                      # API en prod (https://api.syncwatch.fr)
flutter run --dart-define=SYNCWATCH_API=http://127.0.0.1:8000   # API locale
```

L'app vise le simulateur iOS ; l'URL de l'API se change au lancement via
`--dart-define=SYNCWATCH_API=…`.

## Configuration iOS

Quatre choses ne vivent pas dans le code et doivent être en place avant de
compiler pour un vrai appareil :

- **Notifications** — la capability *Push Notifications* passe par
  `ios/Runner/Runner.entitlements` (`aps-environment`). Xcode bascule seul sur
  `production` à l'archivage. Il faut en plus une clé APNs (.p8) déposée dans la
  console Firebase, sans quoi FCM ne peut rien remettre à APNs.
- **Sign in with Apple** — capability déclarée dans le même fichier
  d'entitlements, et à activer sur l'App ID dans le portail Apple Developer.
- **Liens universels** — `applinks:syncwatch.fr` dans les entitlements ; la
  capability *Associated Domains* doit être activée sur l'App ID. iOS vérifie
  l'association auprès de l'API (`/.well-known/apple-app-site-association`).
  Le simulateur ne teste que le schéma `syncwatch://` :

  ```bash
  xcrun simctl openurl booted 'syncwatch://u/pseudo?i=1'
  ```

- **Google Sign-In** — dépend de deux clés d'`Info.plist` dérivées de
  `GoogleService-Info.plist`. Après tout changement de projet Firebase :

  ```bash
  ./ios/scripts/configurer_google_signin.sh
  ```

- **Polices** — Sora et Inter sont embarquées dans `assets/google_fonts/` et le
  téléchargement à l'exécution est coupé (`allowRuntimeFetching = false`), pour
  que la typographie soit juste dès le premier lancement et hors ligne. Ajouter
  une graisse au thème suppose d'ajouter le `.ttf` correspondant, nommé
  `Famille-Variante.ttf` — `test/polices_test.dart` le vérifie.

Le simulateur ne délivre pas de jeton APNs : les push se testent sur un appareil
réel (l'app le détecte et n'enregistre alors aucun appareil).

## Configuration Android

- **Signature** : `android/key.properties` et le fichier `.jks` qu'il désigne,
  tous deux hors du dépôt. Sans eux, la version release est signée avec la clé de
  debug et Google Play la refuse. En garder une copie ailleurs que sur le Mac.
- **Connexion Google** : Firebase doit connaître l'empreinte SHA-1 de chaque clé
  qui signe l'app. Il y en a deux : la clé d'envoi (`key.properties`) et la clé
  de Google Play, à copier depuis la Play Console (Intégrité de l'app). Sans la
  seconde, la connexion Google échoue sur l'app téléchargée depuis le Play Store.
- **Liens** : le manifeste déclare `syncwatch.fr` et le schéma `syncwatch://`.
  Android vérifie l'association auprès de l'API
  (`/.well-known/assetlinks.json`), qui a besoin de l'empreinte SHA-256 de ces
  mêmes clés dans la variable `EMPREINTES_ANDROID`. Pour essayer :

  ```bash
  adb shell am start -a android.intent.action.VIEW -d 'syncwatch://u/pseudo'
  ```

- **Notifications** : elles passent par le canal `syncwatch`, créé au premier
  lancement. L'icône est `res/drawable/ic_notification.xml`, en blanc sur fond
  transparent comme Android le demande.

```bash
flutter pub get
flutter build appbundle --release   # build/app/outputs/bundle/release/app-release.aab
```

## Tests

```bash
flutter test
```
