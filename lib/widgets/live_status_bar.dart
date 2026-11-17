import 'package:flutter/material.dart';

class LiveStatusBar extends StatelessWidget {
  final double currentMbps;
  final double latencyMs;
  final String connectionType;
  final int? rssiDbm;
  final bool isMeasuring;
  final bool isDark;

  const LiveStatusBar({
    super.key,
    required this.currentMbps,
    required this.latencyMs,
    required this.connectionType,
    this.rssiDbm,
    required this.isMeasuring,
    this.isDark = true,
  });

  IconData get _connectionIcon {
    final lower = connectionType.toLowerCase();
    if (lower.contains('wi-fi') || lower.contains('wifi')) {
      return Icons.wifi_rounded;
    } else if (lower.contains('mobile') || lower.contains('cellular')) {
      return Icons.signal_cellular_alt_rounded;
    } else if (lower.contains('offline')) {
      return Icons.wifi_off_rounded;
    }
    return Icons.network_check_rounded;
  }

  Color get _speedColor {
    if (currentMbps <= 0) return Colors.grey;
    if (currentMbps < 15) return const Color(0xFFEF4444);
    if (currentMbps < 45) return const Color(0xFFF59E0B);
    return const Color(0xFF10B981);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Connection Type
          Expanded(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.blue.shade900 : Colors.blue.shade50)
                        .withValues(alpha: 0.5),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _connectionIcon,
                    size: 20,
                    color: const Color(0xFF3B82F6),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        connectionType,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (rssiDbm != null)
                        Text(
                          '$rssiDbm dBm',
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark ? Colors.white54 : Colors.black54,
                          ),
                        )
                      else
                        Text(
                          isMeasuring ? 'Testing...' : 'Live',
                          style: TextStyle(
                            fontSize: 11,
                            color: isMeasuring
                                ? const Color(0xFF3B82F6)
                                : (isDark ? Colors.white38 : Colors.black45),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Latency
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  latencyMs > 0 ? '${latencyMs.toStringAsFixed(0)} ms' : '--',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                ),
                Text(
                  'Latency',
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark ? Colors.white38 : Colors.black45,
                  ),
                ),
              ],
            ),
          ),

          // Speed
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isMeasuring)
                        const Padding(
                          padding: EdgeInsets.only(right: 6),
                          child: SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation(Color(0xFF3B82F6)),
                            ),
                          ),
                        ),
                      Text(
                        currentMbps > 0
                            ? currentMbps.toStringAsFixed(1)
                            : '--',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: _speedColor,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Mbps',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white54 : Colors.black54,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'Speed',
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? Colors.white38 : Colors.black45,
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
}
