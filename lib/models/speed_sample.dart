import 'package:flutter/material.dart';

class SpeedSample {
  final double x; // meters from origin
  final double y; // meters from origin
  final double mbps;
  final double latencyMs;
  final DateTime timestamp;
  final int? rssiDbm;
  final String connectionType;

  const SpeedSample({
    required this.x,
    required this.y,
    required this.mbps,
    required this.latencyMs,
    required this.timestamp,
    this.rssiDbm,
    this.connectionType = 'wifi',
  });

  Map<String, dynamic> toJson() => {
        'x': x,
        'y': y,
        'mbps': mbps,
        'latencyMs': latencyMs,
        'timestamp': timestamp.toIso8601String(),
        'rssiDbm': rssiDbm,
        'connectionType': connectionType,
      };

  factory SpeedSample.fromJson(Map<String, dynamic> json) => SpeedSample(
        x: (json['x'] as num).toDouble(),
        y: (json['y'] as num).toDouble(),
        mbps: (json['mbps'] as num).toDouble(),
        latencyMs: (json['latencyMs'] as num).toDouble(),
        timestamp: DateTime.parse(json['timestamp'] as String),
        rssiDbm: json['rssiDbm'] as int?,
        connectionType: json['connectionType'] as String? ?? 'wifi',
      );

  /// Returns a normalized score between 0.0 (very poor) and 1.0 (excellent)
  /// Using a realistic logarithmic scale for network speeds up to 100 Mbps
  double get normalizedScore {
    if (mbps <= 0) return 0.0;
    if (mbps >= 100) return 1.0;
    // Fast curve: 5Mbps -> ~0.15, 20Mbps -> ~0.45, 50Mbps -> ~0.75, 100Mbps -> 1.0
    if (mbps <= 15) {
      return (mbps / 15.0) * 0.35;
    } else if (mbps <= 45) {
      return 0.35 + ((mbps - 15) / 30.0) * 0.35;
    } else {
      return 0.70 + ((mbps - 45) / 55.0) * 0.30;
    }
  }

  /// Color representing speed quality: Red (slow) -> Amber/Yellow (medium) -> Emerald/Green (fast)
  Color get qualityColor {
    final score = normalizedScore;
    if (score < 0.4) {
      // Red to Orange
      return Color.lerp(
        const Color(0xFFEF4444), // Red 500
        const Color(0xFFF59E0B), // Amber 500
        score / 0.4,
      )!;
    } else if (score < 0.7) {
      // Orange to Lime
      return Color.lerp(
        const Color(0xFFF59E0B),
        const Color(0xFF84CC16), // Lime 500
        (score - 0.4) / 0.3,
      )!;
    } else {
      // Lime to Vibrant Emerald Green
      return Color.lerp(
        const Color(0xFF84CC16),
        const Color(0xFF10B981), // Emerald 500
        (score - 0.7) / 0.3,
      )!;
    }
  }
}
