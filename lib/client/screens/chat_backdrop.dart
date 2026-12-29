import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class ChatBackdrop extends StatelessWidget {
  const ChatBackdrop({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.colors.chat,
    child: CustomPaint(
      painter: context.colors.isDark
          ? null
          : const _ChatPattern(Color(0x137B42D0)),
      child: child,
    ),
  );
}

class _ChatPattern extends CustomPainter {
  const _ChatPattern(this.ink);

  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85;
    for (var y = 20.0, row = 0; y < size.height; y += 62, row++) {
      for (
        var x = 25.0 + (row.isEven ? 0 : 24), column = 0;
        x < size.width;
        x += 76, column++
      ) {
        switch ((row + column) % 3) {
          case 0:
            final rect = Rect.fromLTWH(x, y, 18, 11);
            canvas.drawRRect(
              RRect.fromRectAndRadius(rect, const Radius.circular(4)),
              pen,
            );
            canvas.drawPath(
              Path()
                ..moveTo(x + 4, y + 11)
                ..lineTo(x + 4, y + 15)
                ..lineTo(x + 9, y + 11),
              pen,
            );
            for (var dot = 0; dot < 3; dot++) {
              canvas.drawCircle(Offset(x + 5 + dot * 4, y + 5.5), 0.65, pen);
            }
          case 1:
            canvas.drawPath(
              Path()
                ..moveTo(x, y)
                ..lineTo(x + 2, y + 12)
                ..lineTo(x + 5, y + 8)
                ..lineTo(x + 11, y + 8)
                ..close(),
              pen,
            );
          case 2:
            canvas.drawLine(Offset(x, y + 4), Offset(x + 8, y + 4), pen);
            canvas.drawLine(Offset(x + 4, y), Offset(x + 4, y + 8), pen);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_ChatPattern oldDelegate) => ink != oldDelegate.ink;
}
