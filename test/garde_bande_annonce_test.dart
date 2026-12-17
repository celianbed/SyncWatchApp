// Repli « Regarder sur YouTube » du feed Découverte : il doit apparaître pour
// toute bande-annonce illisible, y compris quand YouTube ne lève aucune
// erreur, et ne pas rester collé à la vidéo suivante.
import 'package:flutter_test/flutter_test.dart';
import 'package:syncwatch_mobile/widgets/garde_bande_annonce.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

YoutubePlayerValue _etat(PlayerState etat, [YoutubeError erreur = YoutubeError.none]) =>
    YoutubePlayerValue(playerState: etat, error: erreur);

void main() {
  late List<bool> annonces;
  late GardeBandeAnnonce garde;

  setUp(() {
    annonces = [];
    garde = GardeBandeAnnonce(surChangement: annonces.add);
  });
  tearDown(() => garde.dispose());

  testWidgets('erreur du lecteur : repli aussitôt', (tester) async {
    garde.nouvelleVideo(actif: true);
    garde.surValeur(_etat(PlayerState.unStarted, YoutubeError.sameAsNotEmbeddable));
    expect(garde.indisponible, isTrue);
    expect(annonces, [true]);
  });

  testWidgets('vidéo qui ne démarre jamais, sans erreur : repli après le délai',
      (tester) async {
    garde.nouvelleVideo(actif: true);
    garde.surValeur(_etat(PlayerState.unStarted));
    await tester.pump(const Duration(seconds: 9));
    expect(garde.indisponible, isFalse);
    await tester.pump(const Duration(seconds: 2));
    expect(garde.indisponible, isTrue);
    expect(annonces, [true]);
  });

  testWidgets('une vidéo qui finit par jouer retire le repli', (tester) async {
    garde.nouvelleVideo(actif: true);
    await tester.pump(const Duration(seconds: 11));
    expect(garde.indisponible, isTrue);
    garde.surValeur(_etat(PlayerState.playing));
    expect(garde.indisponible, isFalse);
    expect(annonces, [true, false]);
  });

  testWidgets('une vidéo qui joue ne déclenche jamais le délai', (tester) async {
    garde.nouvelleVideo(actif: true);
    garde.surValeur(_etat(PlayerState.playing));
    garde.surValeur(_etat(PlayerState.buffering));
    await tester.pump(const Duration(minutes: 1));
    expect(garde.indisponible, isFalse);
    expect(annonces, isEmpty);
  });

  testWidgets("l'erreur d'une vidéo ne passe pas à la suivante", (tester) async {
    garde.nouvelleVideo(actif: true);
    garde.surValeur(_etat(PlayerState.unStarted, YoutubeError.notEmbeddable));
    garde.nouvelleVideo(actif: true);
    expect(garde.indisponible, isFalse);
    expect(annonces, [true, false]);
    garde.dispose(); // le délai de la nouvelle vidéo court encore
  });

  testWidgets('écran masqué : le délai ne court pas', (tester) async {
    garde.nouvelleVideo(actif: true);
    garde.suspendre();
    await tester.pump(const Duration(minutes: 1));
    expect(garde.indisponible, isFalse);
    garde.reprendre();
    await tester.pump(const Duration(seconds: 11));
    expect(garde.indisponible, isTrue);
  });

  testWidgets('chargée onglet fermé : le délai part à la première ouverture',
      (tester) async {
    garde.nouvelleVideo(actif: false);
    await tester.pump(const Duration(minutes: 1));
    expect(garde.indisponible, isFalse);
    garde.reprendre();
    await tester.pump(const Duration(seconds: 11));
    expect(garde.indisponible, isTrue);
  });
}
