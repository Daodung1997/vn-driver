import 'dart:math' as math;
import 'package:flutter/material.dart';

enum VnDriveZBrandVariant {
  driver,
  customer,
  admin,
}

/// Crisp vector Brand Emblem matching the native Android/iOS launcher icons & Web favicons
/// for the three separated VnDriveZ products:
/// - `VnDriveZ Driver`: Chauffeur Emerald Steering Ring + 3D Split-Facet GPS Navigation Arrow
/// - `VnDriveZ Customer`: Royal Sapphire Pin Crest + Executive Luxury Sedan + Gold VIP Star
/// - `VnDriveZ Admin`: Midnight Indigo Hexagonal Shield + Dynamic 'Z' Dispatch Network
class VnDriveZBrandLogo extends StatelessWidget {
  final VnDriveZBrandVariant variant;
  final double size;
  final bool showShadow;

  const VnDriveZBrandLogo({
    super.key,
    required this.variant,
    this.size = 56,
    this.showShadow = true,
  });

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.23;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.24),
                  blurRadius: size * 0.22,
                  offset: Offset(0, size * 0.08),
                ),
              ]
            : null,
      ),
      child: CustomPaint(
        size: Size.square(size),
        painter: _VnDriveZBrandPainter(variant: variant),
      ),
    );
  }
}

class _VnDriveZBrandPainter extends CustomPainter {
  final VnDriveZBrandVariant variant;

