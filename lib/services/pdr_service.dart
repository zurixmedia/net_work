import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:sensors_plus/sensors_plus.dart';

class PdrState {
  final Offset position; // (x, y) in meters from origin
  final double headingDegrees; // 0..360 (0=North, 90=East)
  final int stepCount;
  final double totalDistanceMeters;
  final List<Offset> path;
  final bool isTracking;
  final bool hasSensors;

  const PdrState({
    this.position = Offset.zero,
    this.headingDegrees = 0.0,
    this.stepCount = 0,
    this.totalDistanceMeters = 0.0,
    this.path = const [Offset.zero],
    this.isTracking = false,
    this.hasSensors = false,
  });

  PdrState copyWith({
    Offset? position,
    double? headingDegrees,
    int? stepCount,
    double? totalDistanceMeters,
    List<Offset>? path,
    bool? isTracking,
    bool? hasSensors,
  }) {
    return PdrState(
      position: position ?? this.position,
      headingDegrees: headingDegrees ?? this.headingDegrees,
      stepCount: stepCount ?? this.stepCount,
      totalDistanceMeters: totalDistanceMeters ?? this.totalDistanceMeters,
      path: path ?? this.path,
      isTracking: isTracking ?? this.isTracking,
      hasSensors: hasSensors ?? this.hasSensors,
    );
  }
}

class PdrService {
  double stepLengthMeters;

  PdrState _state = const PdrState();
  PdrState get state => _state;

  final StreamController<PdrState> _stateController =
      StreamController<PdrState>.broadcast();
  Stream<PdrState> get stateStream => _stateController.stream;

  final StreamController<int> _stepEventController =
      StreamController<int>.broadcast();
  Stream<int> get stepEventStream => _stepEventController.stream;

  StreamSubscription? _accelerometerSubscription;
  StreamSubscription? _compassSubscription;

  // Step detection filter variables
  double _filteredMagnitude = 0.0;
  bool _isWaveRising = false;
  DateTime _lastStepTime = DateTime.fromMillisecondsSinceEpoch(0);
  static const double _lowPassAlpha = 0.25;
  static const double _stepPeakThreshold = 1.6; // m/s² above baseline
  static const double _stepValleyThreshold = 0.4;
  static const int _refractoryPeriodMs = 280; // minimum ms between steps

  // Compass smoothing
  double _smoothedHeading = 0.0;
  static const double _compassFilterAlpha = 0.18; // smooth low-pass

  bool _hasSensorsDetected = false;
  bool get hasSensorsDetected => _hasSensorsDetected;

  PdrService({this.stepLengthMeters = 0.70});

  void startTracking({Offset initialPosition = Offset.zero}) {
    reset(initialPosition: initialPosition);
    _state = _state.copyWith(
      isTracking: true,
      hasSensors: _hasSensorsDetected,
    );
    _notifyState();

    if (!kIsWeb) {
      _listenCompass();
      _listenAccelerometer();
    } else {
      _hasSensorsDetected = false;
      _state = _state.copyWith(hasSensors: false);
      _notifyState();
    }
  }

  void stopTracking() {
    _accelerometerSubscription?.cancel();
    _accelerometerSubscription = null;
    _compassSubscription?.cancel();
    _compassSubscription = null;

    _state = _state.copyWith(isTracking: false);
    _notifyState();
  }

  void reset({Offset initialPosition = Offset.zero}) {
    _state = PdrState(
      position: initialPosition,
      headingDegrees: _smoothedHeading,
      stepCount: 0,
      totalDistanceMeters: 0.0,
      path: [initialPosition],
      isTracking: _state.isTracking,
      hasSensors: _hasSensorsDetected,
    );
    _filteredMagnitude = 0.0;
    _isWaveRising = false;
    _lastStepTime = DateTime.fromMillisecondsSinceEpoch(0);
    _notifyState();
  }

  /// Recalibrate position to a known point (e.g. corner of room or origin)
  void recalibrate({Offset targetPosition = Offset.zero}) {
    final updatedPath = List<Offset>.from(_state.path)..add(targetPosition);
    _state = _state.copyWith(
      position: targetPosition,
      path: updatedPath,
    );
    _notifyState();
  }

