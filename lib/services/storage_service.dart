import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_settings.dart';
import '../models/scan_session.dart';

class StorageService {
  static const String _keySettings = 'network_app_settings';
  static const String _keyLastScan = 'network_last_scan';
  static const String _keyScanHistory = 'network_scan_history';

  final SharedPreferences _prefs;

  StorageService(this._prefs);

  static Future<StorageService> init() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  // --- Settings ---
  AppSettings loadSettings() {
    final raw = _prefs.getString(_keySettings);
    if (raw == null) return const AppSettings();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return AppSettings.fromJson(map);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    await _prefs.setString(_keySettings, jsonEncode(settings.toJson()));
  }

  // --- Last Scan Session ---
  ScanSession? loadLastScan() {
    final raw = _prefs.getString(_keyLastScan);
    if (raw == null) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return ScanSession.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveLastScan(ScanSession session) async {
    final jsonStr = jsonEncode(session.toJson());
    await _prefs.setString(_keyLastScan, jsonStr);

    // Also append to history (max 20 scans)
    final history = loadScanHistory();
    history.removeWhere((s) => s.id == session.id);
    history.insert(0, session);
    if (history.length > 20) {
      history.removeRange(20, history.length);
    }
    final historyList = history.map((s) => s.toJson()).toList();
    await _prefs.setString(_keyScanHistory, jsonEncode(historyList));
  }

  List<ScanSession> loadScanHistory() {
    final raw = _prefs.getString(_keyScanHistory);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((item) => ScanSession.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> clearHistory() async {
    await _prefs.remove(_keyLastScan);
    await _prefs.remove(_keyScanHistory);
  }
}
