import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/speed_sample.dart';

class SpeedTestResult {
  final double mbps;
  final double latencyMs;
  final String connectionType;
  final int? rssiDbm;
  final DateTime timestamp;

  const SpeedTestResult({
    required this.mbps,
    required this.latencyMs,
    required this.connectionType,
    this.rssiDbm,
    required this.timestamp,
  });
}

class SpeedService {
  final http.Client _client;
  final Connectivity _connectivity;

  bool _isTesting = false;
  bool get isTesting => _isTesting;

  String _currentConnectionType = 'Wi-Fi';
  String get currentConnectionType => _currentConnectionType;

  StreamSubscription? _connectivitySubscription;
  final StreamController<String> _connectionTypeController =
      StreamController<String>.broadcast();
  Stream<String> get connectionTypeStream => _connectionTypeController.stream;

  // Moving average window for last 3 samples
  final List<double> _recentMbps = [];
  double _smoothedMbps = 0.0;
  double get smoothedMbps => _smoothedMbps;

  // CORS-friendly endpoints with ~200 KB chunks
  static const List<String> _chunkEndpoints = [
    'https://speed.cloudflare.com/__down?bytes=200000',
    'https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css', // ~170 KB, CORS enabled
    'https://speed.cloudflare.com/__down?bytes=200000',
  ];

  static const List<String> _latencyEndpoints = [
    'https://speed.cloudflare.com/__down?bytes=0',
    'https://cloudflare.com/cdn-cgi/trace',
  ];

  SpeedService({
    http.Client? client,
    Connectivity? connectivity,
  })  : _client = client ?? http.Client(),
        _connectivity = connectivity ?? Connectivity() {
    _initConnectivity();
  }

  void _initConnectivity() {
    try {
      _connectivity.checkConnectivity().then(_updateConnectivity);
      _connectivitySubscription =
          _connectivity.onConnectivityChanged.listen(_updateConnectivity);
    } catch (e) {
      debugPrint('SpeedService connectivity listener error: $e');
      _currentConnectionType = 'Wi-Fi';
    }
  }

  void _updateConnectivity(List<ConnectivityResult> results) {
    if (results.contains(ConnectivityResult.wifi)) {
      _currentConnectionType = 'Wi-Fi';
    } else if (results.contains(ConnectivityResult.mobile)) {
      _currentConnectionType = 'Mobile';
    } else if (results.contains(ConnectivityResult.ethernet)) {
      _currentConnectionType = 'Ethernet';
    } else if (results.contains(ConnectivityResult.none) || results.isEmpty) {
      _currentConnectionType = 'Offline';
    } else {
      _currentConnectionType = 'Connected';
    }
    _connectionTypeController.add(_currentConnectionType);
  }

  /// Measures speed using 2 parallel ~200 KB downloads and smooths with moving average
  Future<SpeedTestResult> measureNetworkSpeed() async {
    if (_isTesting) {
      return SpeedTestResult(
        mbps: _smoothedMbps,
        latencyMs: 0.0,
        connectionType: _currentConnectionType,
        timestamp: DateTime.now(),
      );
    }

    _isTesting = true;
    final now = DateTime.now();

    try {
      // 1. Measure latency (HEAD / tiny request)
      final latency = await _measureLatency();

      // 2. Run 2 parallel ~200 KB downloads to measure aggregate throughput
      final rawMbps = await _measureParallelDownloadSpeed();

      // 3. Update moving average of last 3 samples
      if (rawMbps > 0) {
        _recentMbps.add(rawMbps);
        if (_recentMbps.length > 3) {
          _recentMbps.removeAt(0);
        }
        _smoothedMbps =
            _recentMbps.reduce((a, b) => a + b) / _recentMbps.length;
      } else if (_recentMbps.isNotEmpty) {
        _smoothedMbps =
            _recentMbps.reduce((a, b) => a + b) / _recentMbps.length;
      } else {
        _smoothedMbps = 0.0;
      }

      final int? rssi = await _readWifiRssi();

      return SpeedTestResult(
        mbps: double.parse(_smoothedMbps.toStringAsFixed(1)),
        latencyMs: latency,
        connectionType: _currentConnectionType,
        rssiDbm: rssi,
        timestamp: now,
      );
    } catch (e) {
      debugPrint('Speed measurement error: $e');
      return SpeedTestResult(
        mbps: _smoothedMbps,
        latencyMs: 999.0,
        connectionType: _currentConnectionType,
        timestamp: now,
      );
    } finally {
      _isTesting = false;
    }
  }

  Future<double> _measureLatency() async {
    for (final url in _latencyEndpoints) {
      try {
        final uri =
            Uri.parse('$url?t=${DateTime.now().millisecondsSinceEpoch}');
        final sw = Stopwatch()..start();
        final response = await _client.head(uri).timeout(
              const Duration(seconds: 2),
            );
        sw.stop();
        if (response.statusCode >= 200 && response.statusCode < 400) {
          final ms = sw.elapsedMicroseconds / 1000.0;
          return double.parse(ms.toStringAsFixed(1));
        }
      } catch (_) {
        continue;
      }
    }
    return 35.0; // fallback latency
  }

  Future<double> _measureParallelDownloadSpeed() async {
    final sw = Stopwatch()..start();
    try {
      final futures = [
        _downloadSingleChunk(_chunkEndpoints[0]),
        _downloadSingleChunk(_chunkEndpoints[1]),
      ];

      final results = await Future.wait(futures).timeout(
        const Duration(seconds: 4),
        onTimeout: () => [0, 0],
      );

      sw.stop();
      final totalBytes = results[0] + results[1];
      if (totalBytes <= 0) return 0.0;

      final seconds = sw.elapsedMicroseconds / 1000000.0;
      if (seconds <= 0) return 50.0;

      // Mbps = (Bytes * 8 bits) / (Seconds * 1,000,000)
      final mbps = (totalBytes * 8.0) / (seconds * 1000000.0);
      return double.parse(mbps.toStringAsFixed(2));
    } catch (_) {
      return 0.0;
    }
  }

  Future<int> _downloadSingleChunk(String endpoint) async {
    try {
      final uri =
          Uri.parse('$endpoint?cacheBust=${DateTime.now().microsecondsSinceEpoch}');
      final response = await _client.get(uri).timeout(
            const Duration(seconds: 3),
          );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response.bodyBytes.length;
      }
    } catch (_) {}
    return 0;
  }

  Future<int?> _readWifiRssi() async {
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        return null;
      }
    } catch (_) {}
    return null;
  }

  void resetMovingAverage() {
    _recentMbps.clear();
    _smoothedMbps = 0.0;
  }

  void dispose() {
    _connectivitySubscription?.cancel();
    _connectionTypeController.close();
    _client.close();
  }
}
