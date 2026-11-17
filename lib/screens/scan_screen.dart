import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/app_settings.dart';
import '../services/scan_provider.dart';
import '../widgets/guidance_arrow.dart';
import '../widgets/room_map_painter.dart';
import 'result_screen.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with TickerProviderStateMixin {
  // Smooth position gliding over 250ms
  late AnimationController _posController;
  late Animation<double> _posAnimation;
  Offset _previousPos = Offset.zero;
  Offset _targetPos = Offset.zero;

  // Soft pulse for strong heatmap nodes
  late AnimationController _pulseController;

  final FocusNode _keyboardFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();

    _posController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _posAnimation = CurvedAnimation(
      parent: _posController,
      curve: Curves.easeOutCubic,
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();

    // Auto-focus for web keyboard arrow controls
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (kIsWeb) {
        _keyboardFocusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _posController.dispose();
    _pulseController.dispose();
    _keyboardFocusNode.dispose();
    super.dispose();
  }

  void _onPositionChanged(Offset newPos) {
    if (newPos != _targetPos) {
      _previousPos = Offset.lerp(_previousPos, _targetPos, _posAnimation.value) ??
          _targetPos;
      _targetPos = newPos;
      _posController.forward(from: 0.0);
    }
  }

  void _handleKeyEvent(KeyEvent event, ScanProvider provider) {
    if (event is! KeyDownEvent) return;

    if (event.logicalKey == LogicalKeyboardKey.arrowUp ||
        event.logicalKey == LogicalKeyboardKey.keyW) {
      provider.walkDirection(0.0); // North
    } else if (event.logicalKey == LogicalKeyboardKey.arrowRight ||
        event.logicalKey == LogicalKeyboardKey.keyD) {
      provider.walkDirection(90.0); // East
    } else if (event.logicalKey == LogicalKeyboardKey.arrowDown ||
        event.logicalKey == LogicalKeyboardKey.keyS) {
      provider.walkDirection(180.0); // South
    } else if (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
        event.logicalKey == LogicalKeyboardKey.keyA) {
      provider.walkDirection(270.0); // West
    } else if (event.logicalKey == LogicalKeyboardKey.space) {
      provider.simulateStep();
    }
  }

  Future<void> _handleStopScan(
      BuildContext context, ScanProvider provider) async {
    await provider.stopScan();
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
    final settings = provider.settings;

    // Track position changes to animate smoothly at 60fps
    _onPositionChanged(pdrState.position);

    // Only show demo controls when on Web or when sensors are not detected
    final bool showDemoControls = kIsWeb || !pdrState.hasSensors;

    return KeyboardListener(
      focusNode: _keyboardFocusNode,
      autofocus: true,
      onKeyEvent: (e) => _handleKeyEvent(e, provider),
      child: PopScope(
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
              TextButton.icon(
                icon: const Icon(Icons.sync_rounded, size: 18),
                label: const Text('Recalibrate'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF3B82F6),
                  textStyle: const TextStyle(fontWeight: FontWeight.w600),
                ),
                onPressed: () {
                  provider.recalibratePosition(target: Offset.zero);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Position recalibrated to (0, 0).'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
              ),
            ],
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Column(
                  children: [
                    // 1. Google Maps / Ookla Inspired Header Card
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                      child: _buildHeaderCard(provider, settings, isDark),
                    ),

                    // 2. Guidance Indicator Card (points to nearest Strong spot)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: GuidanceArrow(
                        userPosition: pdrState.position,
                        currentHeading: pdrState.headingDegrees,
                        targetSpot: provider.targetSpot,
                        formatDistance: settings.formatDistance,
                        isDark: isDark,
                      ),
                    ),

                    const SizedBox(height: 8),

                    // 3. Central Map Canvas (Fixed North-up, User Moves)
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16),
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
                        child: Stack(
                          children: [
                            // 60fps RepaintBoundary CustomPaint
                            ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: AnimatedBuilder(
                                animation: Listenable.merge(
                                    [_posAnimation, _pulseController]),
                                builder: (context, _) {
                                  final currentAnimatedPos = Offset.lerp(
                                        _previousPos,
                                        _targetPos,
                                        _posAnimation.value,
                                      ) ??
                                      _targetPos;

                                  return RepaintBoundary(
                                    child: CustomPaint(
                                      painter: RoomMapPainter(
                                        path: pdrState.path,
                                        samples: provider.samples,
                                        currentPosition: currentAnimatedPos,
                                        currentHeading: pdrState.headingDegrees,
                                        targetSpot:
                                            provider.targetSpot?.location,
                                        isTargetStrong:
                                            provider.targetSpot?.isStrong ??
                                                false,
                                        pulseValue: _pulseController.value,
                                        settings: settings,
                                        isDark: isDark,
                                      ),
                                      child: const SizedBox.expand(),
                                    ),
                                  );
                                },
                              ),
                            ),

                            // Strong Signal Entered Banner
                            if (provider.isUserInStrongArea)
                              Positioned(
                                top: 14,
                                left: 16,
                                right: 16,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981),
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF10B981)
                                            .withValues(alpha: 0.35),
                                        blurRadius: 12,
                                        offset: const Offset(0, 3),
                                      )
                                    ],
                                  ),
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.check_circle_rounded,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        'Strong signal here',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                            // Map Legend (Weak / OK / Strong) at Bottom
                            Positioned(
                              bottom: 12,
                              left: 12,
                              right: showDemoControls ? 90 : 12,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: (isDark
                                          ? const Color(0xFF1E293B)
                                          : Colors.white)
                                      .withValues(alpha: 0.88),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isDark
                                        ? const Color(0xFF334155)
                                        : const Color(0xFFCBD5E1),
                                  ),
                                ),
                                child: Wrap(
                                  alignment: WrapAlignment.spaceAround,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  children: [
                                    _buildLegendItem(
                                      const Color(0xFFEF4444),
                                      'Weak (<${settings.weakThresholdMbps.toStringAsFixed(0)}M)',
                                      hasGlow: false,
                                      isDark: isDark,
                                    ),
                                    _buildLegendItem(
                                      const Color(0xFFF59E0B),
                                      'OK (${settings.weakThresholdMbps.toStringAsFixed(0)}-${settings.strongThresholdMbps.toStringAsFixed(0)}M)',
                                      hasGlow: true,
                                      isDark: isDark,
                                    ),
                                    _buildLegendItem(
                                      const Color(0xFF10B981),
                                      'Strong (≥${settings.strongThresholdMbps.toStringAsFixed(0)}M)',
                                      hasGlow: true,
                                      isDark: isDark,
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            // Demo Mode Controller (Only when on Web or no sensors)
                            if (showDemoControls)
                              Positioned(
                                right: 12,
                                bottom: 12,
                                child: _buildDemoControls(provider, isDark),
                              ),
                          ],
                        ),
                      ),
                    ),

                    // 4. Primary Action Button (Stop Scan)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      child: SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            foregroundColor: Colors.white,
                            elevation: 3,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          icon: const Icon(Icons.stop_circle_rounded, size: 26),
                          label: const Text(
                            'Stop Scan & View Heatmap',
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
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCard(
      ScanProvider provider, AppSettings settings, bool isDark) {
    final mbps = provider.currentMbps;
    final tier = settings.getTier(mbps);

    Color tierColor;
    String tierLabel;
    switch (tier) {
      case SpeedTier.weak:
        tierColor = const Color(0xFFEF4444);
        tierLabel = 'Weak';
        break;
      case SpeedTier.ok:
        tierColor = const Color(0xFFF59E0B);
        tierLabel = 'OK';
        break;
      case SpeedTier.strong:
        tierColor = const Color(0xFF10B981);
        tierLabel = 'Strong';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 3),
          )
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Connection & Latency Info
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    provider.speedService.currentConnectionType.toLowerCase().contains('mobile')
                        ? Icons.signal_cellular_alt_rounded
                        : Icons.wifi_rounded,
                    size: 18,
                    color: const Color(0xFF3B82F6),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    provider.speedService.currentConnectionType,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    provider.currentLatency > 0
                        ? '${provider.currentLatency.toStringAsFixed(0)} ms'
                        : 'Checking...',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (provider.isMeasuring)
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFF3B82F6),
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ],
          ),

          // Central Large Animated Mbps Readout & Status Chip
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Animated Number Counter
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.0, end: mbps),
                duration: const Duration(milliseconds: 350),
                builder: (context, value, _) {
                  return Text(
                    value > 0 ? value.toStringAsFixed(1) : '--',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: value > 0
                          ? tierColor
                          : (isDark ? Colors.white38 : Colors.black38),
                      letterSpacing: -0.5,
                    ),
                  );
                },
              ),
              const SizedBox(width: 6),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Mbps',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white54 : Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 2),
                  // Threshold Status Chip
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: tierColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: tierColor,
                        width: 1.2,
                      ),
                    ),
                    child: Text(
                      tierLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: tierColor,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label,
      {required bool hasGlow, required bool isDark}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: hasGlow
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.6),
                      blurRadius: 4,
                      spreadRadius: 1,
                    )
                  ]
                : null,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: isDark ? Colors.white70 : Colors.black87,
          ),
        ),
      ],
    );
  }

  Widget _buildDemoControls(ScanProvider provider, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: (isDark ? const Color(0xFF1E293B) : Colors.white)
            .withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, 3),
          )
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF3B82F6).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              'Demo mode',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Color(0xFF3B82F6),
              ),
            ),
          ),
          const SizedBox(height: 6),
          // D-Pad North
          IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 24),
            tooltip: 'Walk North (W / ↑)',
            onPressed: () => provider.walkDirection(0.0),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // West
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: const Icon(Icons.keyboard_arrow_left_rounded, size: 24),
                tooltip: 'Walk West (A / ←)',
                onPressed: () => provider.walkDirection(270.0),
              ),
              // Step forward in current heading
              GestureDetector(
                onTap: () => provider.simulateStep(),
                child: Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF3B82F6),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    '+1',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              // East
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: const Icon(Icons.keyboard_arrow_right_rounded, size: 24),
                tooltip: 'Walk East (D / →)',
                onPressed: () => provider.walkDirection(90.0),
              ),
            ],
          ),
          // South
          IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 24),
            tooltip: 'Walk South (S / ↓)',
            onPressed: () => provider.walkDirection(180.0),
          ),
        ],
      ),
    );
  }
}
