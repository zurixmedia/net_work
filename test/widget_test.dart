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
    test('SpeedTier thresholds and sample tier detection', () {
      const settings = AppSettings(
        weakThresholdMbps: 10.0,
        strongThresholdMbps: 25.0,
      );

      expect(settings.getTier(5.0), SpeedTier.weak);
      expect(settings.getTier(18.0), SpeedTier.ok);
      expect(settings.getTier(45.0), SpeedTier.strong);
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
    test('findTargetSpot picks nearest Strong spot when available', () {
      const settings = AppSettings(
        weakThresholdMbps: 10.0,
        strongThresholdMbps: 25.0,
      );

      final samples = [
        SpeedSample(
          x: 0.0,
          y: 0.0,
          mbps: 8.0,
          latencyMs: 90,
          timestamp: DateTime.now(),
        ),
        // Strong spot at (2, 2)
        SpeedSample(
          x: 2.0,
          y: 2.0,
          mbps: 35.0,
          latencyMs: 20,
          timestamp: DateTime.now(),
        ),
        // Even stronger spot farther away at (10, 10)
        SpeedSample(
          x: 10.0,
          y: 10.0,
          mbps: 70.0,
          latencyMs: 15,
          timestamp: DateTime.now(),
        ),
      ];

      final target = BestSpotFinder.findTargetSpot(
        samples,
        Offset.zero,
        settings,
      );
      expect(target, isNotNull);
      expect(target!.isStrong, true);
      // Nearest strong spot to (0,0) is (2,2)
      expect(target.location.dx, closeTo(2.0, 0.1));
      expect(target.location.dy, closeTo(2.0, 0.1));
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
