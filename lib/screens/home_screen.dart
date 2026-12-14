import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/auto_settings.dart';
import '../core/native_bridge.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onOpenSubscription;
  final VoidCallback onOpenHelp;
  const HomeScreen({
    super.key,
    required this.onOpenSubscription,
    required this.onOpenHelp,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  AutoSettings? settings;
  bool serviceEnabled = false;
  bool busy = false;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      AppState.instance.refreshAccount(silent: true);
      _checkService();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkService();
      AppState.instance.refreshAccount(silent: true);
      _syncNative();
    }
  }

  Future<void> _load() async {
    final loaded = await AutoSettings.load();
    if (!mounted) return;
    setState(() => settings = loaded);
    await _checkService();
    _syncNative();
  }

  Future<void> _checkService() async {
    final enabled = await NativeBridge.isServiceEnabled();
    if (mounted && enabled != serviceEnabled)
      setState(() => serviceEnabled = enabled);
  }

  Future<void> _syncNative() async {
    final s = settings;
    if (s == null) return;
    final app = AppState.instance;
    await NativeBridge.pushConfig(
      s,
      masterAllowed: app.hasAnyPass,
      hasPass: app.hasPass,
    );
  }

  Future<void> _save() async {
    await settings?.save();
    await _syncNative();
  }

  bool get _effectiveMaster {
    final app = AppState.instance;
    return (settings?.master ?? false) && app.hasAnyPass;
  }

  Future<void> _toggleMaster() async {
    final s = settings!;
    final app = AppState.instance;
    if (!app.hasAnyPass) {
      _passPrompt();
      return;
    }
    if (!serviceEnabled) {
      setState(() => busy = true);
      await NativeBridge.openAccessibilitySettings();
      setState(() => busy = false);
      return;
    }
    setState(() => s.master = !s.master);
    await _save();
    if (s.master)
      showToast(
        context,
        'Auto Accept is ON. Ride offers will be accepted automatically.',
      );
  }

  void _passPrompt() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Z.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Z.gold.withOpacity(0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.lock_clock_rounded, color: Z.gold),
            ),
            const SizedBox(height: 14),
            const Text(
              'Pass required',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Text(
              'Auto Accept works only while a pass is active for that platform. Activate a 1 day pass from ₹20 and it starts instantly.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Z.muted, fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 20),
            ZButton(
              label: 'View passes',
              block: true,
              onPressed: () {
                Navigator.pop(context);
                widget.onOpenSubscription();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPlatformSettings(PlatformStyle platform) async {
    final s = settings!;
    final p = s.forPlatform(platform.id);
    final minCtrl = TextEditingController(
      text: p.minFare == 0 ? '' : p.minFare.toStringAsFixed(0),
    );
    final maxCtrl = TextEditingController(
      text: p.maxFare == 0 ? '' : p.maxFare.toStringAsFixed(0),
    );
    final includeCtrl = TextEditingController(text: p.include);
    final excludeCtrl = TextEditingController(text: p.exclude);
    var pickup = p.maxPickup;
    var pickupFilter = p.pickupFilter;
    var autoReject = p.autoReject;
    final hasPass = AppState.instance.hasPass(platform.id);

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Z.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final media = MediaQuery.of(ctx);
          final bottom = media.viewInsets.bottom;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              22,
              14,
              22,
              bottom + media.padding.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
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
                  Row(
                    children: [
                      PlatformBadge(platform, size: 44),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${platform.name} auto accept setting',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              hasPass
                                  ? 'Pass active · rules apply instantly'
                                  : 'Pass required for auto accept',
                              style: TextStyle(
                                color: hasPass ? Z.green : Z.gold,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: _numberField(
                          minCtrl,
                          'Min fare (₹)',
                          'No minimum',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _numberField(
                          maxCtrl,
                          'Max fare (₹)',
                          'Unlimited',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Auto accept only rides inside this fare range.',
                    style: TextStyle(color: Z.muted, fontSize: 10.5),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PICKUP RANGE FILTER',
                              style: TextStyle(
                                fontSize: 10,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w800,
                                color: Z.muted,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Off rakho to sirf fare rules check honge.',
                              style: TextStyle(color: Z.muted, fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: pickupFilter,
                        onChanged: (v) => setSheet(() => pickupFilter = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Opacity(
                    opacity: pickupFilter ? 1 : 0.4,
                    child: IgnorePointer(
                      ignoring: !pickupFilter,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final km in [1.0, 2.0, 3.0, 4.0, 5.0])
                            GestureDetector(
                              onTap: () => setSheet(() => pickup = km),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: pickup == km
                                      ? Z.green
                                      : Colors.white.withOpacity(0.05),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: pickup == km
                                        ? Colors.transparent
                                        : Colors.white.withOpacity(0.12),
                                  ),
                                ),
                                child: Text(
                                  '${km.toStringAsFixed(0)} km',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: pickup == km ? Z.ink : Z.text,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    pickupFilter
                        ? 'Pickup beyond ${pickup.toStringAsFixed(0)} km is skipped.'
                        : 'Pickup filter is off · only fare and area rules apply.',
                    style: const TextStyle(color: Z.muted, fontSize: 10.5),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.04),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    child: SwitchListTile(
                      value: autoReject,
                      onChanged: (v) => setSheet(() => autoReject = v),
                      title: const Text(
                        'Auto Reject',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: const Text(
                        'Reject rides outside your range automatically',
                        style: TextStyle(fontSize: 10.5, color: Z.muted),
                      ),
                      dense: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: includeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Include areas / keywords',
                      hintText: 'Airport, Station, Andheri',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: excludeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Exclude areas / keywords',
                      hintText: 'Virar, Kalyan',
                    ),
                  ),
                  const SizedBox(height: 20),
                  ZButton(
                    label: 'Save settings',
                    icon: Icons.check_rounded,
                    block: true,
                    onPressed: () async {
                      p.minFare = double.tryParse(minCtrl.text.trim()) ?? 0;
                      p.maxFare = double.tryParse(maxCtrl.text.trim()) ?? 0;
                      p.maxPickup = pickup;
                      p.pickupFilter = pickupFilter;
                      p.autoReject = autoReject;
                      p.include = includeCtrl.text.trim();
                      p.exclude = excludeCtrl.text.trim();
                      if (p.maxFare > 0 && p.minFare > p.maxFare) {
                        showToast(
                          ctx,
                          'Minimum fare cannot be more than maximum fare',
                          error: true,
                        );
                        return;
                      }
                      await _save();
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        setState(() {});
                        showToast(context, '${platform.name} rules saved');
                      }
                    },
                  ),
                  if (!hasPass) ...[
                    const SizedBox(height: 10),
                    ZButton(
                      label: 'Activate ${platform.name} pass',
                      kind: ZButtonKind.ghost,
                      block: true,
                      onPressed: () {
                        Navigator.pop(ctx);
                        widget.onOpenSubscription();
                      },
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
    minCtrl.dispose();
    maxCtrl.dispose();
    includeCtrl.dispose();
    excludeCtrl.dispose();
  }

  Widget _numberField(
    TextEditingController controller,
    String label,
    String hint,
  ) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label, hintText: hint),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final s = app.strings;
        final account = app.account;
        final name = account?.user.name.split(' ').first ?? 'Captain';
        final hour = DateTime.now().hour;
        final greet = hour < 12
            ? s.goodMorning
            : (hour < 17 ? s.goodAfternoon : s.goodEvening);
        final activeSubs =
            account?.subscriptions.where((x) => x.active).toList() ?? [];
        final armed = settings == null
            ? 0
            : PlatformStyle.all
                  .where(
                    (p) =>
                        _effectiveMaster &&
                        settings!.forPlatform(p.id).enabled &&
                        app.hasPass(p.id),
                  )
                  .length;
        final passMs = activeSubs.isEmpty
            ? 0
            : activeSubs.map((x) => x.msLeft).reduce((a, b) => a < b ? a : b);

        if (settings == null) {
          return const Center(child: CircularProgressIndicator(color: Z.green));
        }
        return SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: Z.green,
            backgroundColor: Z.surface,
            onRefresh: () async {
              await AppState.instance.refreshAccount();
              await _checkService();
              await _syncNative();
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 150),
              children: [
                Row(
                  children: [
                    const ZMark(size: 30),
                    const SizedBox(width: 9),
                    const Text(
                      'zupick',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(width: 7),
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
                      onTap: widget.onOpenHelp,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.04),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.09),
                          ),
                        ),
                        child: const Icon(
                          Icons.support_agent_rounded,
                          size: 17,
                          color: Z.muted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        gradient: Z.brandGradient,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Z.cyan.withOpacity(0.25),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        name.isEmpty ? 'Z' : name[0].toUpperCase(),
                        style: const TextStyle(
                          color: Z.ink,
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  greet.toUpperCase(),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 8.5,
                    letterSpacing: 2,
                    color: Z.muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Hi, $name',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.7,
                  ),
                ),
                if (app.config?.announcement != null &&
                    app.config!.announcement!.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  GlassCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    borderColor: Z.gold.withOpacity(0.3),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.campaign_rounded,
                          color: Z.gold,
                          size: 18,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            app.config!.announcement!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFFE9E2FF),
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (activeSubs.isNotEmpty)
                  SizedBox(
                    height: 34,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: activeSubs.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, i) {
                        final sub = activeSubs[i];
                        final meta = PlatformStyle.byId(sub.platform);
                        final left = Fmt.left(
                          (sub.endsAt
                                  ?.difference(DateTime.now())
                                  .inMilliseconds) ??
                              0,
                        );
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Z.green.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: Z.green.withOpacity(0.3)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: Z.green,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${meta.name} · $left',
                                style: const TextStyle(
                                  color: Color(0xFFD7F8FF),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  )
                else
                  GestureDetector(
                    onTap: widget.onOpenSubscription,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Z.indigo.withOpacity(0.18),
                            Colors.white.withOpacity(0.015),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: Z.gold.withOpacity(0.28)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: Z.gold.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: Z.gold.withOpacity(0.22),
                              ),
                            ),
                            child: const Icon(
                              Icons.workspace_premium_rounded,
                              color: Z.gold,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Activate your pass',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                  ),
                                ),
                                SizedBox(height: 3),
                                Text(
                                  'Passes from ₹20/day · instant UPI activation',
                                  style: TextStyle(
                                    color: Z.muted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: Z.gold,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                if (!serviceEnabled) ...[
                  GlassCard(
                    onTap: () async {
                      await NativeBridge.openAccessibilitySettings();
                      await Future.delayed(const Duration(seconds: 2));
                      _checkService();
                    },
                    padding: const EdgeInsets.all(14),
                    borderColor: Z.gold.withOpacity(0.3),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Z.gold.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.accessibility_new_rounded,
                            color: Z.gold,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 11),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Enable accessibility service',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Required for zupick to tap Accept for you',
                                style: TextStyle(
                                  color: Z.muted,
                                  fontSize: 10.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 13,
                          color: Z.gold,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                GlassCard(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: _effectiveMaster
                        ? [
                            Z.cyan.withOpacity(0.10),
                            Z.indigo.withOpacity(0.05),
                            Colors.white.withOpacity(0.015),
                          ]
                        : [
                            Colors.white.withOpacity(0.045),
                            Colors.white.withOpacity(0.012),
                          ],
                  ),
                  borderColor: _effectiveMaster
                      ? Z.cyan.withOpacity(0.28)
                      : null,
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Text(
                            s.autoAccept.toUpperCase(),
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 8.5,
                              letterSpacing: 1.8,
                              color: Z.muted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Spacer(),
                          ZPill(
                            label: _effectiveMaster ? 'RUNNING' : 'PAUSED',
                            color: _effectiveMaster ? Z.cyan : Z.muted,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      GlowRing(
                        active: _effectiveMaster,
                        label: _effectiveMaster
                            ? 'AUTO\nACCEPT\nON'
                            : 'AUTO\nACCEPT\nOFF',
                        onTap: busy ? null : _toggleMaster,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          _MiniStat(
                            label: 'PASS',
                            value: activeSubs.isEmpty
                                ? 'NONE'
                                : Fmt.left(passMs).replaceAll(' left', ''),
                            color: activeSubs.isEmpty ? Z.muted : Z.gold,
                          ),
                          const _VDivider(),
                          _MiniStat(
                            label: 'APPS',
                            value: '$armed/3',
                            color: armed > 0 ? Z.cyan : Z.muted,
                          ),
                          const _VDivider(),
                          _MiniStat(
                            label: 'ACCESS',
                            value: serviceEnabled ? 'ON' : 'OFF',
                            color: serviceEnabled ? Z.cyan : Z.danger,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        !app.hasAnyPass
                            ? 'Activate a pass to switch on auto accept'
                            : (!serviceEnabled
                                  ? 'Tap to enable accessibility'
                                  : (_effectiveMaster
                                        ? 'Tap the ring to pause auto accept'
                                        : 'Tap the ring to start auto accepting')),
                        style: const TextStyle(color: Z.muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                SectionHeading(
                  title: s.platforms,
                  subtitle: 'Tap a card to set fare and pickup rules',
                  action: const ZPill(
                    label: '3 APPS',
                    color: Z.gold,
                    outlined: true,
                  ),
                ),
                const SizedBox(height: 12),
                for (final platform in PlatformStyle.all) ...[
                  _PlatformCard(
                    platform: platform,
                    enabled: settings!.forPlatform(platform.id).enabled,
                    hasPass: app.hasPass(platform.id),
                    armed:
                        _effectiveMaster &&
                        settings!.forPlatform(platform.id).enabled &&
                        app.hasPass(platform.id),
                    minFare: settings!.forPlatform(platform.id).minFare,
                    maxPickup: settings!.forPlatform(platform.id).maxPickup,
                    pickupFilter: settings!
                        .forPlatform(platform.id)
                        .pickupFilter,
                    onToggle: (value) async {
                      if (value && !app.hasPass(platform.id))
                        return _passPrompt();
                      setState(
                        () =>
                            settings!.forPlatform(platform.id).enabled = value,
                      );
                      await _save();
                    },
                    onOpen: () => _openPlatformSettings(platform),
                  ),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 8),
                GlassCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Icon(Icons.bolt_rounded, color: Z.green, size: 20),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'zupick only taps accept/reject in supported driver apps. It never logs in to your Rapido, Uber or Porter account.',
                          style: TextStyle(
                            color: Z.muted,
                            fontSize: 10.5,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PlatformCard extends StatelessWidget {
  final PlatformStyle platform;
  final bool enabled;
  final bool hasPass;
  final bool armed;
  final double minFare;
  final double maxPickup;
  final bool pickupFilter;
  final ValueChanged<bool> onToggle;
  final VoidCallback onOpen;

  const _PlatformCard({
    required this.platform,
    required this.enabled,
    required this.hasPass,
    required this.armed,
    required this.minFare,
    required this.maxPickup,
    required this.pickupFilter,
    required this.onToggle,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      borderColor: armed ? Z.cyan.withOpacity(0.24) : null,
      onTap: onOpen,
      child: Row(
        children: [
          PlatformBadge(platform, size: 40),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      platform.name,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (!hasPass)
                      const ZPill(
                        label: 'PASS',
                        color: Z.gold,
                        icon: Icons.lock_rounded,
                      )
                    else if (armed)
                      const ZPill(label: 'ON', color: Z.cyan),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  hasPass
                      ? pickupFilter
                            ? '₹${minFare.toStringAsFixed(0)}+ · ${maxPickup.toStringAsFixed(0)} km pickup'
                            : '₹${minFare.toStringAsFixed(0)}+ · fare only'
                      : '${platform.tagline} · pass required',
                  style: const TextStyle(color: Z.muted, fontSize: 10.5),
                ),
              ],
            ),
          ),
          Transform.scale(
            scale: 0.82,
            child: Switch(value: enabled && hasPass, onChanged: onToggle),
          ),
          GestureDetector(
            onTap: onOpen,
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.04),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: Colors.white.withOpacity(0.07)),
              ),
              child: const Icon(Icons.tune_rounded, size: 15, color: Z.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 7,
              letterSpacing: 1.5,
              color: Z.muted,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _VDivider extends StatelessWidget {
  const _VDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 24,
      color: Colors.white.withOpacity(0.07),
    );
  }
}
