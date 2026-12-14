import 'dart:math' as math;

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
          Positioned(
            top: -140,
            left: -100,
            child: _Glow(color: Z.green.withOpacity(0.16), size: 320),
          ),
          Positioned(
            top: 120,
            right: -140,
            child: _Glow(color: Z.gold.withOpacity(0.09), size: 300),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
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

class ZLogo extends StatelessWidget {
  final double size;
  final bool wordmark;
  const ZLogo({super.key, this.size = 40, this.wordmark = true});

  @override
  Widget build(BuildContext context) {
    final mark = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: Z.brandGradient,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: [
          BoxShadow(
            color: Z.green.withOpacity(0.35),
            blurRadius: size * 0.6,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Icon(
        Icons.bolt_rounded,
        color: const Color(0xFF04200F),
        size: size * 0.62,
      ),
    );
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
            letterSpacing: -0.4,
            color: Z.text,
          ),
        ),
      ],
    );
  }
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
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient:
            gradient ??
            LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withOpacity(0.065),
                Colors.white.withOpacity(0.02),
              ],
            ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: borderColor ?? Colors.white.withOpacity(0.09),
        ),
      ),
      child: child,
    );
    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: content,
    );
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
      ZButtonKind.primary || ZButtonKind.gold => const Color(0xFF04200F),
      ZButtonKind.ghost => Z.text,
      ZButtonKind.danger => const Color(0xFFFFDADA),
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
          borderRadius: BorderRadius.circular(999),
          border: kind == ZButtonKind.ghost
              ? Border.all(color: Colors.white.withOpacity(0.16))
              : kind == ZButtonKind.danger
              ? Border.all(color: Z.danger.withOpacity(0.35))
              : null,
          boxShadow: gradient != null
              ? [
                  BoxShadow(
                    color: Z.green.withOpacity(0.25),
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
            borderRadius: BorderRadius.circular(999),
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: outlined ? Colors.transparent : color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(outlined ? 0.4 : 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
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
              Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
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
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: platform.color,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: [
          BoxShadow(
            color: platform.color.withOpacity(0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        platform.short,
        style: TextStyle(
          color: const Color(0xFF07110C),
          fontWeight: FontWeight.w900,
          fontSize: size * 0.36,
        ),
      ),
    );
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
          final glow = widget.active ? (0.45 + _c.value * 0.35) : 0.0;
          return Container(
            width: 168,
            height: 168,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: widget.active
                  ? const RadialGradient(
                      colors: [Color(0xFF36FFA2), Color(0xFF0DA65C)],
                      center: Alignment(-0.3, -0.4),
                    )
                  : RadialGradient(
                      colors: [
                        Colors.white.withOpacity(0.08),
                        Colors.white.withOpacity(0.02),
                      ],
                    ),
              boxShadow: widget.active
                  ? [
                      BoxShadow(
                        color: Z.green.withOpacity(glow),
                        blurRadius: 46,
                        spreadRadius: 6,
                      ),
                    ]
                  : [],
              border: Border.all(
                color: widget.active
                    ? Colors.white.withOpacity(0.25)
                    : Colors.white.withOpacity(0.1),
                width: 1.2,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  widget.active
                      ? Icons.power_settings_new_rounded
                      : Icons.power_settings_new_rounded,
                  size: 38,
                  color: widget.active ? const Color(0xFF04200F) : Z.muted,
                ),
                const SizedBox(height: 8),
                Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: widget.active ? const Color(0xFF04200F) : Z.muted,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                    letterSpacing: 0.8,
                    height: 1.15,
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
                color: Colors.black.withOpacity(0.28),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: Colors.white.withOpacity(0.07)),
              ),
              child: Column(
                children: [
                  Text(
                    cells[i][0].toString().padLeft(2, '0'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: color,
                      height: 1,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    cells[i][1] as String,
                    style: const TextStyle(
                      fontSize: 8,
                      color: Z.muted,
                      letterSpacing: 1,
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
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(icon, color: Z.muted, size: 30),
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
