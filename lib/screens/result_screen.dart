import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/best_spot_finder.dart';
import '../services/scan_provider.dart';
import '../widgets/guidance_arrow.dart';
import '../widgets/room_map_painter.dart';
import 'home_screen.dart';

class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  bool _isGuideMode = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<ScanProvider>();
      if (_isGuideMode) {
        provider.setGuideMode(true);
      }
    });
  }

  void _toggleGuideMode(bool enabled) {
    setState(() {
      _isGuideMode = enabled;
    });
    context.read<ScanProvider>().setGuideMode(enabled);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ScanProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final samples = provider.samples;
    final pdrState = provider.pdrState;
    final bestSpot = provider.bestSpot;

    final double avgMbps = samples.isEmpty
        ? 0.0
        : samples.fold<double>(0.0, (sum, s) => sum + s.mbps) / samples.length;
    final double maxMbps = samples.isEmpty
        ? 0.0
        : samples.fold<double>(0.0, (m, s) => s.mbps > m ? s.mbps : m);
    final double avgLatency = samples.isEmpty
        ? 0.0
        : samples.fold<double>(0.0, (sum, s) => sum + s.latencyMs) /
            samples.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isGuideMode ? 'Guide to Best Spot' : 'Scan Results',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          if (!_isGuideMode && bestSpot != null)
            TextButton.icon(
              icon: const Icon(Icons.navigation_rounded, size: 18),
              label: const Text('Guide Me'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF10B981),
                textStyle: const TextStyle(fontWeight: FontWeight.bold),
              ),
              onPressed: () => _toggleGuideMode(true),
            ),
          IconButton(
            icon: const Icon(Icons.home_rounded),
            tooltip: 'Home',
            onPressed: () {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const HomeScreen()),
                (route) => false,
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: _isGuideMode && bestSpot != null
            ? _buildGuideModeView(context, provider, bestSpot, pdrState, isDark)
            : _buildOverviewView(
                context,
                provider,
                bestSpot,
                pdrState,
                avgMbps,
                maxMbps,
                avgLatency,
                isDark,
              ),
      ),
    );
  }

  Widget _buildOverviewView(
    BuildContext context,
    ScanProvider provider,
    BestSpotResult? bestSpot,
    dynamic pdrState,
    double avgMbps,
    double maxMbps,
    double avgLatency,
    bool isDark,
  ) {
    final settings = provider.settings;

    return Column(
      children: [
        // Best Spot Banner
        if (bestSpot != null)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF059669), Color(0xFF10B981)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF10B981).withValues(alpha: 0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.star_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'BEST SPOT LOCATED',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Text(
                        '${bestSpot.averageMbps.toStringAsFixed(1)} Mbps',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF047857),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                  icon: const Icon(Icons.explore_rounded, size: 18),
                  label: const Text(
                    'Guide',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  onPressed: () => _toggleGuideMode(true),
                ),
              ],
            ),
          ),

        // Heatmap Canvas
        Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color:
                    isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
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
                  targetSpot: bestSpot?.location,
                  isTargetStrong: bestSpot?.isStrong ?? false,
                  settings: settings,
                  isDark: isDark,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),

        // Heat Legend
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildLegendDot(const Color(0xFFEF4444),
                  'Weak (<${settings.weakThresholdMbps.toStringAsFixed(0)}M)'),
              const SizedBox(width: 16),
              _buildLegendDot(const Color(0xFFF59E0B),
                  'OK (${settings.weakThresholdMbps.toStringAsFixed(0)}-${settings.strongThresholdMbps.toStringAsFixed(0)}M)'),
              const SizedBox(width: 16),
              _buildLegendDot(const Color(0xFF10B981),
                  'Strong (≥${settings.strongThresholdMbps.toStringAsFixed(0)}M)'),
            ],
          ),
        ),

        // Metrics Summary Card
        Container(
          margin: const EdgeInsets.fromLTRB(16, 6, 16, 14),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color:
                  isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
            ),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  _buildMetricCol(
                      'Avg Speed', '${avgMbps.toStringAsFixed(1)} M', isDark),
                  _buildMetricCol(
                      'Max Speed', '${maxMbps.toStringAsFixed(1)} M', isDark),
                  _buildMetricCol('Avg Latency',
                      '${avgLatency.toStringAsFixed(0)} ms', isDark),
                  _buildMetricCol(
                      'Samples', '${provider.samples.length}', isDark),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () {
                        provider.startScan();
                        Navigator.of(context).pop();
                      },
                      child: const Text('New Scan'),
                    ),
                  ),
                  if (bestSpot != null) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        icon: const Icon(Icons.near_me_rounded),
                        label: const Text(
                          'Guide Me There',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        onPressed: () => _toggleGuideMode(true),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGuideModeView(
    BuildContext context,
    ScanProvider provider,
    BestSpotResult bestSpot,
    dynamic pdrState,
    bool isDark,
  ) {
    final settings = provider.settings;

    return Column(
      children: [
        // Mode switch header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                label: const Text('Back to Map'),
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => _toggleGuideMode(false),
              ),
              // Recalibrate button
              TextButton.icon(
                icon: const Icon(Icons.tune_rounded, size: 18),
                label: const Text('Recalibrate'),
                onPressed: () {
                  provider.recalibratePosition(target: Offset.zero);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Position reset to origin (0,0).'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
              ),
            ],
          ),
        ),

        // Big Guidance Arrow Card
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: GuidanceArrow(
            userPosition: pdrState.position,
            currentHeading: pdrState.headingDegrees,
            targetSpot: provider.targetSpot ?? bestSpot,
            formatDistance: settings.formatDistance,
            isDark: isDark,
          ),
        ),

        // Mini Live Map to see self moving toward the spot
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color:
                    isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
              ),
            ),
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: CustomPaint(
                    painter: RoomMapPainter(
                      path: pdrState.path,
                      samples: provider.samples,
                      currentPosition: pdrState.position,
                      currentHeading: pdrState.headingDegrees,
                      targetSpot: (provider.targetSpot ?? bestSpot).location,
                      isTargetStrong:
                          (provider.targetSpot ?? bestSpot).isStrong,
                      settings: settings,
                      isDark: isDark,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: FloatingActionButton.small(
                    heroTag: 'guideSimStep',
                    backgroundColor: const Color(0xFF3B82F6),
                    foregroundColor: Colors.white,
                    tooltip: 'Step Toward Target',
                    onPressed: () {
                      final target = (provider.targetSpot ?? bestSpot).location;
                      final bearing = BestSpotFinder.bearingDegrees(
                          pdrState.position, target);
                      provider.simulateStep(headingDegrees: bearing);
                    },
                    child: const Icon(Icons.directions_walk_rounded),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLegendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildMetricCol(String label, String value, bool isDark) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: isDark ? Colors.white38 : Colors.black45,
            ),
          ),
        ],
      ),
    );
  }
}
