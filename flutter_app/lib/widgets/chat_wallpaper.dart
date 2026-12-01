import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Fundo estilo papel de parede classico do WhatsApp com padrao discreto.
class ChatWallpaper extends StatelessWidget {
  const ChatWallpaper({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.chatWallpaper,
      child: CustomPaint(
        painter: _WallpaperDoodlePainter(),
        child: child,
      ),
    );
  }
}

class _WallpaperDoodlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFBEB5A6).withValues(alpha: 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    const stepX = 96.0;
    const stepY = 96.0;

    for (double y = 24; y < size.height + stepY; y += stepY) {
      for (double x = 20; x < size.width + stepX; x += stepX) {
        final offsetX = ((y ~/ stepY).isOdd) ? 38.0 : 0.0;
        final cx = x + offsetX;

        // Balao de chat minimalista
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(cx, y), width: 18, height: 13),
            const Radius.circular(5),
          ),
          paint,
        );

        // Circulo / emoji minimalista
        canvas.drawCircle(Offset(cx + 42, y + 36), 7, paint);

        // Estrela / ponto sutil
        canvas.drawLine(
          Offset(cx - 18, y + 48),
          Offset(cx - 10, y + 48),
          paint,
        );
        canvas.drawLine(
          Offset(cx - 14, y + 44),
          Offset(cx - 14, y + 52),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