  const _VnDriveZBrandPainter({required this.variant});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(w * 0.225));

    final List<Color> gradColors = switch (variant) {
      VnDriveZBrandVariant.driver => const [
          Color(0xFF022C22),
          Color(0xFF0F766E),
          Color(0xFF10B981),
        ],
      VnDriveZBrandVariant.customer => const [
          Color(0xFF0B132B),
          Color(0xFF1D4ED8),
          Color(0xFF3B82F6),
        ],
      VnDriveZBrandVariant.admin => const [
          Color(0xFF0B1124),
          Color(0xFF312E81),
          Color(0xFF4F46E5),
        ],
    };

    // Squircle background gradient
    final bgPaint = Paint()
      ..shader = LinearGradient(
        colors: gradColors,
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(rect);
    canvas.drawRRect(rrect, bgPaint);

    // Subtle glass border
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.022).clamp(1.0, 2.5)
      ..color = Colors.white.withValues(alpha: 0.24);
    canvas.drawRRect(rrect.deflate(w * 0.015), rimPaint);

    switch (variant) {
      case VnDriveZBrandVariant.driver:
        _paintDriverEmblem(canvas, w, h);
      case VnDriveZBrandVariant.customer:
        _paintCustomerEmblem(canvas, w, h);
      case VnDriveZBrandVariant.admin:
        _paintAdminEmblem(canvas, w, h);
    }
  }

  void _paintDriverEmblem(Canvas canvas, double w, double h) {
    final c = Offset(w * 0.5, h * 0.51);
    final ringR = w * 0.335;

    // Cockpit disc
    canvas.drawCircle(
      c,
      ringR,
      Paint()..color = const Color(0xFF042F2E).withValues(alpha: 0.56),
    );

    // Steering/Compass Ring
    canvas.drawCircle(
      c,
      ringR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.046
        ..color = const Color(0xFF99F6E4),
    );

    // Cardinal compass ticks
    final tickPaint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.032
      ..color = const Color(0xFFCCFBF1);
    for (final deg in const [-90.0, 0.0, 180.0]) {
      final rad = deg * math.pi / 180.0;
      final p1 = Offset(
        c.dx + (ringR - w * 0.048) * math.cos(rad),
        c.dy + (ringR - w * 0.048) * math.sin(rad),
      );
      final p2 = Offset(
        c.dx + ringR * math.cos(rad),
        c.dy + ringR * math.sin(rad),
      );
      canvas.drawLine(p1, p2, tickPaint);
    }

    // 3D Split-Facet Upward GPS Navigation Arrow
    final tip = Offset(c.dx, c.dy - w * 0.245);
    final leftWing = Offset(c.dx - w * 0.185, c.dy + w * 0.16);
    final notch = Offset(c.dx, c.dy + w * 0.072);
    final rightWing = Offset(c.dx + w * 0.185, c.dy + w * 0.16);

    final leftPath = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(notch.dx, notch.dy)
      ..lineTo(leftWing.dx, leftWing.dy)
      ..close();
    canvas.drawPath(leftPath, Paint()..color = Colors.white);

    final rightPath = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(rightWing.dx, rightWing.dy)
      ..lineTo(notch.dx, notch.dy)
      ..close();
    canvas.drawPath(rightPath, Paint()..color = const Color(0xFF99F6E4));

    // Amber route-lock dot
    canvas.drawCircle(
      Offset(c.dx, c.dy + w * 0.215),
      w * 0.034,
      Paint()..color = const Color(0xFFFBBF24),
    );
  }

  void _paintCustomerEmblem(Canvas canvas, double w, double h) {
    final cx = w * 0.5;
    final cy = h * 0.5;
    final pinCy = cy - h * 0.045;
    final midR = w * 0.27;
    final pinTip = Offset(cx, cy + h * 0.365);

    // Continuous Location Pin Path
    final pinPath = Path();
    const startDeg = 146.0;
    const sweepDeg = 248.0;
    pinPath.addArc(
      Rect.fromCircle(center: Offset(cx, pinCy), radius: midR),
      startDeg * math.pi / 180.0,
      sweepDeg * math.pi / 180.0,
    );
    pinPath.lineTo(pinTip.dx, pinTip.dy);
    pinPath.close();

    canvas.drawPath(
      pinPath,
      Paint()..color = const Color(0xFF0F1742).withValues(alpha: 0.62),
    );
    canvas.drawPath(
      pinPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.036
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF93C5FD),
    );

    // Golden 4-Point VIP Star
    final starCy = pinCy - h * 0.155;
    final starPath = Path();
    for (int i = 0; i < 8; i++) {
      final rad = (-90.0 + i * 45.0) * math.pi / 180.0;
      final r = i.isEven ? w * 0.072 : w * 0.026;
      final pt = Offset(cx + r * math.cos(rad), starCy + r * math.sin(rad));
      if (i == 0) {
        starPath.moveTo(pt.dx, pt.dy);
      } else {
        starPath.lineTo(pt.dx, pt.dy);
      }
    }
    starPath.close();
    canvas.drawPath(starPath, Paint()..color = const Color(0xFFFBBF24));

    // Executive Luxury Sedan Silhouette
    final carCy = pinCy + h * 0.05;
    final bodyW = w * 0.192;
    final bodyH = h * 0.068;
    final cabinTopW = w * 0.115;
    final cabinBotW = w * 0.158;
    final cabinH = h * 0.07;

    // Wheels
    for (final sign in const [-1.0, 1.0]) {
      final wx = cx + sign * bodyW * 0.72;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(wx, carCy + bodyH * 0.65),
            width: w * 0.044,
            height: h * 0.048,
          ),
          Radius.circular(w * 0.012),
        ),
        Paint()..color = const Color(0xFFBFDBFE),
      );
    }

    // Cabin roof
    final cabinPath = Path()
      ..moveTo(cx - cabinTopW, carCy - bodyH * 0.45 - cabinH)
      ..lineTo(cx + cabinTopW, carCy - bodyH * 0.45 - cabinH)
      ..lineTo(cx + cabinBotW, carCy - bodyH * 0.35)
      ..lineTo(cx - cabinBotW, carCy - bodyH * 0.35)
      ..close();
    canvas.drawPath(cabinPath, Paint()..color = Colors.white);

    // Windshield cutout
    final wsPath = Path()
      ..moveTo(cx - cabinTopW * 0.76, carCy - bodyH * 0.45 - cabinH * 0.74)
      ..lineTo(cx + cabinTopW * 0.76, carCy - bodyH * 0.45 - cabinH * 0.74)
      ..lineTo(cx + cabinBotW * 0.78, carCy - bodyH * 0.42)
      ..lineTo(cx - cabinBotW * 0.78, carCy - bodyH * 0.42)
      ..close();
    canvas.drawPath(wsPath, Paint()..color = const Color(0xFF1E3A8A));

    // Bumper body
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          cx - bodyW,
          carCy - bodyH * 0.5,
          cx + bodyW,
          carCy + bodyH * 0.68,
        ),
        Radius.circular(w * 0.032),
      ),
      Paint()..color = Colors.white,
    );

    // Gold LED Headlamps
    final hlY = carCy + bodyH * 0.08;
    for (final sign in const [-1.0, 1.0]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx + sign * bodyW * 0.66, hlY),
          width: w * 0.045,
          height: h * 0.032,
        ),
        Paint()..color = const Color(0xFFFBBF24),
      );
    }

    // Center Grille
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, hlY + bodyH * 0.05),
          width: bodyW * 0.72,
          height: bodyH * 0.26,
        ),
        Radius.circular(w * 0.01),
      ),
      Paint()..color = const Color(0xFF1E40AF),
    );
  }

  void _paintAdminEmblem(Canvas canvas, double w, double h) {
    final cx = w * 0.5;
    final cy = h * 0.5;
    final hexR = w * 0.35;
    final hexPath = Path();
    for (int i = 0; i < 6; i++) {
      final rad = (-90.0 + i * 60.0) * math.pi / 180.0;
      final pt = Offset(cx + hexR * math.cos(rad), cy + hexR * math.sin(rad));
      if (i == 0) {
        hexPath.moveTo(pt.dx, pt.dy);
      } else {
        hexPath.lineTo(pt.dx, pt.dy);
      }
    }
    hexPath.close();
    canvas.drawPath(
      hexPath,
      Paint()..color = const Color(0xFF0F173A).withValues(alpha: 0.6),
    );
    canvas.drawPath(
      hexPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.032
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF7DD3FC),
    );

    final zw = w * 0.148;
    final zh = h * 0.145;
    final p1 = Offset(cx - zw, cy - zh);
    final p2 = Offset(cx + zw, cy - zh);
    final p3 = Offset(cx - zw, cy + zh);
    final p4 = Offset(cx + zw, cy + zh);
    final zPaint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.058
      ..color = Colors.white;
    canvas.drawLine(p1, p2, zPaint..color = const Color(0xFFE0F2FE));
    canvas.drawLine(p3, p4, zPaint..color = const Color(0xFF7DD3FC));
    canvas.drawLine(p2, p3, zPaint..color = Colors.white);
    canvas.drawCircle(p2, w * 0.048, Paint()..color = Colors.white);
    canvas.drawCircle(p2, w * 0.03, Paint()..color = const Color(0xFF10B981));
  }

  @override
  bool shouldRepaint(covariant _VnDriveZBrandPainter oldDelegate) =>
      oldDelegate.variant != variant;
}
