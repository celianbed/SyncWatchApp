// La feuille de partage d'iOS : un lien, une phrase avec un lien, une image.
import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';

import '../util/liens.dart';

/// Remplaçable dans les tests, où la feuille d'iOS n'existe pas.
@visibleForTesting
Future<void> Function(ShareParams) envoi = SharePlus.instance.share;

/// Le lien seul : Messages et les autres en tirent un aperçu avec l'affiche.
Future<void> partagerLien(String lien) =>
    envoi(ShareParams(uri: Uri.parse(lien)));

Future<void> inviterUnAmi(String pseudo) => envoi(
  ShareParams(
    text:
        'Suis-moi sur SyncWatch pour voir ce que je regarde : '
        '${lienProfil(pseudo, invitation: true)}',
  ),
);

Future<void> partagerImage(Uint8List png) => envoi(
  ShareParams(
    files: [XFile.fromData(png, mimeType: 'image/png')],
    fileNameOverrides: const ['syncwatch.png'],
  ),
);
