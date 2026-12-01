import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

class AppBrandLogo extends StatelessWidget {
  const AppBrandLogo({
    super.key,
    this.size = 76,
    this.showTitle = true,
  });

  final double size;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _WhatsAppBubblePainter(),
            child: Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: size * 0.03, left: size * 0.02),
                child: Icon(
                  Icons.call,
                  color: Colors.white,
                  size: size * 0.46,
                ),
              ),
            ),
          ),
        ),
        if (showTitle) ...[
          const SizedBox(height: 14),
          const Text(
            'WhatsApp',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: AppTheme.primaryDark,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ],
    );
  }
}

class _WhatsAppBubblePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.52, size.height * 0.48);
    final radius = size.width * 0.44;

    final path = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));

    // Cauda do balao no canto inferior esquerdo (estilo classico do WhatsApp)
    final tail = Path()
      ..moveTo(center.dx - radius * 0.72, center.dy + radius * 0.45)
      ..lineTo(size.width * 0.06, size.height * 0.94)
      ..lineTo(center.dx - radius * 0.28, center.dy + radius * 0.86)
      ..close();

    final bubble = Path.combine(PathOperation.union, path, tail);

    // Sombra sutil
    canvas.drawShadow(bubble, Colors.black.withValues(alpha: 0.25), 6, true);

    // Preenchimento verde oficial WhatsApp
    final fillPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF5BF577), Color(0xFF25D366), Color(0xFF12B954)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(bubble, fillPaint);

    // Contorno branco
    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.065
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(bubble, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
