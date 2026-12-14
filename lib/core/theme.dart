import 'package:flutter/material.dart';

/// Orbit design language: near-black surfaces, cyan + indigo signal colours,
/// and quiet technical details instead of heavy gradients.
class Z {
  static const bg = Color(0xFF060708);
  static const bg2 = Color(0xFF0A0D12);
  static const surface = Color(0xFF0F1117);
  static const surface2 = Color(0xFF161A22);
  static const panel = Color(0xFF11141B);

  // Semantic accents (names kept for the rest of the app).
  static const green = Color(0xFF67E8F9); // primary signal
  static const lime = Color(0xFFA5F3FC); // bright signal
  static const gold = Color(0xFFA78BFA); // premium / pass accent
  static const cyan = Color(0xFF67E8F9);
  static const indigo = Color(0xFF818CF8);
  static const text = Color(0xFFF4F6FB);
  static const muted = Color(0xFF8790A4);
  static const danger = Color(0xFFFB7185);
  static const ink = Color(0xFF08101A);

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF9BF6FF), cyan, indigo],
  );

  static const goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFC4B5FD), gold],
  );

  static const scaffoldGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF0A0D13), bg],
  );

  static const panelGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0x0AFFFFFF), Color(0x03FFFFFF)],
  );

  static ThemeData theme() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: cyan,
        brightness: Brightness.dark,
        primary: cyan,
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
      dividerTheme: const DividerThemeData(color: Color(0x14FFFFFF), space: 1),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        modalBackgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: DialogTheme(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: cyan,
        linearTrackColor: Color(0x14FFFFFF),
        circularTrackColor: Color(0x14FFFFFF),
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? cyan.withOpacity(0.34)
              : const Color(0xFF262B36),
        ),
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? cyan
              : const Color(0xFF7C8698),
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? cyan.withOpacity(0.35)
              : Colors.white.withOpacity(0.08),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF0B0E14),
        hintStyle: const TextStyle(color: Color(0xFF5E677B), fontSize: 14),
        labelStyle: const TextStyle(color: muted, fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0x14FFFFFF)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0x14FFFFFF)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: cyan, width: 1.4),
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
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final base =
        '${local.day.toString().padLeft(2, '0')} ${months[local.month - 1]} ${local.year}';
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

  static const rapido = PlatformStyle(
    'rapido',
    'Rapido',
    'R',
    Color(0xFFF9C935),
    'Bike taxi & auto',
  );
  static const uber = PlatformStyle(
    'uber',
    'Uber',
    'U',
    Color(0xFF7FB5FF),
    'Cabs & moto',
  );
  static const porter = PlatformStyle(
    'porter',
    'Porter',
    'P',
    Color(0xFFFF7A45),
    'Goods & parcels',
  );
  static const all = [rapido, uber, porter];

  static PlatformStyle byId(String id) =>
      all.firstWhere((p) => p.id == id, orElse: () => rapido);
}
