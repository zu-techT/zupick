import 'package:flutter/material.dart';

class Z {
  static const bg = Color(0xFF050D09);
  static const bg2 = Color(0xFF081711);
  static const surface = Color(0xFF0E1F17);
  static const surface2 = Color(0xFF14291F);
  static const green = Color(0xFF19E07A);
  static const lime = Color(0xFFB8FF5C);
  static const gold = Color(0xFFF5C451);
  static const text = Color(0xFFF2F7F3);
  static const muted = Color(0xFF93AB9E);
  static const danger = Color(0xFFFF6B6B);

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [lime, green, Color(0xFF0FC46A)],
  );

  static const goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFE29A), gold],
  );

  static const scaffoldGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF081711), bg],
  );

  static ThemeData theme() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: green,
        brightness: Brightness.dark,
        primary: green,
        secondary: gold,
        surface: surface,
        error: danger,
      ),
      scaffoldBackgroundColor: bg,
      splashFactory: InkSparkle.splashFactory,
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: text,
        displayColor: text,
        fontFamily: 'Roboto',
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        foregroundColor: text,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: surface2,
        contentTextStyle: const TextStyle(color: text, fontSize: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: const DividerThemeData(color: Color(0x1AFFFFFF), space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF0A1913),
        hintStyle: const TextStyle(color: Color(0xFF6E8679), fontSize: 14),
        labelStyle: const TextStyle(color: muted, fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0x1FFFFFFF)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0x1FFFFFFF)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: green, width: 1.4),
        ),
      ),
    );
  }
}

class Fmt {
  static String money(num? value) {
    final n = (value ?? 0).round();
    final s = n.toString();
    if (s.length <= 3) return '₹$s';
    final last3 = s.substring(s.length - 3);
    var head = s.substring(0, s.length - 3);
    final buf = <String>[];
    while (head.length > 2) {
      buf.insert(0, head.substring(head.length - 2));
      head = head.substring(0, head.length - 2);
    }
    if (head.isNotEmpty) buf.insert(0, head);
    return '₹${buf.join(',')},$last3';
  }

  static String date(DateTime? d, {bool time = false}) {
    if (d == null) return '—';
    final local = d.toLocal();
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final base = '${local.day.toString().padLeft(2, '0')} ${months[local.month - 1]} ${local.year}';
    if (!time) return base;
    final h = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final ap = local.hour >= 12 ? 'PM' : 'AM';
    return '$base · $h:${local.minute.toString().padLeft(2, '0')} $ap';
  }

  static String left(int ms) {
    if (ms <= 0) return 'Expired';
    final total = ms ~/ 1000;
    final d = total ~/ 86400;
    final h = (total % 86400) ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    if (d > 0) return '${d}d ${h}h left';
    if (h > 0) return '${h}h ${m}m left';
    return '${m}m ${s}s left';
  }
}

class PlatformStyle {
  final String id;
  final String name;
  final String short;
  final Color color;
  final String tagline;
  const PlatformStyle(this.id, this.name, this.short, this.color, this.tagline);

  static const rapido = PlatformStyle('rapido', 'Rapido', 'R', Color(0xFFFFCC00), 'Bike taxi & auto');
  static const uber = PlatformStyle('uber', 'Uber', 'U', Color(0xFF7FB5FF), 'Cabs & moto');
  static const porter = PlatformStyle('porter', 'Porter', 'P', Color(0xFFFF7A45), 'Goods & parcels');
  static const all = [rapido, uber, porter];

  static PlatformStyle byId(String id) => all.firstWhere((p) => p.id == id, orElse: () => rapido);
}
