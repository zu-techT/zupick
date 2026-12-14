import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';
import 'auth_screen.dart';
import 'language_screen.dart';
import 'shell_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    _scale = CurvedAnimation(parent: _controller, curve: Curves.easeOutBack);
    _boot();
  }

  Future<void> _boot() async {
    final started = DateTime.now();
    await AppState.instance.bootstrap();
    final elapsed = DateTime.now().difference(started).inMilliseconds;
    if (elapsed < 850) {
      await Future.delayed(Duration(milliseconds: 850 - elapsed));
    }
    if (!mounted) return;
    final prefs = await SharedPreferences.getInstance();
    final chosen = prefs.getBool('zp_language_chosen') ?? false;
    final app = AppState.instance;
    if (app.bootError != null && !Api.instance.loggedIn) {
      setState(() => _error = app.bootError);
      return;
    }
    if (!mounted) return;
    final target = !chosen
        ? const LanguageScreen(fromSplash: true)
        : (!Api.instance.loggedIn ? const AuthScreen() : const ShellScreen());
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => target,
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 450),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Z.bg,
      body: ZBackdrop(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ScaleTransition(
                scale: _scale,
                child: Column(
                  children: [
                    const ZLogo(size: 88, wordmark: false),
                    const SizedBox(height: 20),
                    const Text(
                      'zupick',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Z.cyan.withOpacity(0.07),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: Z.cyan.withOpacity(0.22)),
                      ),
                      child: const Text(
                        'AUTO-ACCEPT · ORBIT',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 7.5,
                          letterSpacing: 2.2,
                          color: Z.cyan,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 54),
              if (_error != null) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 36),
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Z.danger,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                ZButton(
                  label: 'Retry',
                  icon: Icons.refresh_rounded,
                  onPressed: () {
                    setState(() => _error = null);
                    _boot();
                  },
                ),
              ] else
                const _Dots(),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dots extends StatefulWidget {
  const _Dots();

  @override
  State<_Dots> createState() => _DotsState();
}

class _DotsState extends State<_Dots> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(3, (i) {
            final t = (_c.value + i * 0.22) % 1;
            final scale = 0.6 + (t < 0.5 ? t : 1 - t) * 0.8;
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: Z.green.withOpacity(0.4 + scale * 0.4),
                shape: BoxShape.circle,
              ),
              transform: Matrix4.identity()..scale(scale),
            );
          }),
        );
      },
    );
  }
}
