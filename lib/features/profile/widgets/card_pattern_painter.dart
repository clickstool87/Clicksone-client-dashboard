import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/business_card.dart';

/// Draws the card's pattern in its accent colour, quiet enough to read over.
class CardPatternPainter extends CustomPainter {
  const CardPatternPainter(this.pattern, this.color);

  final CardPattern pattern;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    switch (pattern) {
      case CardPattern.none:
        return;
      case CardPattern.lines:
        for (var x = -size.height; x < size.width; x += 11) {
          canvas.drawLine(
            Offset(x, size.height),
            Offset(x + size.height, 0),
            line,
          );
        }
      case CardPattern.dots:
        final dot = Paint()..color = color;
        for (var row = 0; row * 11 < size.height; row++) {
          for (var x = row.isEven ? 5.5 : 11.0; x < size.width; x += 11) {
            canvas.drawCircle(Offset(x, row * 11 + 5.5), 1.2, dot);
          }
        }
      case CardPattern.waves:
        for (var y = 0.0; y < size.height + 10; y += 13) {
          final path = Path()..moveTo(0, y);
          for (var x = 0.0; x <= size.width; x += 4) {
            path.lineTo(x, y + math.sin(x / size.width * math.pi * 4) * 6);
          }
          canvas.drawPath(path, line);
        }
    }
  }

  @override
  bool shouldRepaint(CardPatternPainter old) =>
      old.pattern != pattern || old.color != color;
}
