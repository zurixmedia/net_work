import 'dart:math';
import 'package:flutter/material.dart';
import '../services/best_spot_finder.dart';

class GuidanceArrow extends StatelessWidget {
  final Offset userPosition;
  final double currentHeading;
  final Offset bestSpot;
  final double bestSpotMbps;
  final double bestSpotLatency;
  final String Function(double) formatDistance;
  final bool isDark;

  const GuidanceArrow({
    super.key,
    required this.userPosition,
    required this.currentHeading,
    required this.bestSpot,
    required this.bestSpotMbps,
    required this.bestSpotLatency,
    required this.formatDistance,
    this.isDark = true,
  });

  @override
  Widget build(BuildContext context) {
    final distance = BestSpotFinder.distanceMeters(userPosition, bestSpot);
    final bearing = BestSpotFinder.bearingDegrees(userPosition, bestSpot);
    final relativeAngle =
        BestSpotFinder.relativeAngleDegrees(currentHeading, bearing);

    // Arrival threshold: 0.80 meters (~2.6 feet)
    final bool hasArrived = distance <= 0.80;

    if (hasArrived) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        decoration: BoxDecoration(
          color: const Color(0xFF10B981).withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: const Color(0xFF10B981),
            width: 2.0,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF10B981).withValues(alpha: 0.25),
              blurRadius: 18,
              spreadRadius: 2,
            )
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.check_circle_rounded,
              size: 56,
              color: Color(0xFF10B981),
            ),
            const SizedBox(height: 10),
            const Text(
              "You're at the best spot!",
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Color(0xFF10B981),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              '${bestSpotMbps.toStringAsFixed(1)} Mbps  •  ${bestSpotLatency.toStringAsFixed(0)} ms latency',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white70 : Colors.black87,
              ),
            ),
          ],
        ),
      );
    }

    // Direction guidance string
    String directionHint;
    if (relativeAngle <= 25 || relativeAngle >= 335) {
      directionHint = 'Straight ahead';
    } else if (relativeAngle > 25 && relativeAngle < 160) {
      directionHint = 'Turn right';
    } else if (relativeAngle >= 160 && relativeAngle <= 200) {
      directionHint = 'Turn around';
    } else {
      directionHint = 'Turn left';
    }

    // Arrow rotation in radians: 0 is Up
    final arrowRotationRad = relativeAngle * (pi / 180.0);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            directionHint,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 14),
          // Rotating Big Arrow
          Transform.rotate(
            angle: arrowRotationRad,
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF2563EB).withValues(alpha: 0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  )
                ],
              ),
              child: const Center(
                child: Icon(
                  Icons.arrow_upward_rounded,
                  size: 64,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Distance
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                formatDistance(distance),
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'away',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: isDark ? Colors.white54 : Colors.black54,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Target: ${bestSpotMbps.toStringAsFixed(1)} Mbps',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF10B981),
            ),
          ),
        ],
      ),
    );
  }
}
