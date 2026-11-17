import 'dart:async';
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/scan_session.dart';
import '../models/speed_sample.dart';
import 'best_spot_finder.dart';
import 'pdr_service.dart';
import 'speed_service.dart';
import 'storage_service.dart';

class ScanProvider extends ChangeNotifier {
  final StorageService storageService;
  final PdrService pdrService;
  final SpeedService speedService;

  AppSettings _settings = const AppSettings();
  AppSettings get settings => _settings;

  // Active scan state
  bool _isScanning = false;
  bool get isScanning => _isScanning;

  DateTime? _scanStartTime;
  final List<SpeedSample> _samples = [];
  List<SpeedSample> get samples => List.unmodifiable(_samples);

  PdrState _pdrState = const PdrState();
  PdrState get pdrState => _pdrState;

  double _currentMbps = 0.0;
  double get currentMbps => _currentMbps;

  double _currentLatency = 0.0;
  double get currentLatency => _currentLatency;

  bool _isMeasuring = false;
  bool get isMeasuring => _isMeasuring;

  BestSpotResult? _bestSpot;
  BestSpotResult? get bestSpot => _bestSpot;

  ScanSession? _lastSavedSession;
  ScanSession? get lastSavedSession => _lastSavedSession;

  // Guide mode state
  bool _isGuideMode = false;
  bool get isGuideMode => _isGuideMode;

  Timer? _intervalTimer;
  StreamSubscription? _pdrSubscription;
  StreamSubscription? _stepSubscription;
  StreamSubscription? _connSubscription;

  int _stepsSinceLastSample = 0;

  ScanProvider({
    required this.storageService,
    required this.pdrService,
    required this.speedService,
  }) {
    _init();
  }

  void _init() {
    _settings = storageService.loadSettings();
    _lastSavedSession = storageService.loadLastScan();
    pdrService.stepLengthMeters = _settings.stepLengthMeters;

    _connSubscription = speedService.connectionTypeStream.listen((_) {
      notifyListeners();
    });
  }

  void updateSettings(AppSettings newSettings) {
    _settings = newSettings;
    pdrService.stepLengthMeters = newSettings.stepLengthMeters;
    storageService.saveSettings(newSettings);
    notifyListeners();
  }

  void toggleTheme() {
    updateSettings(_settings.copyWith(isDarkMode: !_settings.isDarkMode));
  }

  void startScan() {
    _isScanning = true;
    _isGuideMode = false;
    _scanStartTime = DateTime.now();
    _samples.clear();
    _bestSpot = null;
    _stepsSinceLastSample = 0;
    _currentMbps = 0.0;
    _currentLatency = 0.0;

    pdrService.startTracking();
    _pdrSubscription?.cancel();
    _pdrSubscription = pdrService.stateStream.listen((state) {
      _pdrState = state;
      notifyListeners();
    });

    _stepSubscription?.cancel();
    _stepSubscription = pdrService.stepEventStream.listen((_) {
      _stepsSinceLastSample++;
      if (_stepsSinceLastSample >= _settings.sampleIntervalSteps) {
        _triggerSpeedSample();
      }
    });

    // Start timer for sample interval (e.g. every 3 seconds)
    _intervalTimer?.cancel();
    _intervalTimer = Timer.periodic(
      Duration(seconds: _settings.sampleIntervalSeconds),
      (_) => _triggerSpeedSample(),
    );

    // Initial immediate sample at origin
    _triggerSpeedSample();
    notifyListeners();
  }

  Future<void> _triggerSpeedSample() async {
    if (!_isScanning || _isMeasuring) return;
    _isMeasuring = true;
    _stepsSinceLastSample = 0;
    notifyListeners();

    try {
      final sample = await speedService.sampleAt(
        _pdrState.position.dx,
        _pdrState.position.dy,
      );

      if (_isScanning) {
        _samples.add(sample);
        _currentMbps = sample.mbps;
        _currentLatency = sample.latencyMs;

        // Recalculate best spot
        _bestSpot = BestSpotFinder.findBestSpot(_samples);
      }
    } catch (e) {
      debugPrint('Trigger sample error: $e');
    } finally {
      _isMeasuring = false;
      notifyListeners();
    }
  }

  /// Recalibrate position to a known point (e.g. origin or room corner)
  /// to honestly handle dead reckoning sensor drift
  void recalibratePosition({Offset target = Offset.zero}) {
    pdrService.recalibrate(targetPosition: target);
  }

  /// Manually trigger a step or simulate walking
  void simulateStep({double? headingDegrees}) {
    pdrService.recordStep(headingDegrees: headingDegrees);
  }

  void setManualHeading(double heading) {
    pdrService.updateHeadingManually(heading);
  }

  void setGuideMode(bool enabled) {
    _isGuideMode = enabled;
    if (enabled && !pdrService.state.isTracking) {
      // Keep tracking position and compass for live guidance
      pdrService.startTracking(initialPosition: _pdrState.position);
      _pdrSubscription?.cancel();
      _pdrSubscription = pdrService.stateStream.listen((state) {
        _pdrState = state;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  Future<ScanSession> stopScan() async {
    _isScanning = false;
    _intervalTimer?.cancel();
    _stepSubscription?.cancel();

    final endTime = DateTime.now();
    final session = ScanSession(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      startTime: _scanStartTime ?? endTime,
      endTime: endTime,
      samples: List.from(_samples),
      pathPoints: List.from(_pdrState.path),
      stepCount: _pdrState.stepCount,
      stepLength: _settings.stepLengthMeters,
      bestSpot: _bestSpot?.location,
      bestSpotMbps: _bestSpot?.averageMbps ?? 0.0,
    );

    _lastSavedSession = session;
    await storageService.saveLastScan(session);

    notifyListeners();
    return session;
  }

  void loadHistoricalSession(ScanSession session) {
    _samples.clear();
    _samples.addAll(session.samples);
    _bestSpot = BestSpotFinder.findBestSpot(_samples);
    _pdrState = PdrState(
      position: session.pathPoints.isNotEmpty
          ? session.pathPoints.last
          : Offset.zero,
      path: session.pathPoints,
      stepCount: session.stepCount,
      totalDistanceMeters: session.totalDistanceMeters,
    );
    _isScanning = false;
    _isGuideMode = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _intervalTimer?.cancel();
    _pdrSubscription?.cancel();
    _stepSubscription?.cancel();
    _connSubscription?.cancel();
    pdrService.dispose();
    speedService.dispose();
    super.dispose();
  }
}