  /// Trigger a step programmatically (used by physical detector or Demo mode)
  void recordStep({double? headingDegrees}) {
    final heading = headingDegrees ?? _smoothedHeading;
    final rad = heading * (pi / 180.0);

    // Fixed North-up coordinate system:
    // X is East (right), Y is North (up)
    final dx = stepLengthMeters * sin(rad);
    final dy = stepLengthMeters * cos(rad);

    final newPos = Offset(_state.position.dx + dx, _state.position.dy + dy);
    final newPath = List<Offset>.from(_state.path)..add(newPos);
    final newCount = _state.stepCount + 1;
    final newDist = _state.totalDistanceMeters + stepLengthMeters;

    _state = _state.copyWith(
      position: newPos,
      headingDegrees: heading,
      stepCount: newCount,
      totalDistanceMeters: newDist,
      path: newPath,
    );

    _stepEventController.add(newCount);
    _notifyState();
  }

  /// Low-pass filter heading taking 360 wrap-around into account
  void _updateHeadingSmoothed(double rawHeading) {
    _hasSensorsDetected = true;
    final normalizedRaw = (rawHeading % 360 + 360) % 360;

    // Shortest angular distance
    double diff = (normalizedRaw - _smoothedHeading + 540) % 360 - 180;
    _smoothedHeading = (_smoothedHeading + _compassFilterAlpha * diff) % 360;
    if (_smoothedHeading < 0) _smoothedHeading += 360;

    _state = _state.copyWith(
      headingDegrees: _smoothedHeading,
      hasSensors: true,
    );
    _notifyState();
  }

  void updateHeadingManually(double heading) {
    _smoothedHeading = (heading % 360 + 360) % 360;
    _state = _state.copyWith(headingDegrees: _smoothedHeading);
    _notifyState();
  }

  void _listenCompass() {
    try {
      if (FlutterCompass.events != null) {
        _compassSubscription = FlutterCompass.events!.listen(
          (CompassEvent event) {
            final heading = event.heading;
            if (heading != null) {
              _updateHeadingSmoothed(heading);
            }
          },
          onError: (e) {
            debugPrint('PdrService: Compass error: $e');
          },
        );
      }
    } catch (e) {
      debugPrint('PdrService: Compass exception: $e');
    }
  }

  void _listenAccelerometer() {
    try {
      _accelerometerSubscription = userAccelerometerEventStream().listen(
        (UserAccelerometerEvent event) {
          _hasSensorsDetected = true;
          _processAccelerometerSample(event.x, event.y, event.z);
        },
        onError: (e) {
          debugPrint('PdrService: UserAccelerometer error: $e');
          _fallbackToStandardAccelerometer();
        },
      );
    } catch (e) {
      debugPrint('PdrService: UserAccelerometer exception: $e');
      _fallbackToStandardAccelerometer();
    }
  }

  void _fallbackToStandardAccelerometer() {
    try {
      _accelerometerSubscription?.cancel();
      _accelerometerSubscription = accelerometerEventStream().listen(
        (AccelerometerEvent event) {
          _hasSensorsDetected = true;
          final rawMag =
              sqrt(event.x * event.x + event.y * event.y + event.z * event.z);
          final userMag = (rawMag - 9.80665).abs();
          _processMagnitude(userMag);
        },
        onError: (e) {
          debugPrint('PdrService: Standard accelerometer error: $e');
        },
      );
    } catch (e) {
      debugPrint('PdrService: Accelerometer fallback exception: $e');
    }
  }

  void _processAccelerometerSample(double x, double y, double z) {
    final rawMag = sqrt(x * x + y * y + z * z);
    _processMagnitude(rawMag);
  }

  void _processMagnitude(double magnitude) {
    _filteredMagnitude =
        _lowPassAlpha * magnitude + (1.0 - _lowPassAlpha) * _filteredMagnitude;

    final now = DateTime.now();
    final elapsedSinceLastStep = now.difference(_lastStepTime).inMilliseconds;

    if (_filteredMagnitude > _stepPeakThreshold) {
      if (!_isWaveRising && elapsedSinceLastStep > _refractoryPeriodMs) {
        _isWaveRising = true;
      }
    } else if (_filteredMagnitude < _stepValleyThreshold) {
      if (_isWaveRising) {
        _isWaveRising = false;
        _lastStepTime = now;
        recordStep();
      }
    }
  }

  void _notifyState() {
    if (!_stateController.isClosed) {
      _stateController.add(_state);
    }
  }

  void dispose() {
    stopTracking();
    _stateController.close();
    _stepEventController.close();
  }
}
