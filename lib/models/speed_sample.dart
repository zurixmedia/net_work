import 'package:flutter/material.dart';
import 'app_settings.dart';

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

  SpeedTier getTier(AppSettings settings) => settings.getTier(mbps);

  /// Color representing speed tier
  Color tierColor(AppSettings settings) {
    final tier = getTier(settings);
    switch (tier) {
      case SpeedTier.weak:
        return const Color(0xFFEF4444); // Red 500
      case SpeedTier.ok:
        return const Color(0xFFF59E0B); // Amber 500
      case SpeedTier.strong:
        return const Color(0xFF10B981); // Emerald 500
    }
  }

  /// Normalized score between 0.0 and 1.0
  double get normalizedScore {
    if (mbps <= 0) return 0.0;
    if (mbps >= 100) return 1.0;
    if (mbps <= 10) {
      return (mbps / 10.0) * 0.33;
    } else if (mbps <= 25) {
      return 0.33 + ((mbps - 10) / 15.0) * 0.33;
    } else {
      return 0.66 + ((mbps - 25) / 75.0) * 0.34;
    }
  }

  Color get qualityColor {
    if (mbps < 10) {
      return const Color(0xFFEF4444);
    } else if (mbps < 25) {
      return const Color(0xFFF59E0B);
    } else {
      return const Color(0xFF10B981);
    }
  }
}
