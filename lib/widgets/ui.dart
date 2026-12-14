import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/theme.dart';

class ZBackdrop extends StatelessWidget {
  final Widget child;
  const ZBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: Z.scaffoldGradient),
      child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(child: CustomPaint(painter: _GridPainter())),
          ),
          Positioned(
            top: -160,
            left: -120,
            child: _Glow(color: Z.cyan.withOpacity(0.10), size: 360),
          ),
          Positioned(
            top: 180,
            right: -150,
            child: _Glow(color: Z.indigo.withOpacity(0.10), size: 340),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  const _GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const step = 22.0;
    final paint = Paint()..color = Colors.white.withOpacity(0.035);
    final center = Offset(size.width / 2, size.height * 0.16);
    final maxD = size.height * 0.62;
    for (var y = 8.0; y < size.height; y += step) {
      for (var x = 8.0; x < size.width; x += step) {
        final d = (Offset(x, y) - center).distance;
        final fade = (1 - d / maxD).clamp(0.0, 1.0);
        if (fade <= 0) continue;
        paint.color = Colors.white.withOpacity(0.045 * fade);
        canvas.drawCircle(Offset(x, y), 0.9, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Glow extends StatelessWidget {
  final Color color;
  final double size;
  const _Glow({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withOpacity(0)]),
      ),
    );
  }
}

/// Orbit Z mark: a rounded dark tile, a cyan→indigo orbit and a signal dot.
class ZMark extends StatelessWidget {
  final double size;
  const ZMark({super.key, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: const CustomPaint(painter: _OrbitZPainter()),
    );
  }
}

class ZLogo extends StatelessWidget {
  final double size;
  final bool wordmark;
  const ZLogo({super.key, this.size = 40, this.wordmark = true});

  @override
  Widget build(BuildContext context) {
    final mark = ZMark(size: size);
    if (!wordmark) return mark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(width: 10),
        const Text(
          'zupick',
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: Z.text,
          ),
        ),
      ],
    );
  }
}

class _OrbitZPainter extends CustomPainter {
  const _OrbitZPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 96;
    final rect = Offset.zero & size;
    final tile = RRect.fromRectAndRadius(rect, Radius.circular(28 * s));
    canvas.save();
    canvas.clipRRect(tile);

    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1B2635), Color(0xFF070A10)],
        ).createShader(rect),
    );

    final center = Offset(48 * s, 48 * s);
    final orbit = Rect.fromCircle(center: center, radius: 31.5 * s);
    final orbitShader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Z.cyan.withOpacity(0.30), Z.indigo.withOpacity(0.30)],
    ).createShader(rect);

    canvas.drawCircle(
      center,
      31.5 * s,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * s
        ..shader = orbitShader,
    );

    canvas.drawArc(
      orbit,
      -58 * math.pi / 180,
      (64 / 198) * 2 * math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6 * s
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Z.cyan, Z.indigo],
        ).createShader(rect),
    );

    final z = Path()
      ..moveTo(34 * s, 34 * s)
      ..lineTo(62 * s, 34 * s)
      ..lineTo(34 * s, 62 * s)
      ..lineTo(62 * s, 62 * s);
    canvas.drawPath(
      z,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7 * s
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFF5F8FC),
    );

    canvas.drawCircle(
      Offset(64.7 * s, 21.3 * s),
      4 * s,
      Paint()..color = Z.cyan,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? borderColor;
  final Gradient? gradient;
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.borderColor,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: gradient ?? Z.panelGradient,
        borderRadius: radius,
        border: Border.all(
          color: borderColor ?? Colors.white.withOpacity(0.08),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.22),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: child,
    );
    if (onTap == null) return content;
    return InkWell(onTap: onTap, borderRadius: radius, child: content);
  }
}

enum ZButtonKind { primary, ghost, gold, danger }

class ZButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final bool small;
  final bool block;
  final ZButtonKind kind;

  const ZButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.loading = false,
    this.small = false,
    this.block = false,
    this.kind = ZButtonKind.primary,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = switch (kind) {
      ZButtonKind.primary || ZButtonKind.gold => Z.ink,
      ZButtonKind.ghost => Z.text,
      ZButtonKind.danger => const Color(0xFFFFE4E8),
    };
    final gradient = switch (kind) {
      ZButtonKind.primary => Z.brandGradient,
      ZButtonKind.gold => Z.goldGradient,
      _ => null,
    };
    final bg = switch (kind) {
      ZButtonKind.ghost => Colors.white.withOpacity(0.06),
      ZButtonKind.danger => Z.danger.withOpacity(0.14),
      _ => null,
    };
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: textColor),
          )
        else if (icon != null)
          Icon(icon, size: small ? 16 : 18, color: textColor),
        if (loading || icon != null) const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.w700,
            fontSize: small ? 13 : 15,
          ),
        ),
      ],
    );
    return Opacity(
      opacity: onPressed == null && !loading ? 0.45 : 1,
      child: Container(
        width: block ? double.infinity : null,
        decoration: BoxDecoration(
          gradient: gradient,
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: kind == ZButtonKind.ghost
              ? Border.all(color: Colors.white.withOpacity(0.14))
              : kind == ZButtonKind.danger
              ? Border.all(color: Z.danger.withOpacity(0.35))
              : null,
          boxShadow: gradient != null
              ? [
                  BoxShadow(
                    color: (kind == ZButtonKind.gold ? Z.gold : Z.cyan)
                        .withOpacity(0.24),
                    blurRadius: 26,
                    offset: const Offset(0, 12),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: (onPressed == null || loading) ? null : onPressed,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: small ? 16 : 22,
                vertical: small ? 10 : 14,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class ZPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  final bool outlined;
  const ZPill({
    super.key,
    required this.label,
    this.color = Z.green,
    this.icon,
    this.outlined = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: outlined ? Colors.transparent : color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(outlined ? 0.35 : 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label.toUpperCase(),
            style: TextStyle(
              color: color,
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
            ),
          ),
        ],
      ),
    );
  }
}

class SectionHeading extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? action;
  const SectionHeading({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 3,
                    height: 13,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: Z.cyan,
                      borderRadius: BorderRadius.circular(2),
                      boxShadow: [
                        BoxShadow(
                          color: Z.cyan.withOpacity(0.5),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                ],
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle!,
                  style: const TextStyle(color: Z.muted, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
        if (action != null) action!,
      ],
    );
  }
}

class PlatformBadge extends StatelessWidget {
  final PlatformStyle platform;
  final double size;
  const PlatformBadge(this.platform, {super.key, this.size = 42});

  @override
  Widget build(BuildContext context) {
    final brand = _Brand.of(platform.id);
    final compact = size < 34;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: brand.bg,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: brand.border
            ? Border.all(color: Colors.white.withOpacity(0.16))
            : null,
        boxShadow: [
          BoxShadow(
            color: brand.bg.withOpacity(0.22),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        compact ? platform.short : brand.label,
        maxLines: 1,
        style: TextStyle(
          color: brand.fg,
          fontWeight: FontWeight.w800,
          fontSize: compact ? size * 0.4 : size * brand.scale,
          letterSpacing: brand.tracking,
          height: 1,
        ),
      ),
    );
  }
}

class _Brand {
  final Color bg;
  final Color fg;
  final String label;
  final double scale;
  final double tracking;
  final bool border;
  const _Brand(
    this.bg,
    this.fg,
    this.label,
    this.scale,
    this.tracking, {
    this.border = false,
  });

  static _Brand of(String id) {
    switch (id) {
      case 'uber':
        return const _Brand(
          Color(0xFF000000),
          Colors.white,
          'Uber',
          0.25,
          -0.2,
          border: true,
        );
      case 'porter':
        return const _Brand(
          Color(0xFF123E8C),
          Colors.white,
          'porter',
          0.195,
          -0.2,
        );
      case 'rapido':
      default:
        return const _Brand(
          Color(0xFFF9C935),
          Color(0xFF0B0B08),
          'rapido',
          0.205,
          -0.35,
        );
    }
  }
}

class GlowRing extends StatefulWidget {
  final bool active;
  final String label;
  final VoidCallback? onTap;
  const GlowRing({
    super.key,
    required this.active,
    required this.label,
    this.onTap,
  });

  @override
  State<GlowRing> createState() => _GlowRingState();
}

class _GlowRingState extends State<GlowRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          final glow = widget.active ? (0.28 + t * 0.26) : 0.0;
          return SizedBox(
            width: 224,
            height: 224,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(224, 224),
                  painter: _OrbitGaugePainter(t: t, active: widget.active),
                ),
                Container(
                  width: 136,
                  height: 136,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      center: const Alignment(-0.3, -0.4),
                      colors: widget.active
                          ? const [Color(0xFF14313D), Color(0xFF071016)]
                          : [
                              Colors.white.withOpacity(0.07),
                              Colors.white.withOpacity(0.015),
                            ],
                    ),
                    border: Border.all(
                      color: widget.active
                          ? Z.cyan.withOpacity(0.42)
                          : Colors.white.withOpacity(0.10),
                      width: 1.1,
                    ),
                    boxShadow: widget.active
                        ? [
                            BoxShadow(
                              color: Z.cyan.withOpacity(glow),
                              blurRadius: 54,
                              spreadRadius: 4,
                            ),
                          ]
                        : [],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.power_settings_new_rounded,
                        size: 32,
                        color: widget.active ? Z.cyan : Z.muted,
                      ),
                      const SizedBox(height: 7),
                      Text(
                        widget.label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: widget.active ? Z.text : Z.muted,
                          fontWeight: FontWeight.w800,
                          fontSize: 10.5,
                          letterSpacing: 1.1,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _OrbitGaugePainter extends CustomPainter {
  final double t;
  final bool active;
  const _OrbitGaugePainter({required this.t, required this.active});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 8;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withOpacity(0.07),
    );

    final dotPaint = Paint()..color = Colors.white.withOpacity(0.10);
    for (var i = 0; i < 36; i++) {
      final a = i * math.pi / 18;
      canvas.drawCircle(
        center + Offset(math.cos(a), math.sin(a)) * (radius - 13),
        0.8,
        dotPaint,
      );
    }

    const gap = 16 * math.pi / 180;
    const seg = 74 * math.pi / 180;
    final start = -math.pi / 2 - seg / 2;
    for (var i = 0; i < PlatformStyle.all.length; i++) {
      canvas.drawArc(
        rect,
        start + i * (seg + gap),
        seg,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..color = PlatformStyle.all[i].color.withOpacity(
            active ? 0.95 : 0.24,
          ),
      );
    }

    if (!active) return;

    final shader = SweepGradient(
      colors: [
        Z.cyan.withOpacity(0),
        Z.cyan,
        Z.indigo,
        Z.indigo.withOpacity(0),
      ],
      stops: const [0, 0.25, 0.55, 1],
    ).createShader(rect);

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(t * 2 * math.pi);
    canvas.translate(-center.dx, -center.dy);
    canvas.drawArc(
      rect.deflate(6),
      0,
      math.pi / 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..shader = shader,
    );
    canvas.restore();

    final headAngle = t * 2 * math.pi + math.pi / 2;
    final head =
        center +
        Offset(math.cos(headAngle), math.sin(headAngle)) * (radius - 6);
    canvas.drawCircle(
      head,
      4,
      Paint()
        ..color = Z.cyan.withOpacity(0.55)
        ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, 5),
    );
    canvas.drawCircle(head, 1.8, Paint()..color = Z.cyan);
  }

  @override
  bool shouldRepaint(covariant _OrbitGaugePainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.active != active;
}

