import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

/// A QR code of [data]. Always dark on white, which every camera can read.
class ContactQr extends StatelessWidget {
  const ContactQr({required this.data, required this.size, super.key});

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'QR code with your contact details',
    child: CustomPaint(size: Size.square(size), painter: _QrPainter(data)),
  );
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.data);

  final String data;
  late final QrImage _image = QrImage(
    QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M),
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final count = _image.moduleCount;
    // Four empty squares all round, as the QR standard asks.
    final cell = size.width / (count + 8);
    final path = Path();
    for (var row = 0; row < count; row++) {
      for (var column = 0; column < count; column++) {
        if (_image.isDark(row, column)) {
          path.addRect(
            Rect.fromLTWH((column + 4) * cell, (row + 4) * cell, cell, cell),
          );
        }
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF1D2226)
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.data != data;
}
