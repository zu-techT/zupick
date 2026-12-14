import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/config.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';
import 'auth_screen.dart';
import 'shell_screen.dart';

class LanguageScreen extends StatefulWidget {
  final bool fromSplash;
  const LanguageScreen({super.key, this.fromSplash = false});

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  String selected = 'en';

  @override
  void initState() {
    super.initState();
    selected = AppState.instance.language;
  }

  Future<void> _continue() async {
    await AppState.instance.setLanguage(selected);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('zp_language_chosen', true);
    if (!mounted) return;
    final target = Api.instance.loggedIn
        ? const ShellScreen()
        : const AuthScreen();
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => target,
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = L(selected);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ZBackdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const ZLogo(size: 36),
                    const Spacer(),
                    if (!widget.fromSplash) const ZBackButton(),
                  ],
                ),
                const SizedBox(height: 34),
                Text(
                  'Choose Your Language',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  s._pickLanguage,
                  style: const TextStyle(color: Z.muted, fontSize: 13.5),
                ),
                const SizedBox(height: 22),
                Expanded(
                  child: ListView.separated(
                    itemCount: languages.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final lang = languages[i];
                      final active = selected == lang.code;
                      return GestureDetector(
                        onTap: () => setState(() => selected = lang.code),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 15,
                          ),
                          decoration: BoxDecoration(
                            color: active
                                ? Z.green.withOpacity(0.12)
                                : Colors.white.withOpacity(0.04),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: active
                                  ? Z.green.withOpacity(0.65)
                                  : Colors.white.withOpacity(0.08),
                              width: active ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: active
                                      ? Z.green
                                      : Colors.white.withOpacity(0.06),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  lang.code.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    color: active
                                        ? const Color(0xFF04200F)
                                        : Z.muted,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      lang.native,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      lang.english,
                                      style: const TextStyle(
                                        color: Z.muted,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                active
                                    ? Icons.check_circle_rounded
                                    : Icons.circle_outlined,
                                color: active
                                    ? Z.green
                                    : Colors.white.withOpacity(0.18),
                                size: 22,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                ZButton(
                  label: s.continueText,
                  block: true,
                  onPressed: _continue,
                ),
                const SizedBox(height: 10),
                const Center(
                  child: Text(
                    'You can change this later in Settings',
                    style: TextStyle(color: Z.muted, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

extension on L {
  String get _pickLanguage => switch (code) {
    'hi' => 'अपनी पसंदीदा भाषा चुनें',
    'mr' => 'तुमची आवडती भाषा निवडा',
    'kn' => 'ನಿಮ್ಮ ಇಷ್ಟದ ಭಾಷೆಯನ್ನು ಆಯ್ಕೆಮಾಡಿ',
    'te' => 'మీకు నచ్చిన భాషను ఎంచుకోండి',
    _ => 'Select your preferred language',
  };
}
