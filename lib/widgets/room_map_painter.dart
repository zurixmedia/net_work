import 'dart:math';
import 'package:flutter/material.dart';
import '../models/speed_sample.dart';

class RoomMapPainter extends CustomPainter {
  final List<Offset> path;
  final List<SpeedSample> samples;
  final Offset currentPosition;
  final double currentHeading;
  final Offset? bestSpot;
  final bool isGuideMode;
  final bool isDark;
  final double stepLength;

  RoomMapPainter({
    required this.path,
    required this.samples,
    required this.currentPosition,
    required this.currentHeading,
    this.bestSpot,
    this.isGuideMode = false,
    this.isDark = true,
    this.stepLength = 0.70,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    // 1. Calculate bounding box in meters
    double minX = 0.0;
    double maxX = 0.0;
    double minY = 0.0;
    double maxY = 0.0;

    void expandWith(Offset p) {
      if (p.dx < minX) minX = p.dx;
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy < minY) minY = p.dy;
      if (p.dy > maxY) maxY = p.dy;
    }

    expandWith(currentPosition);
    for (final p in path) {
      expandWith(p);
    }
    for (final s in samples) {
      expandWith(Offset(s.x, s.y));
    }
    if (bestSpot != null) {
      expandWith(bestSpot!);
    }

    // Minimum visible room bounds: 6m x 6m around center
    final spanX = max(maxX - minX + 3.0, 6.0);
    final spanY = max(maxY - minY + 3.0, 6.0);

    final centerX = (minX + maxX) / 2.0;
    final centerY = (minY + maxY) / 2.0;

    // Scale in pixels per meter (with padding)
    final scale = min((size.width - 48.0) / spanX, (size.height - 48.0) / spanY);

    // Convert meter coordinates (X East, Y North) to canvas coordinates (X right, Y down)
    Offset toCanvas(Offset meterPos) {
      final dx = size.width / 2.0 + (meterPos.dx - centerX) * scale;
      final dy = size.height / 2.0 - (meterPos.dy - centerY) * scale; // invert Y for canvas
      return Offset(dx, dy);
    }

    // 2. Draw 1-meter grid
    _drawGrid(canvas, size, centerX, centerY, scale);

    // 3. Draw Heatmap (blended colored blobs)
    _drawHeatmap(canvas, toCanvas, scale);

    // 4. Draw Walked Path
    _drawPath(canvas, toCanvas);

    // 5. Draw Start Point
    final startCanvasPos = toCanvas(Offset.zero);
    final startPaint = Paint()
      ..color = isDark ? Colors.white38 : Colors.black26
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(startCanvasPos, 5.0, startPaint);
    canvas.drawCircle(
      startCanvasPos,
      2.0,
      Paint()..color = isDark ? Colors.white70 : Colors.black54,
    );

    // 6. Draw Best Spot (if present)
    if (bestSpot != null) {
      _drawBestSpot(canvas, toCanvas(bestSpot!));
    }

    // 7. Draw Guidance Line (if in Guide Mode)
    if (isGuideMode && bestSpot != null) {
      _drawGuidanceLine(canvas, toCanvas(currentPosition), toCanvas(bestSpot!));
    }

    // 8. Draw Live User Marker with Heading Cone
    _drawUserMarker(canvas, toCanvas(currentPosition), currentHeading, scale);
  }

  void _drawGrid(Canvas canvas, Size size, double cx, double cy, double scale) {
    final gridPaint = Paint()
      ..color = isDark ? const Color(0x15FFFFFF) : const Color(0x10000000)
      ..strokeWidth = 1.0;

    // Draw meter intervals around center
    final startMeterX = (cx - 15).floorToDouble();
    final endMeterX = (cx + 15).ceilToDouble();
    for (double mx = startMeterX; mx <= endMeterX; mx += 1.0) {
      final x = size.width / 2.0 + (mx - cx) * scale;
      if (x >= 0 && x <= size.width) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      }
    }

