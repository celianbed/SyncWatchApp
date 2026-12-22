// Un QR code net à toute taille, dessiné module par module.
import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

class CodeQr extends StatelessWidget {
  final String donnees;
  final double taille;
  const CodeQr({super.key, required this.donnees, required this.taille});

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: taille,
    child: CustomPaint(
      painter: _PeintreQr(
        QrImage(QrCode(payload: QrPayload.fromString(donnees))),
        donnees,
      ),
    ),
  );
}

class _PeintreQr extends CustomPainter {
  /// Bord blanc exigé autour du code, en modules : sans lui, un lecteur ne le
  /// trouve pas sur un fond sombre.
  static const _marge = 4;

  final QrImage image;
  final String donnees;
  _PeintreQr(this.image, this.donnees);

  @override
  void paint(Canvas canvas, Size size) {
    final module = size.width / (image.moduleCount + 2 * _marge);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(module * 3)),
      Paint()..color = Colors.white,
    );
    // un seul tracé : des carrés peints un à un laissent un filet entre eux
    final trace = Path();
    for (var l = 0; l < image.moduleCount; l++) {
      for (var c = 0; c < image.moduleCount; c++) {
        if (image.isDark(l, c)) {
          trace.addRect(
            Rect.fromLTWH(
              (c + _marge) * module,
              (l + _marge) * module,
              module,
              module,
            ),
          );
        }
      }
    }
    canvas.drawPath(
      trace,
      Paint()
        ..color = Colors.black
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(_PeintreQr ancien) => ancien.donnees != donnees;
}
