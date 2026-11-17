import 'dart:math';
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/speed_sample.dart';

class RoomMapPainter extends CustomPainter {
  final List<Offset> path;
  final List<SpeedSample> samples;
  final Offset currentPosition; // smoothly interpolated
  final double currentHeading; // smoothly filtered
  final Offset? targetSpot;
  final bool isTargetStrong;
  final double pulseValue; // 0.0 to 1.0 for soft pulsing glow
  final AppSettings settings;
  final bool isDark;

  RoomMapPainter({
    required this.path,
    required this.samples,
    required this.currentPosition,
    required this.currentHeading,
    this.targetSpot,
    this.isTargetStrong = false,
    this.pulseValue = 0.0,
    required this.settings,
    this.isDark = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    // 1. Auto-pan & Auto-zoom: calculate bounds in meters
    double minX = currentPosition.dx;
    double maxX = currentPosition.dx;
    double minY = currentPosition.dy;
    double maxY = currentPosition.dy;

    void expandWith(Offset p) {
      if (p.dx < minX) minX = p.dx;
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy < minY) minY = p.dy;
      if (p.dy > maxY) maxY = p.dy;
    }

    expandWith(Offset.zero);
    for (final p in path) {
      expandWith(p);
    }
    for (final s in samples) {
      expandWith(Offset(s.x, s.y));
    }
    if (targetSpot != null) {
      expandWith(targetSpot!);
    }

    // Keep minimum room view size of 5.0m x 5.0m with 1.8m margin
    final spanX = max(maxX - minX + 3.6, 5.0);
    final spanY = max(maxY - minY + 3.6, 5.0);

    final centerX = (minX + maxX) / 2.0;
    final centerY = (minY + maxY) / 2.0;

    // Fixed scale (pixels per meter)
    final scale = min((size.width - 56.0) / spanX, (size.height - 56.0) / spanY);

    // North-up fixed coordinate mapping:
    // X is East (screen X right), Y is North (screen Y up)
    Offset toCanvas(Offset meterPos) {
      final dx = size.width / 2.0 + (meterPos.dx - centerX) * scale;
      final dy = size.height / 2.0 - (meterPos.dy - centerY) * scale;
      return Offset(dx, dy);
    }

    // 2. Subtle 1-meter floor grid
    _drawGrid(canvas, size, centerX, centerY, scale);

    // 3. Fading trail showing walked path
    _drawFadingTrail(canvas, toCanvas);

    // 4. Heatmap: weak (no glow), ok (faint amber glow), strong (bright green pulse)
    _drawHeatmap(canvas, toCanvas, scale);

    // 5. Origin start marker (0,0)
    _drawOriginMarker(canvas, toCanvas(Offset.zero));

    // 6. Target / Best Spot marker
    if (targetSpot != null) {
      _drawTargetSpot(canvas, toCanvas(targetSpot!));
    }

    // 7. Live User Marker with smooth heading arrow
    _drawUserMarker(canvas, toCanvas(currentPosition), currentHeading, scale);
  }

  void _drawGrid(Canvas canvas, Size size, double cx, double cy, double scale) {
    final gridPaint = Paint()
      ..color = isDark ? const Color(0x15FFFFFF) : const Color(0x0E000000)
      ..strokeWidth = 1.0;

    final startX = (cx - 20).floorToDouble();
    final endX = (cx + 20).ceilToDouble();
    for (double mx = startX; mx <= endX; mx += 1.0) {
      final x = size.width / 2.0 + (mx - cx) * scale;
      if (x >= 0 && x <= size.width) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      }
    }

