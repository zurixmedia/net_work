import 'dart:math';
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/speed_sample.dart';

class BestSpotResult {
  final Offset location;
  final double averageMbps;
  final double averageLatencyMs;
  final int sampleCount;
  final double score;
  final bool isStrong;

  const BestSpotResult({
    required this.location,
    required this.averageMbps,
    required this.averageLatencyMs,
    required this.sampleCount,
    required this.score,
    this.isStrong = false,
  });
}

class BestSpotFinder {
  static const double clusterRadiusMeters = 1.2;

  /// Finds the target spot for guidance:
  /// - Points toward the nearest Strong spot (>= strongThresholdMbps)
  /// - If no Strong spot exists, points toward the highest average spot
  static BestSpotResult? findTargetSpot(
    List<SpeedSample> samples,
    Offset userPosition,
    AppSettings settings,
  ) {
    if (samples.isEmpty) return null;

    final strongSamples = samples
        .where((s) => s.mbps >= settings.strongThresholdMbps)
        .toList();

    if (strongSamples.isNotEmpty) {
      // Find nearest Strong spot to current user position
      SpeedSample? nearest;
      double minDistance = double.infinity;

      for (final s in strongSamples) {
        final d = distanceMeters(userPosition, Offset(s.x, s.y));
        if (d < minDistance) {
          minDistance = d;
          nearest = s;
        }
      }

      if (nearest != null) {
        return BestSpotResult(
          location: Offset(nearest.x, nearest.y),
          averageMbps: nearest.mbps,
          averageLatencyMs: nearest.latencyMs,
          sampleCount: strongSamples.length,
          score: nearest.mbps,
          isStrong: true,
        );
      }
    }

    // Fall back to best spot overall
    return findBestSpot(samples);
  }

  /// Finds the best spot from recorded samples, weighting toward spots
  /// with multiple consistent samples.
  static BestSpotResult? findBestSpot(List<SpeedSample> samples) {
    if (samples.isEmpty) return null;
    if (samples.length == 1) {
      final s = samples.first;
      return BestSpotResult(
        location: Offset(s.x, s.y),
        averageMbps: s.mbps,
        averageLatencyMs: s.latencyMs,
        sampleCount: 1,
        score: s.mbps,
        isStrong: s.mbps >= 25.0,
      );
    }

    // Cluster points within clusterRadiusMeters
    final List<List<SpeedSample>> clusters = [];

    for (final sample in samples) {
      bool addedToExisting = false;
      for (final cluster in clusters) {
        final centroidX =
            cluster.map((e) => e.x).reduce((a, b) => a + b) / cluster.length;
        final centroidY =
            cluster.map((e) => e.y).reduce((a, b) => a + b) / cluster.length;
        final dist = sqrt(
            pow(sample.x - centroidX, 2) + pow(sample.y - centroidY, 2));

        if (dist <= clusterRadiusMeters) {
          cluster.add(sample);
          addedToExisting = true;
          break;
        }
      }

      if (!addedToExisting) {
        clusters.add([sample]);
      }
    }

    BestSpotResult? best;
    double highestScore = -1.0;

    for (final cluster in clusters) {
      final count = cluster.length;
      final sumMbps = cluster.fold<double>(0.0, (sum, s) => sum + s.mbps);
      final sumLatency =
          cluster.fold<double>(0.0, (sum, s) => sum + s.latencyMs);
      final avgMbps = sumMbps / count;
      final avgLatency = sumLatency / count;

      final avgX = cluster.fold<double>(0.0, (sum, s) => sum + s.x) / count;
      final avgY = cluster.fold<double>(0.0, (sum, s) => sum + s.y) / count;

      final confidenceBonus = 1.0 + (0.12 * min(count - 1, 4));
      final score = avgMbps * confidenceBonus;

      if (score > highestScore) {
        highestScore = score;
        best = BestSpotResult(
          location: Offset(avgX, avgY),
          averageMbps: avgMbps,
          averageLatencyMs: avgLatency,
          sampleCount: count,
          score: score,
          isStrong: avgMbps >= 25.0,
        );
      }
    }

    return best;
  }

  /// Calculates distance in meters between two coordinates
  static double distanceMeters(Offset from, Offset to) {
    return sqrt(pow(to.dx - from.dx, 2) + pow(to.dy - from.dy, 2));
  }

  /// Calculates geographic bearing from 'from' to 'to' in degrees (0 = North, 90 = East)
  static double bearingDegrees(Offset from, Offset to) {
    final dx = to.dx - from.dx;
    final dy = to.dy - from.dy;
    final rad = atan2(dx, dy);
    var deg = rad * (180.0 / pi);
    return (deg % 360 + 360) % 360;
  }

  /// Returns relative angle (-180..+180 or 0..360) from current heading to target bearing
  static double relativeAngleDegrees(
      double currentHeading, double targetBearing) {
    var diff = (targetBearing - currentHeading) % 360;
    if (diff < 0) diff += 360;
    return diff;
  }
}