    final startMeterY = (cy - 15).floorToDouble();
    final endMeterY = (cy + 15).ceilToDouble();
    for (double my = startMeterY; my <= endMeterY; my += 1.0) {
      final y = size.height / 2.0 - (my - cy) * scale;
      if (y >= 0 && y <= size.height) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
      }
    }
  }

  void _drawHeatmap(
      Canvas canvas, Offset Function(Offset) toCanvas, double scale) {
    if (samples.isEmpty) return;

    // Radius of heat influence around each sample (e.g. 1.3 meters in pixels)
    final blobRadiusPx = max(1.3 * scale, 32.0);

    // Use a separate layer with blend mode for smooth thermal blending
    canvas.saveLayer(null, Paint());

    for (final sample in samples) {
      final cPos = toCanvas(Offset(sample.x, sample.y));
      final color = sample.qualityColor;

      final gradient = RadialGradient(
        colors: [
          color.withValues(alpha: 0.70),
          color.withValues(alpha: 0.40),
          color.withValues(alpha: 0.12),
          color.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.4, 0.75, 1.0],
      );

      final paint = Paint()
        ..shader = gradient.createShader(
          Rect.fromCircle(center: cPos, radius: blobRadiusPx),
        )
        ..blendMode = BlendMode.screen;

      canvas.drawCircle(cPos, blobRadiusPx, paint);
    }

    canvas.restore();

    // Draw small crisp dot at each sample center
    for (final sample in samples) {
      final cPos = toCanvas(Offset(sample.x, sample.y));
      final centerPaint = Paint()
        ..color = sample.qualityColor.withValues(alpha: 0.95)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(cPos, 3.5, centerPaint);
    }
  }

  void _drawPath(Canvas canvas, Offset Function(Offset) toCanvas) {
    if (path.length < 2) return;

    final pathPaint = Paint()
      ..color = isDark ? const Color(0x6660A5FA) : const Color(0x772563EB)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final flutterPath = Path();
    flutterPath.moveTo(toCanvas(path.first).dx, toCanvas(path.first).dy);

    for (int i = 1; i < path.length; i++) {
      final pt = toCanvas(path[i]);
      flutterPath.lineTo(pt.dx, pt.dy);
    }

    canvas.drawPath(flutterPath, pathPaint);
  }

  void _drawBestSpot(Canvas canvas, Offset pos) {
    // Outer pulsing ring
    final ringPaint = Paint()
      ..color = const Color(0xFF10B981).withValues(alpha: 0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;
    canvas.drawCircle(pos, 22.0, ringPaint);

    final midRingPaint = Paint()
      ..color = const Color(0xFF10B981).withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawCircle(pos, 14.0, midRingPaint);

    // Center star / target badge
    final centerPaint = Paint()
      ..color = const Color(0xFF10B981)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(pos, 7.0, centerPaint);

    final innerPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(pos, 2.5, innerPaint);
  }

  void _drawGuidanceLine(Canvas canvas, Offset userPos, Offset bestPos) {
    final linePaint = Paint()
      ..color = const Color(0xFF3B82F6).withValues(alpha: 0.65)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    // Draw dotted line between user and best spot
    const double dashWidth = 5.0;
    const double dashSpace = 4.0;
    final totalDist = (bestPos - userPos).distance;
    final unit = (bestPos - userPos) / totalDist;

    double currentDist = 0.0;
    while (currentDist < totalDist) {
      final start = userPos + unit * currentDist;
      final endDist = min(currentDist + dashWidth, totalDist);
      final end = userPos + unit * endDist;
      canvas.drawLine(start, end, linePaint);
      currentDist += dashWidth + dashSpace;
    }
  }

  void _drawUserMarker(
      Canvas canvas, Offset pos, double headingDegrees, double scale) {
    final headingRad = (headingDegrees) * (pi / 180.0);

    // Direction cone (FOV arc)
    const coneAngle = 55.0 * (pi / 180.0);
    const coneRadius = 26.0;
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
          const Color(0xFF3B82F6).withValues(alpha: 0.45),
          const Color(0xFF3B82F6).withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: pos, radius: coneRadius))
      ..style = PaintingStyle.fill;
    canvas.drawPath(conePath, conePaint);

    // Pulse halo
    canvas.drawCircle(
      pos,
      12.0,
      Paint()
        ..color = const Color(0xFF3B82F6).withValues(alpha: 0.25)
        ..style = PaintingStyle.fill,
    );

    // Solid user marker
    canvas.drawCircle(
      pos,
      6.5,
      Paint()
        ..color = const Color(0xFF2563EB)
        ..style = PaintingStyle.fill,
    );

    // White core
    canvas.drawCircle(
      pos,
      2.5,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );

    // Direction pointer triangle on top of circle
    final pointerTip = Offset(
      pos.dx + 11.0 * sin(headingRad),
      pos.dy - 11.0 * cos(headingRad),
    );
    final pointerLeft = Offset(
      pos.dx + 5.0 * sin(headingRad - 2.4),
      pos.dy - 5.0 * cos(headingRad - 2.4),
    );
    final pointerRight = Offset(
      pos.dx + 5.0 * sin(headingRad + 2.4),
      pos.dy - 5.0 * cos(headingRad + 2.4),
    );

    final pointerPath = Path()
      ..moveTo(pointerTip.dx, pointerTip.dy)
      ..lineTo(pointerLeft.dx, pointerLeft.dy)
      ..lineTo(pointerRight.dx, pointerRight.dy)
      ..close();

    canvas.drawPath(
      pointerPath,
      Paint()
        ..color = const Color(0xFF2563EB)
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant RoomMapPainter oldDelegate) {
    return oldDelegate.path.length != path.length ||
        oldDelegate.samples.length != samples.length ||
        oldDelegate.currentPosition != currentPosition ||
        oldDelegate.currentHeading != currentHeading ||
        oldDelegate.bestSpot != bestSpot ||
        oldDelegate.isGuideMode != isGuideMode ||
        oldDelegate.isDark != isDark;
  }
}