    final startY = (cy - 20).floorToDouble();
    final endY = (cy + 20).ceilToDouble();
    for (double my = startY; my <= endY; my += 1.0) {
      final y = size.height / 2.0 - (my - cy) * scale;
      if (y >= 0 && y <= size.height) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
      }
    }

    // Subtle North indicator arrow in top-left
    _drawNorthCompass(canvas);
  }

  void _drawNorthCompass(Canvas canvas) {
    const origin = Offset(28, 28);
    final paint = Paint()
      ..color = isDark ? Colors.white54 : Colors.black45
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    // Up arrow
    canvas.drawLine(origin, const Offset(28, 12), paint);
    canvas.drawLine(const Offset(28, 12), const Offset(24, 18), paint);
    canvas.drawLine(const Offset(28, 12), const Offset(32, 18), paint);

    final textPainter = TextPainter(
      text: TextSpan(
        text: 'N',
        style: TextStyle(
          color: isDark ? Colors.white60 : Colors.black54,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(canvas, const Offset(24, 30));
  }

  void _drawFadingTrail(Canvas canvas, Offset Function(Offset) toCanvas) {
    if (path.length < 2) return;

    final totalPoints = path.length;
    for (int i = 0; i < totalPoints - 1; i++) {
      final p1 = toCanvas(path[i]);
      final p2 = toCanvas(path[i + 1]);

      // Newer segments are more opaque, older fade out
      final fraction = (i + 1) / totalPoints;
      final alpha = (0.12 + 0.65 * fraction).clamp(0.0, 1.0);

      final trailPaint = Paint()
        ..color = (isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB))
            .withValues(alpha: alpha)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(p1, p2, trailPaint);
    }

    // Connect last path point to current animated position
    if (path.isNotEmpty) {
      final lastP = toCanvas(path.last);
      final currP = toCanvas(currentPosition);
      final activePaint = Paint()
        ..color = const Color(0xFF3B82F6).withValues(alpha: 0.85)
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(lastP, currP, activePaint);
    }
  }

  void _drawHeatmap(
      Canvas canvas, Offset Function(Offset) toCanvas, double scale) {
    if (samples.isEmpty) return;

    // Small, controlled glow radius (must never cover whole map):
    // 0.8 meters radius in pixels, clamped between 20px and 38px
    final glowRadiusPx = (0.80 * scale).clamp(20.0, 38.0);

    for (final sample in samples) {
      final cPos = toCanvas(Offset(sample.x, sample.y));
      final tier = sample.getTier(settings);

      switch (tier) {
        case SpeedTier.weak:
          // Weak areas: NO GLOW, just a small gray/red dot
          final dotPaint = Paint()
            ..color = isDark ? const Color(0xFFEF4444).withValues(alpha: 0.85) : const Color(0xFFDC2626)
            ..style = PaintingStyle.fill;
          canvas.drawCircle(cPos, 3.2, dotPaint);
          break;

        case SpeedTier.ok:
          // OK: faint amber glow
          final okGradient = RadialGradient(
            colors: [
              const Color(0xFFF59E0B).withValues(alpha: 0.35),
              const Color(0xFFF59E0B).withValues(alpha: 0.10),
              const Color(0xFFF59E0B).withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.5, 1.0],
          );
          final okPaint = Paint()
            ..shader = okGradient.createShader(
              Rect.fromCircle(center: cPos, radius: glowRadiusPx),
            );
          canvas.drawCircle(cPos, glowRadiusPx, okPaint);

          // Center dot
          canvas.drawCircle(
            cPos,
            3.8,
            Paint()..color = const Color(0xFFF59E0B),
          );
          break;

        case SpeedTier.strong:
          // Strong: bright green glow with soft pulse
          final pulseExpansion = 1.0 + (0.12 * sin(pulseValue * 2 * pi));
          final strongRadius = glowRadiusPx * pulseExpansion;
          final pulseAlpha = (0.65 + 0.15 * sin(pulseValue * 2 * pi)).clamp(0.0, 1.0);

          final strongGradient = RadialGradient(
            colors: [
              const Color(0xFF10B981).withValues(alpha: pulseAlpha),
              const Color(0xFF10B981).withValues(alpha: 0.25),
              const Color(0xFF10B981).withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.45, 1.0],
          );
          final strongPaint = Paint()
            ..shader = strongGradient.createShader(
              Rect.fromCircle(center: cPos, radius: strongRadius),
            );
          canvas.drawCircle(cPos, strongRadius, strongPaint);

          // Center bright badge
          canvas.drawCircle(
            cPos,
            4.5,
            Paint()..color = const Color(0xFF10B981),
          );
          canvas.drawCircle(
            cPos,
            1.8,
            Paint()..color = Colors.white,
          );
          break;
      }
    }
  }

  void _drawOriginMarker(Canvas canvas, Offset pos) {
    final borderPaint = Paint()
      ..color = isDark ? Colors.white30 : Colors.black26
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(pos, 5.0, borderPaint);
    canvas.drawCircle(
      pos,
      2.0,
      Paint()..color = isDark ? Colors.white60 : Colors.black45,
    );
  }

  void _drawTargetSpot(Canvas canvas, Offset pos) {
    final color = isTargetStrong ? const Color(0xFF10B981) : const Color(0xFF3B82F6);

    // Soft outer ring
    final outerRing = Paint()
      ..color = color.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawCircle(pos, 18.0, outerRing);

    // Inner ring
    final innerRing = Paint()
      ..color = color.withValues(alpha: 0.70)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    canvas.drawCircle(pos, 11.0, innerRing);

    // Center star / target dot
    canvas.drawCircle(pos, 5.0, Paint()..color = color);
    canvas.drawCircle(pos, 2.0, Paint()..color = Colors.white);
  }

  void _drawUserMarker(
      Canvas canvas, Offset pos, double headingDegrees, double scale) {
    final headingRad = headingDegrees * (pi / 180.0);

    // Direction Field-of-View arc (FOV cone)
    const coneAngle = 50.0 * (pi / 180.0);
    const coneRadius = 28.0;
    final conePath = Path();
    conePath.moveTo(pos.dx, pos.dy);
    conePath.arcTo(
      Rect.fromCircle(center: pos, radius: coneRadius),
      -pi / 2.0 + headingRad - coneAngle / 2.0,
      coneAngle,
      false,
    );
    conePath.close();

    final conePaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF3B82F6).withValues(alpha: 0.40),
          const Color(0xFF3B82F6).withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: pos, radius: coneRadius))
      ..style = PaintingStyle.fill;
    canvas.drawPath(conePath, conePaint);

    // User outer halo
    canvas.drawCircle(
      pos,
      11.0,
      Paint()
        ..color = const Color(0xFF3B82F6).withValues(alpha: 0.22)
        ..style = PaintingStyle.fill,
    );

    // User center circle (Blue Google Maps style)
    canvas.drawCircle(
      pos,
      7.0,
      Paint()..color = const Color(0xFF2563EB),
    );
    canvas.drawCircle(
      pos,
      2.5,
      Paint()..color = Colors.white,
    );

    // Crisp forward heading arrow tip
    final tip = Offset(
      pos.dx + 12.0 * sin(headingRad),
      pos.dy - 12.0 * cos(headingRad),
    );
    final leftWing = Offset(
      pos.dx + 6.0 * sin(headingRad - 2.5),
      pos.dy - 6.0 * cos(headingRad - 2.5),
    );
    final rightWing = Offset(
      pos.dx + 6.0 * sin(headingRad + 2.5),
      pos.dy - 6.0 * cos(headingRad + 2.5),
    );

    final arrowPath = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(leftWing.dx, leftWing.dy)
      ..lineTo(rightWing.dx, rightWing.dy)
      ..close();

    canvas.drawPath(
      arrowPath,
      Paint()..color = const Color(0xFF2563EB),
    );
  }

  @override
  bool shouldRepaint(covariant RoomMapPainter oldDelegate) {
    return oldDelegate.currentPosition != currentPosition ||
        oldDelegate.currentHeading != currentHeading ||
        oldDelegate.path.length != path.length ||
        oldDelegate.samples.length != samples.length ||
        oldDelegate.targetSpot != targetSpot ||
        oldDelegate.pulseValue != pulseValue ||
        oldDelegate.isDark != isDark;
  }
}
