import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/config.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';
import 'shell_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _register = false;
  bool _loading = false;
  bool _showPass = false;
  String? _error;

  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _referral = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    _referral.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    final phone = _phone.text.trim();
    final password = _password.text;
    if (_register && _name.text.trim().length < 2) {
      return setState(() => _error = 'Please enter your full name.');
    }
    if (phone.length != 10) {
      return setState(() => _error = 'Enter a valid 10 digit mobile number.');
    }
    if (password.length < 6) {
      return setState(() => _error = 'Password must be at least 6 characters.');
    }
    setState(() => _loading = true);
    try {
      final account = _register
          ? await Api.instance.register(
              name: _name.text.trim(),
              phone: phone,
              password: password,
              email: _email.text.trim(),
              referralCode: _referral.text.trim().toUpperCase(),
              language: AppState.instance.language,
            )
          : await Api.instance.login(phone, password);
      AppState.instance.setAccount(account);
      await AppState.instance.reloadConfig();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const ShellScreen(),
          transitionsBuilder: (_, anim, __, child) =>
              FadeTransition(opacity: anim, child: child),
        ),
      );
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showForgot() {
    final phoneCtrl = TextEditingController(text: _phone.text.trim());
    final otpCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    var otpSent = false;
    var busy = false;
    String? info;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Z.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> sendOtp() async {
            if (phoneCtrl.text.trim().length != 10) {
              setSheet(() => info = 'Enter a valid mobile number');
              return;
            }
            setSheet(() => busy = true);
            try {
              final data = await Api.instance.forgot(phoneCtrl.text.trim());
              setSheet(() {
                otpSent = true;
                info = data['devCode'] != null
                    ? 'Demo OTP: ${data['devCode']} (auto-filled)'
                    : 'OTP sent to your mobile';
                if (data['devCode'] != null)
                  otpCtrl.text = '${data['devCode']}';
              });
            } on ApiException catch (e) {
              setSheet(() => info = e.message);
            } finally {
              setSheet(() => busy = false);
            }
          }

          Future<void> reset() async {
            if (passCtrl.text.length < 6) {
              setSheet(() => info = 'Password must be at least 6 characters');
              return;
            }
            setSheet(() => busy = true);
            try {
              await Api.instance.resetPassword(
                phoneCtrl.text.trim(),
                otpCtrl.text.trim(),
                passCtrl.text,
              );
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              showToast(context, 'Password updated. Please login.');
            } on ApiException catch (e) {
              setSheet(() => info = e.message);
            } finally {
              setSheet(() => busy = false);
            }
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              22,
              18,
              22,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Reset password',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  decoration: const InputDecoration(
                    labelText: 'Registered mobile',
                    counterText: '',
                  ),
                ),
                if (!otpSent) ...[
                  const SizedBox(height: 12),
                  ZButton(
                    label: 'Send OTP',
                    block: true,
                    loading: busy,
                    onPressed: sendOtp,
                  ),
                ] else ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: otpCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'OTP'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'New password',
                    ),
                  ),
                  const SizedBox(height: 12),
                  ZButton(
                    label: 'Update password',
                    block: true,
                    loading: busy,
                    onPressed: reset,
                  ),
                ],
                if (info != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    info!,
                    style: const TextStyle(color: Z.muted, fontSize: 12),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppState.instance.strings;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ZBackdrop(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const ZLogo(size: 34),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: Z.cyan.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Z.cyan.withOpacity(0.28)),
                      ),
                      child: const Text(
                        'ORBIT',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 6.5,
                          letterSpacing: 1.6,
                          color: Z.cyan,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const _LangPicker()),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.1),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.language_rounded,
                              size: 13,
                              color: Z.muted,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              languages
                                  .firstWhere(
                                    (l) => l.code == s.code,
                                    orElse: () => languages.first,
                                  )
                                  .native,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Z.text,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 36),
                Text(
                  _register ? 'Create your account' : 'Welcome back, Captain',
                  style: const TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.7,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _register
                      ? 'Sign up once. Your pass and settings stay linked to this number.'
                      : 'Login to activate your pass and start auto-accepting rides.',
                  style: const TextStyle(
                    color: Z.muted,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.25),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withOpacity(0.08)),
                  ),
                  child: Row(
                    children: [
                      _tab(
                        'Login',
                        !_register,
                        () => setState(() => _register = false),
                      ),
                      _tab(
                        'Create account',
                        _register,
                        () => setState(() => _register = true),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                if (_register) ...[
                  _input(_name, s.fullName, Icons.person_outline_rounded),
                  const SizedBox(height: 12),
                ],
                _input(
                  _phone,
                  s.mobile,
                  Icons.phone_android_rounded,
                  keyboard: TextInputType.phone,
                  maxLength: 10,
                ),
                const SizedBox(height: 12),
                if (_register) ...[
                  _input(
                    _email,
                    s.emailOptional,
                    Icons.mail_outline_rounded,
                    keyboard: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: _password,
                  obscureText: !_showPass,
                  decoration: InputDecoration(
                    labelText: s.password,
                    prefixIcon: const Icon(
                      Icons.lock_outline_rounded,
                      size: 19,
                      color: Z.muted,
                    ),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _showPass = !_showPass),
                      icon: Icon(
                        _showPass
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 19,
                        color: Z.muted,
                      ),
                    ),
                  ),
                ),
                if (_register) ...[
                  const SizedBox(height: 12),
                  _input(
                    _referral,
                    s.referralOptional,
                    Icons.card_giftcard_rounded,
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: Z.danger.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Z.danger.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          color: Z.danger,
                          size: 17,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              color: Color(0xFFFFB3B3),
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                ZButton(
                  label: _register ? 'Create account' : 'Login',
                  block: true,
                  loading: _loading,
                  onPressed: _submit,
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'By continuing you accept our Terms.',
                      style: TextStyle(color: Z.muted, fontSize: 10.5),
                    ),
                    if (!_register)
                      GestureDetector(
                        onTap: _showForgot,
                        child: const Text(
                          'Forgot password?',
                          style: TextStyle(
                            color: Z.green,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 26),
                Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.shield_rounded,
                        size: 13,
                        color: Z.green.withOpacity(0.7),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'Secure login · Your data stays private',
                        style: TextStyle(color: Z.muted, fontSize: 10.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(String label, bool active, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? Z.green : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: active ? Z.ink : Z.muted,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _input(
    TextEditingController controller,
    String label,
    IconData icon, {
    TextInputType? keyboard,
    int? maxLength,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      maxLength: maxLength,
      decoration: InputDecoration(
        labelText: label,
        counterText: '',
        prefixIcon: Icon(icon, size: 19, color: Z.muted),
      ),
    );
  }
}

class _LangPicker extends StatelessWidget {
  const _LangPicker();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Z.bg,
      appBar: AppBar(
        title: const Text(
          'Language',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          for (final l in languages)
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              title: Text(l.native),
              subtitle: Text(l.english, style: const TextStyle(fontSize: 11.5)),
              trailing: AppState.instance.language == l.code
                  ? const Icon(Icons.check_circle_rounded, color: Z.green)
                  : null,
              onTap: () async {
                await AppState.instance.setLanguage(l.code);
                if (context.mounted) Navigator.pop(context);
              },
            ),
        ],
      ),
    );
  }
}
