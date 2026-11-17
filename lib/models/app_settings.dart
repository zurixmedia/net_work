class AppSettings {
  final double stepLengthMeters;
  final int sampleIntervalSeconds;
  final int sampleIntervalSteps;
  final String units; // 'm' or 'ft'
  final bool isDarkMode;

  const AppSettings({
    this.stepLengthMeters = 0.70,
    this.sampleIntervalSeconds = 3,
    this.sampleIntervalSteps = 2,
    this.units = 'm',
    this.isDarkMode = false,
  });

  AppSettings copyWith({
    double? stepLengthMeters,
    int? sampleIntervalSeconds,
    int? sampleIntervalSteps,
    String? units,
    bool? isDarkMode,
  }) {
    return AppSettings(
      stepLengthMeters: stepLengthMeters ?? this.stepLengthMeters,
      sampleIntervalSeconds:
          sampleIntervalSeconds ?? this.sampleIntervalSeconds,
      sampleIntervalSteps: sampleIntervalSteps ?? this.sampleIntervalSteps,
      units: units ?? this.units,
      isDarkMode: isDarkMode ?? this.isDarkMode,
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
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        stepLengthMeters: (json['stepLengthMeters'] as num?)?.toDouble() ?? 0.70,
        sampleIntervalSeconds: json['sampleIntervalSeconds'] as int? ?? 3,
        sampleIntervalSteps: json['sampleIntervalSteps'] as int? ?? 2,
        units: json['units'] as String? ?? 'm',
        isDarkMode: json['isDarkMode'] as bool? ?? false,
      );
}
