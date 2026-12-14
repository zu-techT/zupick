import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class PlatformSettings {
  bool enabled;
  double minFare;
  double maxFare;
  double maxPickup;
  bool pickupFilter;
  bool autoReject;
  String include;
  String exclude;

  PlatformSettings({
    this.enabled = true,
    this.minFare = 0,
    this.maxFare = 0,
    this.maxPickup = 2,
    this.pickupFilter = true,
    this.autoReject = true,
    this.include = '',
    this.exclude = '',
  });

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'minFare': minFare,
    'maxFare': maxFare,
    'maxPickup': maxPickup,
    'pickupFilter': pickupFilter,
    'autoReject': autoReject,
    'include': include,
    'exclude': exclude,
  };

  factory PlatformSettings.fromJson(Map<String, dynamic> j) => PlatformSettings(
    enabled: j['enabled'] != false,
    minFare: (j['minFare'] as num?)?.toDouble() ?? 0,
    maxFare: (j['maxFare'] as num?)?.toDouble() ?? 0,
    maxPickup: (j['maxPickup'] as num?)?.toDouble() ?? 2,
    pickupFilter: j['pickupFilter'] != false,
    autoReject: j['autoReject'] != false,
    include: j['include'] as String? ?? '',
    exclude: j['exclude'] as String? ?? '',
  );
}

class AutoSettings {
  bool master;
  Map<String, PlatformSettings> platforms;

  AutoSettings({this.master = false, Map<String, PlatformSettings>? platforms})
    : platforms =
          platforms ??
          {
            'rapido': PlatformSettings(),
            'uber': PlatformSettings(),
            'porter': PlatformSettings(enabled: false),
          };

  PlatformSettings forPlatform(String id) =>
      platforms.putIfAbsent(id, () => PlatformSettings());

  Map<String, dynamic> toJson() => {
    'master': master,
    'platforms': platforms.map((k, v) => MapEntry(k, v.toJson())),
  };

  factory AutoSettings.fromJson(Map<String, dynamic> j) {
    final map = <String, PlatformSettings>{};
    final raw = (j['platforms'] as Map?)?.cast<String, dynamic>() ?? {};
    raw.forEach((k, v) {
      if (v is Map)
        map[k] = PlatformSettings.fromJson(v.cast<String, dynamic>());
    });
    return AutoSettings(master: j['master'] == true, platforms: map);
  }

  static const _key = 'zp_auto_settings';

  static Future<AutoSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return AutoSettings();
    try {
      return AutoSettings.fromJson(
        (jsonDecode(raw) as Map).cast<String, dynamic>(),
      );
    } catch (_) {
      return AutoSettings();
    }
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(toJson()));
  }
}
