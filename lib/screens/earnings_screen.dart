import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/config.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';

class EarningsScreen extends StatefulWidget {
  const EarningsScreen({super.key});

  @override
  State<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends State<EarningsScreen> {
  EarningsData? data;
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => error = null);
    try {
      final result = await Api.instance.earnings();
      if (!mounted) return;
      setState(() {
        data = result;
        loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        error = e.message;
        loading = false;
      });
    }
  }

  String get _shareText {
    final code = data?.referralCode ?? '';
    return 'Bhai, zupick try kar — Rapido, Uber aur Porter ke rides auto-accept ho jaate hain. '
        'Mera referral code $code use karo, tumhe bhi help milegi. Pass ₹20 se shuru. '
        '${AppConfig.webBase}';
  }

  Future<void> _share(String channel) async {
    final text = Uri.encodeComponent(_shareText);
    final url = channel == 'whatsapp'
        ? 'https://wa.me/?text=$text'
        : channel == 'sms'
        ? 'sms:?&body=$text'
        : 'https://t.me/share/url?url=${Uri.encodeComponent(AppConfig.webBase)}&text=$text';
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted)
        showToast(context, 'Could not open the sharing app', error: true);
    }
  }

  Future<void> _copyCode() async {
    final code = data?.referralCode ?? '';
    if (code.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: code));
    if (mounted) showToast(context, 'Referral code $code copied');
  }

  @override
  Widget build(BuildContext context) {
    final account = AppState.instance.account;
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: Z.green,
        backgroundColor: Z.surface,
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 150),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'REFERRAL WALLET',
                        style: TextStyle(
                          fontSize: 9.5,
                          letterSpacing: 1.6,
                          fontFamily: 'monospace',
                          color: Z.muted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'My Earning',
                        style: TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.6,
                        ),
                      ),
                    ],
                  ),
                ),
                ZPill(
                  label: account?.user.referralCode ?? '—',
                  color: Z.gold,
                  icon: Icons.card_giftcard_rounded,
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(child: CircularProgressIndicator(color: Z.green)),
              )
            else if (error != null)
              EmptyState(
                icon: Icons.wifi_off_rounded,
                title: 'Could not load earnings',
                sub: error,
              )
            else ...[
              GlassCard(
                padding: const EdgeInsets.all(20),
                gradient: const LinearGradient(
                  colors: [Color(0xFF141A2A), Color(0xFF080B12)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderColor: Z.gold.withOpacity(0.3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            gradient: Z.goldGradient,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(
                            Icons.account_balance_wallet_rounded,
                            color: Z.ink,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 11),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Total earned',
                                style: TextStyle(
                                  color: Z.muted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'Referral bonus credited',
                                style: TextStyle(color: Z.muted, fontSize: 9.5),
                              ),
                            ],
                          ),
                        ),
                        ZPill(
                          label:
                              '₹${data!.referralBonus.toStringAsFixed(0)} / FRIEND',
                          color: Z.gold,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          Fmt.money(data!.totalEarned),
                          style: const TextStyle(
                            fontSize: 38,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1.4,
                            height: 1,
                          ),
                        ),
                        if (data!.pending > 0)
                          Padding(
                            padding: const EdgeInsets.only(left: 10, bottom: 4),
                            child: Text(
                              '+ ${Fmt.money(data!.pending)} pending',
                              style: const TextStyle(
                                color: Z.gold,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        _stat(
                          'FRIENDS JOINED',
                          '${data!.joinedCount}',
                          Z.green,
                        ),
                        Container(
                          width: 1,
                          height: 26,
                          color: Colors.white.withOpacity(0.08),
                        ),
                        _stat(
                          'TOTAL INVITES',
                          '${data!.referralCount}',
                          Z.text,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              GlassCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'YOUR REFERRAL CODE',
                      style: TextStyle(
                        fontSize: 9.5,
                        letterSpacing: 1.3,
                        color: Z.muted,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: _copyCode,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.3),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Z.green.withOpacity(0.35),
                            style: BorderStyle.solid,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                data!.referralCode.isEmpty
                                    ? '—'
                                    : data!.referralCode,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 3,
                                  color: Z.green,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.copy_rounded,
                              color: Z.muted,
                              size: 18,
                            ),
                            const SizedBox(width: 5),
                            const Text(
                              'COPY',
                              style: TextStyle(
                                color: Z.muted,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ZButton(
                            label: 'WhatsApp',
                            small: true,
                            icon: Icons.chat_rounded,
                            onPressed: () => _share('whatsapp'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ZButton(
                            label: 'Telegram',
                            small: true,
                            kind: ZButtonKind.ghost,
                            icon: Icons.send_rounded,
                            onPressed: () => _share('telegram'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ZButton(
                            label: 'SMS',
                            small: true,
                            kind: ZButtonKind.ghost,
                            icon: Icons.sms_rounded,
                            onPressed: () => _share('sms'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              const SectionHeading(
                title: 'How it works',
                subtitle: 'Earn every time a friend activates their first pass',
              ),
              const SizedBox(height: 12),
              for (final step in [
                (
                  Icons.share_rounded,
                  'Share your code',
                  'Send your code to captain friends on WhatsApp or Telegram.',
                ),
                (
                  Icons.person_add_alt_1_rounded,
                  'Friend signs up',
                  'They enter your code while creating their zupick account.',
                ),
                (
                  Icons.currency_rupee_rounded,
                  'You earn ₹${data!.referralBonus.toStringAsFixed(0)}',
                  'Bonus is credited after their first successful pass purchase.',
                ),
              ]) ...[
                GlassCard(
                  padding: const EdgeInsets.all(13),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Z.green.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(step.$1, color: Z.green, size: 17),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              step.$2,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              step.$3,
                              style: const TextStyle(
                                color: Z.muted,
                                fontSize: 10.5,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 12),
              SectionHeading(
                title: 'Referral activity',
                subtitle: '${data!.referralCount} total invites',
              ),
              const SizedBox(height: 10),
              if (data!.referrals.isEmpty)
                GlassCard(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: const [
                      Icon(Icons.group_add_rounded, color: Z.muted, size: 24),
                      SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          'No friends have joined with your code yet. Share it now — you earn when they activate their first pass.',
                          style: TextStyle(
                            color: Z.muted,
                            fontSize: 11.5,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                for (final r in data!.referrals) ...[
                  GlassCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.05),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            r.name.isEmpty ? 'Z' : r.name[0].toUpperCase(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.name,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${r.phone} · ${Fmt.date(r.createdAt)}',
                                style: const TextStyle(
                                  color: Z.muted,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              r.status == 'credited'
                                  ? '+ ${Fmt.money(r.bonus)}'
                                  : Fmt.money(r.bonus),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: r.status == 'credited'
                                    ? Z.green
                                    : Z.gold,
                              ),
                            ),
                            Text(
                              r.status == 'credited'
                                  ? 'Credited'
                                  : 'Pending first pass',
                              style: const TextStyle(
                                color: Z.muted,
                                fontSize: 9,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              const SizedBox(height: 6),
              const Text(
                'Bonus is credited to this wallet and can be used as a discount on future passes. Invites without a purchase do not qualify.',
                style: TextStyle(color: Z.muted, fontSize: 10, height: 1.5),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _stat(String label, String value, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 8.5,
              letterSpacing: 0.9,
              color: Z.muted,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
