import 'package:flutter/material.dart';

class SafetyCityArt extends StatelessWidget {
  final double height;

  const SafetyCityArt({super.key, this.height = 260});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _SafetyCityPainter()),
    );
  }
}

class _SafetyCityPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sky = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFEAF7FF), Color(0xFFD7ECFF), Color(0xFF8CC8EC)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Offset.zero & size);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(28)),
      sky,
    );

    final cloud = Paint()..color = Colors.white.withValues(alpha: 0.9);
    _cloud(canvas, cloud, Offset(size.width * 0.18, size.height * 0.24), 0.9);
    _cloud(canvas, cloud, Offset(size.width * 0.72, size.height * 0.16), 0.7);

    final buildingPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFB9E6FF), Color(0xFF4AA8DF)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, size.height * 0.24, size.width, size.height * 0.5));

    final base = size.height * 0.78;
    final buildings = [
      Rect.fromLTWH(size.width * 0.48, size.height * 0.38, size.width * 0.08, base - size.height * 0.38),
      Rect.fromLTWH(size.width * 0.58, size.height * 0.28, size.width * 0.12, base - size.height * 0.28),
      Rect.fromLTWH(size.width * 0.73, size.height * 0.42, size.width * 0.09, base - size.height * 0.42),
      Rect.fromLTWH(size.width * 0.84, size.height * 0.33, size.width * 0.11, base - size.height * 0.33),
    ];
    for (final rect in buildings) {
      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(8)), buildingPaint);
    }

    final hill = Paint()..color = const Color(0xFFC8ECFF);
    final hillPath = Path()
      ..moveTo(0, size.height * 0.72)
      ..quadraticBezierTo(size.width * 0.42, size.height * 0.58, size.width, size.height * 0.7)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(hillPath, hill);

    final road = Paint()..color = const Color(0xFF5EA8D1);
    final roadPath = Path()
      ..moveTo(0, size.height * 0.82)
      ..quadraticBezierTo(size.width * 0.46, size.height * 0.92, size.width, size.height * 0.82)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(roadPath, road);

    final leaf = Paint()..color = const Color(0xFF7FB6FF).withValues(alpha: 0.55);
    for (var i = 0; i < 5; i++) {
      final x = size.width * (0.08 + i * 0.045);
      final y = size.height * (0.58 + i * 0.035);
      canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: 14, height: 38), leaf);
    }

    _car(canvas, Offset(size.width * 0.18, size.height * 0.69), size.width * 0.26);
    _shield(canvas, Offset(size.width * 0.78, size.height * 0.64), size.width * 0.16);
  }

  void _cloud(Canvas canvas, Paint paint, Offset center, double scale) {
    canvas.drawCircle(center, 14 * scale, paint);
    canvas.drawCircle(center + Offset(18 * scale, -4 * scale), 19 * scale, paint);
    canvas.drawCircle(center + Offset(40 * scale, 2 * scale), 13 * scale, paint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(center.dx - 12 * scale, center.dy, 64 * scale, 14 * scale),
        Radius.circular(12 * scale),
      ),
      paint,
    );
  }

  void _car(Canvas canvas, Offset origin, double width) {
    final body = Paint()..color = Colors.white;
    final accent = Paint()..color = const Color(0xFF233B77);
    final glass = Paint()..color = const Color(0xFFBDE7FF);
    final wheel = Paint()..color = const Color(0xFF1A2852);

    final height = width * 0.34;
    final bodyRect = Rect.fromLTWH(origin.dx, origin.dy, width, height * 0.52);
    canvas.drawRRect(RRect.fromRectAndRadius(bodyRect, Radius.circular(width * 0.08)), body);
    final roof = Path()
      ..moveTo(origin.dx + width * 0.22, origin.dy)
      ..lineTo(origin.dx + width * 0.36, origin.dy - height * 0.34)
      ..lineTo(origin.dx + width * 0.68, origin.dy - height * 0.3)
      ..lineTo(origin.dx + width * 0.82, origin.dy)
      ..close();
    canvas.drawPath(roof, body);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(origin.dx + width * 0.38, origin.dy - height * 0.24, width * 0.22, height * 0.2),
        Radius.circular(width * 0.03),
      ),
      glass,
    );
    canvas.drawRect(Rect.fromLTWH(origin.dx + width * 0.05, origin.dy + height * 0.4, width * 0.9, height * 0.08), accent);
    canvas.drawCircle(Offset(origin.dx + width * 0.22, origin.dy + height * 0.55), width * 0.055, wheel);
    canvas.drawCircle(Offset(origin.dx + width * 0.78, origin.dy + height * 0.55), width * 0.055, wheel);
  }

  void _shield(Canvas canvas, Offset center, double width) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.82);
    final iconPaint = Paint()
      ..color = const Color(0xFF2A3F8F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * 0.08
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(center.dx, center.dy - width * 0.48)
      ..quadraticBezierTo(center.dx + width * 0.42, center.dy - width * 0.32, center.dx + width * 0.42, center.dy)
      ..quadraticBezierTo(center.dx + width * 0.34, center.dy + width * 0.34, center.dx, center.dy + width * 0.5)
      ..quadraticBezierTo(center.dx - width * 0.34, center.dy + width * 0.34, center.dx - width * 0.42, center.dy)
      ..quadraticBezierTo(center.dx - width * 0.42, center.dy - width * 0.32, center.dx, center.dy - width * 0.48)
      ..close();
    canvas.drawPath(path, paint);
    canvas.drawLine(center + Offset(-width * 0.16, 0), center + Offset(-width * 0.02, width * 0.15), iconPaint);
    canvas.drawLine(center + Offset(-width * 0.02, width * 0.15), center + Offset(width * 0.2, -width * 0.16), iconPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
