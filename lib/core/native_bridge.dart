import 'dart:convert';

import 'package:flutter/services.dart';

import 'auto_settings.dart';

class NativeBridge {
  static const _ch = MethodChannel('com.zu.pick/accessibility');

  static Future<bool> isServiceEnabled() async {
    try {
      return await _ch.invokeMethod<bool>('isServiceEnabled') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openAccessibilitySettings() async {
    try {
      await _ch.invokeMethod('openAccessibilitySettings');
    } catch (_) {}
  }

  static Future<void> openBatterySettings() async {
    try {
      await _ch.invokeMethod('openBatterySettings');
    } catch (_) {}
  }

  static Future<void> openAppSettings() async {
    try {
      await _ch.invokeMethod('openAppSettings');
    } catch (_) {}
  }

  /// Push the effective config to the accessibility service. A platform is only
  /// armed when its pass is active, its toggle is on and the master switch is on.
  static Future<void> pushConfig(
    AutoSettings settings, {
    required bool masterAllowed,
    required bool Function(String platform) hasPass,
  }) async {
    final master = settings.master && masterAllowed;
    final platforms = <String, dynamic>{};
    for (final id in ['rapido', 'uber', 'porter']) {
      final p = settings.forPlatform(id);
      platforms[id] = {
        'enabled': master && p.enabled && hasPass(id),
        'min_fare': p.minFare,
        'max_fare': p.maxFare,
        'max_pickup_km': p.pickupFilter ? p.maxPickup : 0.0,
        'auto_reject': p.autoReject,
        'include': p.include,
        'exclude': p.exclude,
      };
    }
    try {
      await _ch.invokeMethod('updateConfig', {
        'config_json': jsonEncode({'master': master, 'platforms': platforms}),
      });
    } catch (_) {
      // Running on a platform without the native channel (web/tests).
    }
  }

  static Future<List<String>> logs() async {
    try {
      final result = await _ch.invokeMethod<List<dynamic>>('getLogs');
      return (result ?? []).map((e) => '$e').toList();
    } catch (_) {
      return [];
    }
  }

  /// Accepted-ride events captured by the service, waiting to be synced.
  static Future<List<Map<String, dynamic>>> pendingHistory() async {
    try {
      final result = await _ch.invokeMethod<List<dynamic>>(
        'getAcceptedHistory',
      );
      return (result ?? [])
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> clearPendingHistory() async {
    try {
      await _ch.invokeMethod('clearAcceptedHistory');
    } catch (_) {}
  }

  static Future<void> clearLogs() async {
    try {
      await _ch.invokeMethod('clearLogs');
    } catch (_) {}
  }
}
