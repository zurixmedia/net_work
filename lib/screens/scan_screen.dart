import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/scan_provider.dart';
import '../widgets/live_status_bar.dart';
import '../widgets/room_map_painter.dart';
import 'result_screen.dart';

class ScanScreen extends StatelessWidget {
  const ScanScreen({super.key});

  void _showRecalibrateDialog(BuildContext context, ScanProvider provider) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.tune_rounded, color: Color(0xFF3B82F6)),
            SizedBox(width: 8),
            Text('Recalibrate Position'),
          ],
        ),
        content: const Text(
          'Pedestrian dead reckoning accumulates drift over time.\n\n'
          'Are you currently at a known reference point (e.g. back at the room\'s starting corner)? '
          'Recalibrating will snap your current tracking position to (0,0) and preserve all speed samples.',
          style: TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF3B82F6),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              provider.recalibratePosition(target: Offset.zero);
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Position recalibrated to origin (0, 0).'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
            child: const Text('Snap to Origin (0,0)'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleStopScan(BuildContext context, ScanProvider provider) async {
    final session = await provider.stopScan();
    if (!context.mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const ResultScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ScanProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pdrState = provider.pdrState;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldLeave = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Stop Scanning?'),
            content: const Text(
              'Leaving will stop the current network scan and save recorded points.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Keep Scanning'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Stop & Save'),
              ),
            ],
          ),
        );
        if (shouldLeave == true && context.mounted) {
          await _handleStopScan(context, provider);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Live Room Scan',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          actions: [
            // Drift Recalibration button
            TextButton.icon(
              icon: const Icon(Icons.sync_rounded, size: 18),
              label: const Text('Recalibrate'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF3B82F6),
                textStyle: const TextStyle(fontWeight: FontWeight.w600),
              ),
              onPressed: () => _showRecalibrateDialog(context, provider),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              // 1. Live Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: LiveStatusBar(
                  currentMbps: provider.currentMbps,
                  latencyMs: provider.currentLatency,
                  connectionType: provider.speedService.currentConnectionType,
                  isMeasuring: provider.isMeasuring,
                  isDark: isDark,
                ),
              ),

              // 2. Live Canvas (Heatmap + Path + User pointer)
              Expanded(
                child: Stack(
                  children: [
                    Container(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF0F172A)
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF1E293B)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: CustomPaint(
                          painter: RoomMapPainter(
                            path: pdrState.path,
                            samples: provider.samples,
                            currentPosition: pdrState.position,
                            currentHeading: pdrState.headingDegrees,
                            bestSpot: provider.bestSpot?.location,
                            isGuideMode: false,
                            isDark: isDark,
                            stepLength: provider.settings.stepLengthMeters,
                          ),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),

                    // Walk Simulation / Manual step button for testing & simulator
                    Positioned(
                      right: 28,
                      bottom: 20,
                      child: FloatingActionButton.extended(
                        heroTag: 'simulateStepBtn',
                        backgroundColor: isDark
                            ? const Color(0xFF334155)
                            : const Color(0xFFE2E8F0),
                        foregroundColor:
                            isDark ? Colors.white : const Color(0xFF0F172A),
                        elevation: 3,
                        icon: const Icon(Icons.directions_walk_rounded, size: 20),
                        label: const Text(
                          '+1 Step',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        onPressed: () => provider.simulateStep(),
                      ),
                    ),

                    // Compass / Heading badge
                    Positioned(
                      left: 28,
                      top: 20,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: (isDark ? Colors.black54 : Colors.white)
                              .withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF334155)
                                : const Color(0xFFCBD5E1),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Transform.rotate(
                              angle: (pdrState.headingDegrees) * (3.14159 / 180),
                              child: const Icon(
                                Icons.navigation_rounded,
                                size: 16,
                                color: Color(0xFFEF4444),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${pdrState.headingDegrees.toStringAsFixed(0)}°',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 3. Stats Strip
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatCol(
                      'Steps',
                      '${pdrState.stepCount}',
                      Icons.footprint_rounded,
                      isDark,
                    ),
                    _buildStatCol(
                      'Distance',
                      provider.settings
                          .formatDistance(pdrState.totalDistanceMeters),
                      Icons.straighten_rounded,
                      isDark,
                    ),
                    _buildStatCol(
                      'Samples',
                      '${provider.samples.length}',
                      Icons.scatter_plot_rounded,
                      isDark,
                    ),
                  ],
                ),
              ),

              // 4. Big Stop Button
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFEF4444),
                      foregroundColor: Colors.white,
                      elevation: 3,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.stop_rounded, size: 26),
                    label: const Text(
                      'Stop Scan & View Results',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onPressed: () => _handleStopScan(context, provider),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCol(
      String label, String value, IconData icon, bool isDark) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: const Color(0xFF3B82F6)),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: isDark ? Colors.white38 : Colors.black45,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
