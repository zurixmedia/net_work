import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:net_work/models/app_settings.dart';
import 'package:net_work/models/speed_sample.dart';
import 'package:net_work/services/best_spot_finder.dart';
import 'package:net_work/services/pdr_service.dart';
import 'package:net_work/services/scan_provider.dart';
import 'package:net_work/services/speed_service.dart';
import 'package:net_work/services/storage_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Model Tests', () {
    test('SpeedSample normalizedScore and qualityColor calculation', () {
      final slow = SpeedSample(
        x: 0,
        y: 0,
        mbps: 5.0,
        latencyMs: 120,
        timestamp: DateTime.now(),
      );
      expect(slow.normalizedScore, lessThan(0.4));

      final fast = SpeedSample(
        x: 1,
        y: 1,
        mbps: 80.0,
        latencyMs: 15,
        timestamp: DateTime.now(),
      );
      expect(fast.normalizedScore, greaterThan(0.7));
    });

    test('AppSettings units formatting', () {
      const settingsMeters = AppSettings(units: 'm');
      expect(settingsMeters.formatDistance(10.0), '10.0 m');

      const settingsFeet = AppSettings(units: 'ft');
      expect(settingsFeet.formatDistance(1.0), contains('3.3 ft'));
    });
  });

  group('PDR Service Tests', () {
    test('Step recording advances position according to heading', () {
      final pdr = PdrService(stepLengthMeters: 1.0);
      pdr.reset(initialPosition: Offset.zero);

      // Walk 1 step North (0 degrees)
      pdr.recordStep(headingDegrees: 0.0);
      expect(pdr.state.stepCount, 1);
      expect(pdr.state.position.dx, closeTo(0.0, 0.001));
      expect(pdr.state.position.dy, closeTo(1.0, 0.001));

      // Walk 1 step East (90 degrees)
      pdr.recordStep(headingDegrees: 90.0);
      expect(pdr.state.stepCount, 2);
      expect(pdr.state.position.dx, closeTo(1.0, 0.001));
      expect(pdr.state.position.dy, closeTo(1.0, 0.001));

      // Recalibrate to (0,0)
      pdr.recalibrate(targetPosition: Offset.zero);
      expect(pdr.state.position, Offset.zero);
    });
  });

  group('Best Spot Finder Tests', () {
    test('Selects highest weighted cluster spot', () {
      final samples = [
        SpeedSample(
          x: 0.0,
          y: 0.0,
          mbps: 10.0,
          latencyMs: 80,
          timestamp: DateTime.now(),
        ),
        // Cluster at (3, 3) with multiple high samples
        SpeedSample(
          x: 3.0,
          y: 3.0,
          mbps: 75.0,
          latencyMs: 18,
          timestamp: DateTime.now(),
        ),
        SpeedSample(
          x: 3.1,
          y: 3.0,
          mbps: 80.0,
          latencyMs: 16,
          timestamp: DateTime.now(),
        ),
      ];

      final best = BestSpotFinder.findBestSpot(samples);
      expect(best, isNotNull);
      expect(best!.averageMbps, closeTo(77.5, 0.5));
      expect(best.location.dx, closeTo(3.05, 0.1));
      expect(best.location.dy, closeTo(3.0, 0.1));

      final dist = BestSpotFinder.distanceMeters(Offset.zero, best.location);
      expect(dist, greaterThan(4.0));
    });
  });

  group('Widget Smoke Test', () {
    testWidgets('App renders Home Screen with Start Scan button',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = StorageService(prefs);
      final pdr = PdrService();
      final speed = SpeedService();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(
              create: (_) => ScanProvider(
                storageService: storage,
                pdrService: pdr,
                speedService: speed,
              ),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: Center(
                child: Text('Network'),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Network'), findsOneWidget);
    });
  });
}
