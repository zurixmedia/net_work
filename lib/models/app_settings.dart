enum SpeedTier {
  weak,
  ok,
  strong,
}

class AppSettings {
  final double stepLengthMeters;
  final int sampleIntervalSeconds;
  final int sampleIntervalSteps;
  final String units; // 'm' or 'ft'
  final bool isDarkMode;
  final double weakThresholdMbps;
  final double strongThresholdMbps;

  const AppSettings({
    this.stepLengthMeters = 0.70,
    this.sampleIntervalSeconds = 2,
    this.sampleIntervalSteps = 2,
    this.units = 'm',
    this.isDarkMode = false,
    this.weakThresholdMbps = 10.0,
    this.strongThresholdMbps = 25.0,
  });

  SpeedTier getTier(double mbps) {
    if (mbps < weakThresholdMbps) {
      return SpeedTier.weak;
    } else if (mbps < strongThresholdMbps) {
      return SpeedTier.ok;
    } else {
      return SpeedTier.strong;
    }
  }

  AppSettings copyWith({
    double? stepLengthMeters,
    int? sampleIntervalSeconds,
    int? sampleIntervalSteps,
    String? units,
    bool? isDarkMode,
    double? weakThresholdMbps,
    double? strongThresholdMbps,
  }) {
    return AppSettings(
      stepLengthMeters: stepLengthMeters ?? this.stepLengthMeters,
      sampleIntervalSeconds:
          sampleIntervalSeconds ?? this.sampleIntervalSeconds,
      sampleIntervalSteps: sampleIntervalSteps ?? this.sampleIntervalSteps,
      units: units ?? this.units,
      isDarkMode: isDarkMode ?? this.isDarkMode,
      weakThresholdMbps: weakThresholdMbps ?? this.weakThresholdMbps,
      strongThresholdMbps: strongThresholdMbps ?? this.strongThresholdMbps,
    );
  }

  String formatDistance(double meters) {
    if (units == 'ft') {
      final feet = meters * 3.28084;
      return '${feet.toStringAsFixed(1)} ft';
    }
    return '${meters.toStringAsFixed(1)} m';
  }

  Map<String, dynamic> toJson() => {
        'stepLengthMeters': stepLengthMeters,
        'sampleIntervalSeconds': sampleIntervalSeconds,
        'sampleIntervalSteps': sampleIntervalSteps,
        'units': units,
        'isDarkMode': isDarkMode,
        'weakThresholdMbps': weakThresholdMbps,
        'strongThresholdMbps': strongThresholdMbps,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        stepLengthMeters: (json['stepLengthMeters'] as num?)?.toDouble() ?? 0.70,
        sampleIntervalSeconds: json['sampleIntervalSeconds'] as int? ?? 2,
        sampleIntervalSteps: json['sampleIntervalSteps'] as int? ?? 2,
        units: json['units'] as String? ?? 'm',
        isDarkMode: json['isDarkMode'] as bool? ?? false,
        weakThresholdMbps:
            (json['weakThresholdMbps'] as num?)?.toDouble() ?? 10.0,
        strongThresholdMbps:
            (json['strongThresholdMbps'] as num?)?.toDouble() ?? 25.0,
      );
}
