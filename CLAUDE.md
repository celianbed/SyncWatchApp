# SyncWatch App — consignes pour Claude

App Flutter (iOS et Android) de SyncWatch. Elle consomme l'API du dépôt
`../SyncWatchAPI`, en prod sur `https://api.syncwatch.fr` (les versions 1.3
et avant appellent encore `syncwatch-b3tv.onrender.com` : ne jamais la couper). Le README
détaille la configuration de chaque système (push, liens, connexions, signature).

## Langue et conventions

- Répondre en français. Code, noms, commentaires et textes de l'interface sont
  en français : garder ce style.
- Commits en Conventional Commits, en français : `fix(accueil): …`,
  `feat(avis): …`. Quand le commit change le numéro de build, le dire dans le
  titre (`…, build 12`).
- Ne committer ou pousser que sur demande.

## Commandes

- `flutter analyze` : doit rester à « No issues found! ».
- `flutter test` : environ 230 tests, sans réseau.
- `flutter run` vise l'API de prod. Pour une API locale :
  `flutter run --dart-define=SYNCWATCH_API=http://127.0.0.1:8000`.
- Version de publication :
  1. incrémenter le numéro de build dans `pubspec.yaml` (`version: 1.1.0+N`),
     et la version elle-même pour une nouvelle version publique ;
  2. vider ce que le simulateur a laissé :
     `rm -rf build/native_assets/ios .dart_tool/flutter_build`. Sans ça, l'IPA
     reprend l'`objective_c.framework` du simulateur et Apple le refuse
     (erreurs 91169 et 90208, build 21) ;
  3. lancer `flutter build ipa --release`, qui produit
     `build/ios/ipa/syncwatch_mobile.ipa` ;
  4. l'envoi sur App Store Connect (Transporter) est fait par l'utilisateur.
- Version Android : `flutter pub get`, puis `flutter build appbundle --release`,
  qui produit `build/app/outputs/bundle/release/app-release.aab`. Si la
  compilation s'arrête sur `flutter_native_splash does not exist`, la relancer :
  l'erreur n'arrive que quand `pub get` tourne pendant la compilation. L'envoi
  dans la Play Console est fait par l'utilisateur.

## Architecture

- `lib/api/` : client HTTP (`client_api.dart`) et session (JWT dans le
  trousseau via `flutter_secure_storage`).
- `lib/ecrans/` : un fichier par écran. `lib/widgets/` : composants partagés.
  `lib/modeles/`, `lib/services/` (push), `lib/util/`.
- État : Provider. Thème : `lib/theme.dart` (sombre, Sora et Inter, polices
  embarquées dans `assets/google_fonts/`, sans téléchargement à l'exécution).
- Règles du look (validées par l'utilisateur, à tenir sur tout nouvel écran) :
  - violet : seulement le logo, le bouton principal, la progression et l'onglet
    actif. Or (`CouleursSW.etoile`) : seulement les étoiles et les notes. Pas
    de cyan, pas d'emoji dans les textes ;
  - fond bleu nuit, sans halo de couleur. La seule lumière vient d'une affiche,
    par `LumiereAffiche` (`lib/widgets/fond_glace.dart`) : la série en cours sur
    l'accueil, la série préférée sur un profil, l'affiche du titre sur sa
    fiche. `forcesLisibles` la baisse pour que les textes gris restent
    lisibles, même sur une affiche blanche (`test/lumiere_test.dart`).
- Icône iOS : `ios/Runner/AppIcon.icon` (Icon Composer, en verre). Il n'y a plus
  d'`AppIcon.appiconset`, et `flutter_launcher_icons` ne sert plus que pour
  Android.

## Pièges connus

- `vendor/youtube_player_iframe` est une **copie modifiée** du paquet. Les
  modifications sont marquées `PATCH SyncWatch`. Ne pas remplacer ce dossier
  par une version publiée sans reporter les patchs :
  - `playerId` n'accepte que `[A-Za-z0-9_]` : un tiret dans l'id YouTube
    cassait le lecteur, parce que l'id sert de nom de variable JavaScript ;
  - `close()` n'attend pas un lecteur qui n'est jamais devenu prêt ;
  - `_decideNavigation` ne laisse aucun lien du lecteur (logo, titre, chaîne)
    ouvrir YouTube ou remplacer la page.

  `test/lecteur_youtube_test.dart` couvre ces trois points, avec une fausse
  plateforme WebView.
- `YoutubePlayer` ne doit jamais changer de place dans l'arbre : recréé, il
  recharge la page et la vidéo reste arrêtée sur le logo YouTube (c'était le
  cas en tournant le téléphone).
- Les push ne se testent que sur un appareil réel : le simulateur n'a pas de
  jeton APNs.
- Android (`test/android_test.dart` couvre ces points) :
  - `PageGlaceAndroid` peint le fond bleu nuit sous chaque page. Sans elle, les
    écrans sont noirs ;
  - `res/xml/reseau.xml` autorise le HTTP vers `127.0.0.1` seulement. Le lecteur
    YouTube y sert sa page : sans cette règle, les bandes-annonces marchent en
    debug et échouent en release ;
  - le lien qui lance l'app arrive comme route de départ, et non par
    `didPushRouteInformation` : voir `EcouteLiens` ;
  - le canal de notifications `syncwatch` est créé dans `MainActivity.kt`. Son
    importance ne se change plus après la première installation ;
  - il n'y a pas de bouton Apple : un compte créé avec Apple ne peut pas se
    connecter sur Android.
- Ne jamais journaliser un jeton, un mot de passe ou un `id_token`.

## Exigences App Store

Ne pas retirer sans en parler :
- le signalement et le blocage (avis, profils, collections) : règle 1.2 sur
  les contenus publiés par les utilisateurs ;
- la suppression du compte depuis l'app : règle 5.1.1 (v) ;
- Sign in with Apple, tant que la connexion Google existe.

Compte pour les examinateurs Apple et Google : `review@syncwatch.app` (pseudo `demo`). À
garder : il sert à chaque nouvelle version. (`compte_demo2`, second
compte de la première revue, a été supprimé le 17/12/2026.)

## Façon de travailler

- Chaque bug corrigé reçoit un test de non-régression. Vérifier que ce test
  **échoue sur l'ancien code** avant de conclure.
- Avant de conclure qu'un bug vient d'un service externe (YouTube, TMDB),
  chercher la cause réelle dans l'app.

## Audit de logique et d'architecture

La skill `audit-archi` (lien vers celle de `../SyncWatchAPI`, qui couvre les
deux projets) cherche les cas oubliés, les états désynchronisés entre écrans,
les règles dupliquées entre l'app et l'API. Après la correction d'un bug,
chercher les problèmes du même genre ailleurs, pas seulement le cas signalé.

## Agents du projet (`.claude/agents/`)

- `relecteur-flutter` : relecture d'une branche ou d'un écran avant un build.
- `chasseur-echecs-silencieux` : erreurs avalées, écrans muets, actions qui
  échouent sans message.
- `chasseur-lenteurs` : appels API en série ou relancés à chaque rebuild, un
  appel par élément de liste, rebuilds trop larges, images trop grandes. Un
  appel API coûte 0,3 à 1,5 s (API aux États-Unis, base à Francfort).
