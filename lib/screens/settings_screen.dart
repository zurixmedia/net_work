import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/scan_provider.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ScanProvider>();
    final settings = provider.settings;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Settings',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        children: [
          // Section: Signal Thresholds
          _buildSectionHeader('SIGNAL THRESHOLDS', isDark),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: _boxDecoration(isDark),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Weak Threshold',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '< ${settings.weakThresholdMbps.toStringAsFixed(0)} Mbps',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFEF4444),
                        ),
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: settings.weakThresholdMbps,
                  min: 5.0,
                  max: 20.0,
                  divisions: 15,
                  activeColor: const Color(0xFFEF4444),
                  onChanged: (val) {
                    if (val < settings.strongThresholdMbps) {
                      provider.updateSettings(
                        settings.copyWith(
                          weakThresholdMbps:
                              double.parse(val.toStringAsFixed(0)),
                        ),
                      );
                    }
                  },
                ),
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Strong Threshold',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '≥ ${settings.strongThresholdMbps.toStringAsFixed(0)} Mbps',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF10B981),
                        ),
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: settings.strongThresholdMbps,
                  min: 15.0,
                  max: 60.0,
                  divisions: 45,
                  activeColor: const Color(0xFF10B981),
                  onChanged: (val) {
                    if (val > settings.weakThresholdMbps) {
                      provider.updateSettings(
                        settings.copyWith(
                          strongThresholdMbps:
                              double.parse(val.toStringAsFixed(0)),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Section: Dead Reckoning (PDR)
          _buildSectionHeader('POSITION TRACKING (PDR)', isDark),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: _boxDecoration(isDark),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Step Length',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF3B82F6).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        settings.formatDistance(settings.stepLengthMeters),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF3B82F6),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Average stride length when walking naturally. Default is 0.70 m (2.3 ft).',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white54 : Colors.black54,
                  ),
                ),
                Slider(
                  value: settings.stepLengthMeters,
                  min: 0.40,
                  max: 1.20,
                  divisions: 16,
                  activeColor: const Color(0xFF3B82F6),
                  onChanged: (val) {
                    provider.updateSettings(
                      settings.copyWith(
                        stepLengthMeters: double.parse(val.toStringAsFixed(2)),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Section: Speed Sampling
          _buildSectionHeader('SPEED SAMPLING', isDark),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: _boxDecoration(isDark),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Time Interval',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  'Trigger background speed test continuously while moving.',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white54 : Colors.black54,
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 2, label: Text('2 sec (Fast)')),
                    ButtonSegment(value: 3, label: Text('3 sec')),
                    ButtonSegment(value: 5, label: Text('5 sec')),
                  ],
                  selected: {settings.sampleIntervalSeconds},
                  onSelectionChanged: (set) {
                    provider.updateSettings(
                      settings.copyWith(sampleIntervalSeconds: set.first),
                    );
                  },
                ),
                const Divider(height: 32),
                const Text(
                  'Step Trigger',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  'Also test speed every N steps taken while walking.',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white54 : Colors.black54,
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 1, label: Text('Every step')),
                    ButtonSegment(value: 2, label: Text('Every 2 steps')),
                    ButtonSegment(value: 4, label: Text('Every 4 steps')),
                  ],
                  selected: {settings.sampleIntervalSteps},
                  onSelectionChanged: (set) {
                    provider.updateSettings(
                      settings.copyWith(sampleIntervalSteps: set.first),
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Section: Units & Display
          _buildSectionHeader('PREFERENCES', isDark),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: _boxDecoration(isDark),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Distance Units',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'm', label: Text('Meters')),
                        ButtonSegment(value: 'ft', label: Text('Feet')),
                      ],
                      selected: {settings.units},
                      onSelectionChanged: (set) {
                        provider.updateSettings(
                          settings.copyWith(units: set.first),
                        );
                      },
                    ),
                  ],
                ),
                const Divider(height: 28),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Dark Mode',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    Switch(
                      value: settings.isDarkMode,
                      activeTrackColor: const Color(0xFF3B82F6),
                      onChanged: (val) {
                        provider.updateSettings(
                          settings.copyWith(isDarkMode: val),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Section: History
          _buildSectionHeader('DATA', isDark),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: _boxDecoration(isDark),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Clear Scan History',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'Delete all saved scans from this device.',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.white54 : Colors.black54,
                      ),
                    ),
                  ],
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFEF4444),
                  ),
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Clear Scan History?'),
                        content: const Text(
                          'This will remove all locally saved map scans.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text('Cancel'),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFEF4444),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () => Navigator.of(ctx).pop(true),
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await provider.storageService.clearHistory();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Scan history cleared.'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      }
                    }
                  },
                  child: const Text('Clear'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
        ),
      ),
    );
  }

  BoxDecoration _boxDecoration(bool isDark) {
    return BoxDecoration(
      color: isDark ? const Color(0xFF1E293B) : Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
      ),
    );
  }
}