class TimeCells extends StatelessWidget {
  final int msLeft;
  final Color color;
  const TimeCells({super.key, required this.msLeft, this.color = Z.text});

  @override
  Widget build(BuildContext context) {
    final total = math.max(0, msLeft ~/ 1000);
    final cells = [
      [total ~/ 86400, 'DAYS'],
      [(total % 86400) ~/ 3600, 'HRS'],
      [(total % 3600) ~/ 60, 'MIN'],
      [total % 60, 'SEC'],
    ];
    return Row(
      children: [
        for (var i = 0; i < cells.length; i++) ...[
          if (i > 0) const SizedBox(width: 7),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.30),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withOpacity(0.07)),
              ),
              child: Column(
                children: [
                  Text(
                    cells[i][0].toString().padLeft(2, '0'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: color,
                      height: 1,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    cells[i][1] as String,
                    style: const TextStyle(
                      fontSize: 7.5,
                      color: Z.muted,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

void showToast(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              error
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_outline_rounded,
              color: error ? Z.danger : Z.green,
              size: 18,
            ),
            const SizedBox(width: 9),
            Expanded(child: Text(message)),
          ],
        ),
        duration: const Duration(seconds: 3),
      ),
    );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? sub;
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Z.cyan.withOpacity(0.06),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Z.cyan.withOpacity(0.16)),
            ),
            child: Icon(icon, color: Z.cyan, size: 28),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
          ),
          if (sub != null) ...[
            const SizedBox(height: 5),
            Text(
              sub!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Z.muted,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class ZBackButton extends StatelessWidget {
  final VoidCallback? onTap;
  const ZBackButton({super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap ?? () => Navigator.of(context).maybePop(),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          child: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 16,
            color: Z.text,
          ),
        ),
      ),
    );
  }
}
