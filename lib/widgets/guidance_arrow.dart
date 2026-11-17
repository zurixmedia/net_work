import 'dart:math';
import 'package:flutter/material.dart';
import '../services/best_spot_finder.dart';

class GuidanceArrow extends StatelessWidget {
  final Offset userPosition;
  final double currentHeading;
  final BestSpotResult? targetSpot;
  final String Function(double) formatDistance;
  final bool isDark;

  const GuidanceArrow({
    super.key,
    required this.userPosition,
    required this.currentHeading,
    required this.targetSpot,
    required this.formatDistance,
    this.isDark = true,
  });

  @override
  Widget build(BuildContext context) {
    if (targetSpot == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 3),
            )
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF3B82F6).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.radar_rounded,
                color: Color(0xFF3B82F6),
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Keep walking to find a strong signal',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Walk around the room to sample different locations',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.white54 : Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final target = targetSpot!;
    final distance = BestSpotFinder.distanceMeters(userPosition, target.location);
    final bearing = BestSpotFinder.bearingDegrees(userPosition, target.location);
    final relativeAngle =
        BestSpotFinder.relativeAngleDegrees(currentHeading, bearing);

    final bool hasArrived = distance <= 0.80;

    if (hasArrived) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF10B981).withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: const Color(0xFF10B981),
            width: 2.0,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF10B981).withValues(alpha: 0.2),
              blurRadius: 14,
              spreadRadius: 1,
            )
          ],
        ),
        child: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              size: 36,
              color: Color(0xFF10B981),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    "You're at the best spot!",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF10B981),
                    ),
                  ),
                  Text(
                    '${target.averageMbps.toStringAsFixed(1)} Mbps • ${target.averageLatencyMs.toStringAsFixed(0)} ms latency',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Direction Hint
    String directionHint;
    if (relativeAngle <= 25 || relativeAngle >= 335) {
      directionHint = 'Ahead';
    } else if (relativeAngle > 25 && relativeAngle < 160) {
      directionHint = 'Right';
    } else if (relativeAngle >= 160 && relativeAngle <= 200) {
      directionHint = 'Behind';
    } else {
      directionHint = 'Left';
    }

    final arrowRotationRad = relativeAngle * (pi / 180.0);
    final isStrong = target.isStrong;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 3),
          )
        ],
      ),
      child: Row(
        children: [
          // Large Rotating Arrow
          Transform.rotate(
            angle: arrowRotationRad,
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: isStrong
                      ? [const Color(0xFF10B981), const Color(0xFF059669)]
                      : [const Color(0xFF3B82F6), const Color(0xFF2563EB)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (isStrong
                            ? const Color(0xFF10B981)
                            : const Color(0xFF2563EB))
                        .withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  )
                ],
              ),
              child: const Center(
                child: Icon(
                  Icons.arrow_upward_rounded,
                  size: 32,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          // Distance & Direction
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      formatDistance(distance),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: (isDark
                                ? Colors.white12
                                : const Color(0xFFF1F5F9)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        directionHint,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? const Color(0xFF94A3B8)
                              : const Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  isStrong
                      ? 'Target: ${target.averageMbps.toStringAsFixed(1)} Mbps (Strong)'
                      : 'Best so far: ${target.averageMbps.toStringAsFixed(1)} Mbps • Keep walking',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isStrong
                        ? const Color(0xFF10B981)
                        : (isDark ? Colors.white54 : Colors.black54),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
