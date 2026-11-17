import 'package:flutter/material.dart';
import 'speed_sample.dart';

class ScanSession {
  final String id;
  final DateTime startTime;
  final DateTime? endTime;
  final List<SpeedSample> samples;
  final List<Offset> pathPoints;
  final int stepCount;
  final double stepLength;
  final Offset? bestSpot;
  final double bestSpotMbps;

  const ScanSession({
    required this.id,
    required this.startTime,
    this.endTime,
    required this.samples,
    required this.pathPoints,
    required this.stepCount,
    required this.stepLength,
    this.bestSpot,
    this.bestSpotMbps = 0.0,
  });

  double get averageMbps {
    if (samples.isEmpty) return 0.0;
    final total = samples.fold<double>(0.0, (sum, s) => sum + s.mbps);
    return total / samples.length;
  }

  double get maxMbps {
    if (samples.isEmpty) return 0.0;
    return samples.fold<double>(0.0, (max, s) => s.mbps > max ? s.mbps : max);
  }

  double get averageLatency {
    if (samples.isEmpty) return 0.0;
    final total = samples.fold<double>(0.0, (sum, s) => sum + s.latencyMs);
    return total / samples.length;
  }

  double get totalDistanceMeters => stepCount * stepLength;

  Duration get duration =>
      (endTime ?? DateTime.now()).difference(startTime);

  Map<String, dynamic> toJson() => {
        'id': id,
        'startTime': startTime.toIso8601String(),
        'endTime': endTime?.toIso8601String(),
        'samples': samples.map((s) => s.toJson()).toList(),
        'pathPoints': pathPoints.map((p) => {'x': p.dx, 'y': p.dy}).toList(),
        'stepCount': stepCount,
        'stepLength': stepLength,
        'bestSpot':
            bestSpot != null ? {'x': bestSpot!.dx, 'y': bestSpot!.dy} : null,
        'bestSpotMbps': bestSpotMbps,
      };

  factory ScanSession.fromJson(Map<String, dynamic> json) => ScanSession(
        id: json['id'] as String,
        startTime: DateTime.parse(json['startTime'] as String),
        endTime: json['endTime'] != null
            ? DateTime.parse(json['endTime'] as String)
            : null,
        samples: (json['samples'] as List<dynamic>? ?? [])
            .map((e) => SpeedSample.fromJson(e as Map<String, dynamic>))
            .toList(),
        pathPoints: (json['pathPoints'] as List<dynamic>? ?? [])
            .map((e) => Offset(
                  (e['x'] as num).toDouble(),
                  (e['y'] as num).toDouble(),
                ))
            .toList(),
        stepCount: json['stepCount'] as int? ?? 0,
        stepLength: (json['stepLength'] as num?)?.toDouble() ?? 0.70,
        bestSpot: json['bestSpot'] != null
            ? Offset(
                (json['bestSpot']['x'] as num).toDouble(),
                (json['bestSpot']['y'] as num).toDouble(),
              )
            : null,
        bestSpotMbps: (json['bestSpotMbps'] as num?)?.toDouble() ?? 0.0,
      );
}
