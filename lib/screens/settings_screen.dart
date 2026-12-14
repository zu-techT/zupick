import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/auto_settings.dart';
import '../core/config.dart';
import '../core/native_bridge.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';
import 'auth_screen.dart';
import 'help_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  bool serviceEnabled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkService();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkService();
  }

  Future<void> _checkService() async {
    final enabled = await NativeBridge.isServiceEnabled();
    if (mounted && enabled != serviceEnabled)
      setState(() => serviceEnabled = enabled);
  }

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) showToast(context, 'Could not open link', error: true);
    }
  }

  void _editProfile() {
    final app = AppState.instance;
    final nameCtrl = TextEditingController(text: app.account?.user.name ?? '');
    final emailCtrl = TextEditingController(
      text: app.account?.user.email ?? '',
    );
    var saving = false;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Z.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            22,
            16,
            22,
            MediaQuery.of(ctx).viewInsets.bottom + 26,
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
                'Edit profile',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Full name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email (optional)',
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.04),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withOpacity(0.08)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.phone_android_rounded,
                      size: 16,
                      color: Z.muted,
                    ),
                    const SizedBox(width: 9),
                    Text(
                      app.account?.user.phone ?? '',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const Spacer(),
                    const Text(
                      'Mobile cannot be changed',
                      style: TextStyle(color: Z.muted, fontSize: 9.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              ZButton(
                label: 'Save changes',
                block: true,
                loading: saving,
                onPressed: () async {
                  if (nameCtrl.text.trim().length < 2) {
                    showToast(ctx, 'Enter your name', error: true);
                    return;
                  }
                  setSheet(() => saving = true);
                  try {
                    final updated = await app.updateProfile(
                      name: nameCtrl.text.trim(),
                      email: emailCtrl.text.trim(),
                    );
                    app.setAccount(updated);
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (mounted) showToast(context, 'Profile updated');
                  } on ApiException catch (e) {
                    if (mounted) showToast(ctx, e.message, error: true);
                  } finally {
                    setSheet(() => saving = false);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _pickLanguage() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Z.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  'App language',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 10),
              for (final lang in languages)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                  leading: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      lang.code.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        color: Z.muted,
                      ),
                    ),
                  ),
                  title: Text(
                    lang.native,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    lang.english,
                    style: const TextStyle(fontSize: 10.5, color: Z.muted),
                  ),
                  trailing: AppState.instance.language == lang.code
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: Z.green,
                          size: 20,
                        )
                      : null,
                  onTap: () async {
                    await AppState.instance.setLanguage(lang.code);
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Z.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Log out?', style: TextStyle(fontSize: 17)),
        content: const Text(
          'Auto Accept will stop until you log in again. Your pass stays active.',
          style: TextStyle(color: Z.muted, fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Z.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Log out', style: TextStyle(color: Z.danger)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await NativeBridge.pushConfig(
      await AutoSettings.load(),
      masterAllowed: false,
      hasPass: (_) => false,
    );
    await AppState.instance.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final account = app.account;
        final config = app.config;
        final name = account?.user.name ?? 'Captain';
        final activePasses = account?.activePasses ?? 0;
        final languageName = languages
            .firstWhere(
              (l) => l.code == app.language,
              orElse: () => languages.first,
            )
            .native;
        final updateAvailable =
            config != null &&
            config.apkUrl.isNotEmpty &&
            config.appVersion.isNotEmpty &&
            config.appVersion != AppConfig.version;

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 150),
            children: [
              const Text(
                'PREFERENCES',
                style: TextStyle(
                  fontSize: 9.5,
                  letterSpacing: 1.6,
                  fontFamily: 'monospace',
                  color: Z.muted,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              const Text(
                'Settings',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 16),
              GlassCard(
                padding: const EdgeInsets.all(15),
                onTap: _editProfile,
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        gradient: Z.brandGradient,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        name.isEmpty ? 'Z' : name[0].toUpperCase(),
                        style: const TextStyle(
                          color: Z.ink,
                          fontWeight: FontWeight.w900,
                          fontSize: 21,
                        ),
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${account?.user.phone ?? ''}  ·  ${account?.user.referralCode ?? ''}',
                            style: const TextStyle(
                              color: Z.muted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        ZPill(
                          label: '$activePasses PASS',
                          color: activePasses > 0 ? Z.green : Z.muted,
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Edit',
                          style: TextStyle(
                            color: Z.green,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (updateAvailable) ...[
                const SizedBox(height: 12),
                GlassCard(
                  padding: const EdgeInsets.all(14),
                  borderColor: Z.gold.withOpacity(0.35),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.system_update_rounded,
                        color: Z.gold,
                        size: 22,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Update available · v${config.appVersion}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              config.whatsNew.isEmpty
                                  ? 'New features and fixes are ready.'
                                  : config.whatsNew,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Z.muted,
                                fontSize: 10.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ZButton(
                        label: 'Update',
                        small: true,
                        kind: ZButtonKind.gold,
                        onPressed: () => _open(config.apkUrl),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              const SectionHeading(
                title: 'Auto accept setup',
                subtitle: 'Permissions needed to tap Accept for you',
              ),
              const SizedBox(height: 10),
              GlassCard(
                padding: const EdgeInsets.all(14),
                borderColor: serviceEnabled
                    ? Z.green.withOpacity(0.3)
                    : Z.gold.withOpacity(0.3),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: (serviceEnabled ? Z.green : Z.gold).withOpacity(
                          0.12,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.accessibility_new_rounded,
                        color: serviceEnabled ? Z.green : Z.gold,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Accessibility service',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            serviceEnabled
                                ? 'ON · zupick can read ride offers'
                                : 'OFF · auto accept cannot work',
                            style: TextStyle(
                              color: serviceEnabled ? Z.green : Z.gold,
                              fontSize: 10.5,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ZButton(
                      label: serviceEnabled ? 'Manage' : 'Enable',
                      small: true,
                      kind: serviceEnabled
                          ? ZButtonKind.ghost
                          : ZButtonKind.primary,
                      onPressed: () async {
                        await NativeBridge.openAccessibilitySettings();
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              _tile(
                Icons.battery_saver_rounded,
                'Battery optimisation',
                'Keep the service alive in the background',
                onTap: () => NativeBridge.openBatterySettings(),
              ),
              _tile(
                Icons.app_settings_alt_rounded,
                'App notification settings',
                'Allow zupick to stay active',
                onTap: () => NativeBridge.openAppSettings(),
              ),
              const SizedBox(height: 20),
              const SectionHeading(title: 'Preferences'),
              const SizedBox(height: 8),
              _tile(
                Icons.translate_rounded,
                'Language',
                languageName,
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: Z.muted,
                  size: 18,
                ),
                onTap: _pickLanguage,
              ),
              _tile(
                Icons.support_agent_rounded,
                'Smart Help',
                'Chat with the zupick assistant',
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: Z.muted,
                  size: 18,
                ),
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const HelpScreen())),
              ),
              const SizedBox(height: 20),
              const SectionHeading(title: 'Support & legal'),
              const SizedBox(height: 8),
              _tile(
                Icons.telegram_rounded,
                'Telegram channel',
                'Updates, tips and community',
                onTap: () => _open(
                  config?.supportTelegram ?? AppConfig.telegramFallback,
                ),
              ),
              _tile(
                Icons.mail_outline_rounded,
                'Email support',
                config?.supportEmail ?? 'support@zupick.app',
                onTap: () => _open(
                  'mailto:${config?.supportEmail ?? 'support@zupick.app'}',
                ),
              ),
              _tile(
                Icons.language_rounded,
                'Website',
                AppConfig.webBase,
                onTap: () => _open(AppConfig.webBase),
              ),
              _tile(
                Icons.description_outlined,
                'Terms of use',
                'Service rules and platform disclaimer',
                onTap: () => _open('${AppConfig.webBase}/terms'),
              ),
              _tile(
                Icons.privacy_tip_outlined,
                'Privacy policy',
                'What zupick reads and stores',
                onTap: () => _open('${AppConfig.webBase}/privacy'),
              ),
              _tile(
                Icons.receipt_long_outlined,
                'Refund policy',
                'Passes and payment issues',
                onTap: () => _open('${AppConfig.webBase}/refund'),
              ),
              const SizedBox(height: 20),
              ZButton(
                label: 'Log out',
                kind: ZButtonKind.ghost,
                icon: Icons.logout_rounded,
                block: true,
                onPressed: _logout,
              ),
              const SizedBox(height: 16),
              Center(
                child: Column(
                  children: [
                    const ZLogo(size: 26, wordmark: false),
                    const SizedBox(height: 7),
                    Text(
                      'zupick v${AppConfig.version} · Made for Indian captains',
                      style: const TextStyle(color: Z.muted, fontSize: 10),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Not affiliated with Rapido, Uber or Porter.',
                      style: TextStyle(color: Z.muted, fontSize: 9),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _tile(
    IconData icon,
    String title,
    String subtitle, {
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 18, color: Z.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Z.muted, fontSize: 10.5),
                    ),
                  ],
                ),
              ),
              trailing ??
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Z.muted,
                    size: 18,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
