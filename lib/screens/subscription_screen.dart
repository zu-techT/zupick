import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  final _coupon = TextEditingController();
  String platform = PlatformIds.rapido;
  String? planCode;
  String? appliedCoupon;
  int discount = 0;
  bool paying = false;
  bool applying = false;
  List<OrderSummary> orders = [];
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    AppState.instance.refreshAccount(silent: true);
    _loadOrders();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    _coupon.dispose();
    super.dispose();
  }

  Future<void> _loadOrders() async {
    try {
      final list = await Api.instance.orders();
      if (mounted) setState(() => orders = list);
    } catch (_) {}
  }

  PlanItem? get _selectedPlan {
    final plans = AppState.instance.config?.plansFor(platform) ?? [];
    if (plans.isEmpty) return null;
    return plans.firstWhere(
      (p) => p.code == planCode,
      orElse: () => plans.first,
    );
  }

  SubscriptionInfo? _subFor(List<SubscriptionInfo> passes, String id) {
    for (final s in passes) {
      if (s.platform == id) return s;
    }
    return null;
  }

  void _selectPlatform(String id) {
    setState(() {
      platform = id;
      planCode = null;
      appliedCoupon = null;
      discount = 0;
      _coupon.clear();
    });
  }

  Future<void> _applyCoupon() async {
    final plan = _selectedPlan;
    final code = _coupon.text.trim().toUpperCase();
    if (plan == null) return;
    if (code.isEmpty)
      return showToast(context, 'Enter a coupon code', error: true);
    setState(() => applying = true);
    try {
      final data = await Api.instance.validateCoupon(code, plan.code);
      setState(() {
        appliedCoupon = code;
        discount = Json.i(data['discount']);
        planCode = plan.code;
      });
      showToast(context, 'Coupon applied · you save ${Fmt.money(discount)}');
    } on ApiException catch (e) {
      setState(() {
        appliedCoupon = null;
        discount = 0;
      });
      showToast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => applying = false);
    }
  }

  Future<void> _pay(PlanItem plan) async {
    final config = AppState.instance.config;
    if (config == null) return;
    final method = config.razorpayReady ? 'razorpay' : 'upi';
    setState(() => paying = true);
    try {
      final created = await Api.instance.createOrder(
        platform: platform,
        planCode: plan.code,
        method: method,
        couponCode: appliedCoupon ?? '',
      );
      final url = created.checkout.url;
      final uri = Uri.tryParse(url);
      if (uri != null) {
        final opened = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        if (!opened && mounted) {
          showToast(context, 'Open this link to pay: $url', error: true);
        }
      }
      if (!mounted) return;
      await _paymentSheet(
        created.order,
        created.checkout.url,
        created.checkout.upiIntent,
      );
      await AppState.instance.refreshAccount();
      await _loadOrders();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => paying = false);
    }
  }

  Future<void> _paymentSheet(
    OrderData order,
    String url,
    String upiIntent,
  ) async {
    final utrCtrl = TextEditingController();
    var checking = false;
    var utrBusy = false;
    Timer? poll;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Z.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> check({bool closeOnPaid = true}) async {
            setSheet(() => checking = true);
            try {
              final remote = await Api.instance.order(order.id);
              if (remote.status == 'paid') {
                poll?.cancel();
                await AppState.instance.refreshAccount();
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) _showSuccess(order);
                return;
              }
              if (remote.status == 'pending_review') {
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  showToast(
                    context,
                    'UTR submitted. Pass activates after verification (usually under 10 min).',
                  );
                }
                return;
              }
              setSheet(() {});
              if (mounted)
                showToast(
                  context,
                  'Payment not received yet. Complete it in the browser.',
                );
            } on ApiException catch (e) {
              if (mounted) showToast(context, e.message, error: true);
            } finally {
              setSheet(() => checking = false);
            }
          }

          if (poll == null) {
            poll = Timer.periodic(const Duration(seconds: 6), (_) {
              if (!ctx.mounted) return;
              check(closeOnPaid: true);
            });
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              22,
              14,
              22,
              MediaQuery.of(ctx).viewInsets.bottom + 26,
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
                      const Icon(
                        Icons.lock_clock_rounded,
                        color: Z.gold,
                        size: 26,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Complete your payment',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${PlatformStyle.byId(order.platform).name} · ${order.days} days · ${Fmt.money(order.total)}',
                              style: const TextStyle(
                                color: Z.muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.04),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    child: const Text(
                      'Checkout opened in your browser. Pay with UPI, scan the QR or use Razorpay there. Once paid, come back and tap “I have paid”.',
                      style: TextStyle(
                        color: Z.muted,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ZButton(
                    label: 'I have paid · Check now',
                    icon: Icons.refresh_rounded,
                    block: true,
                    loading: checking,
                    onPressed: () => check(),
                  ),
                  const SizedBox(height: 8),
                  if (upiIntent.isNotEmpty) ...[
                    ZButton(
                      label: 'Pay via UPI app',
                      kind: ZButtonKind.gold,
                      icon: Icons.qr_code_2_rounded,
                      block: true,
                      onPressed: () async {
                        final u = Uri.tryParse(upiIntent);
                        if (u != null)
                          await launchUrl(
                            u,
                            mode: LaunchMode.externalApplication,
                          );
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
                  ZButton(
                    label: 'Re-open checkout',
                    kind: ZButtonKind.ghost,
                    icon: Icons.open_in_new_rounded,
                    block: true,
                    onPressed: () async {
                      final u = Uri.tryParse(url);
                      if (u != null)
                        await launchUrl(
                          u,
                          mode: LaunchMode.externalApplication,
                        );
                    },
                  ),
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 10),
                  const Text(
                    'Paid by UPI but pass not active?',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 7),
                  TextField(
                    controller: utrCtrl,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'UTR / reference number',
                      hintText: '12 digit UPI reference',
                    ),
                  ),
                  const SizedBox(height: 8),
                  ZButton(
                    label: 'Submit UTR for verification',
                    kind: ZButtonKind.ghost,
                    block: true,
                    small: true,
                    loading: utrBusy,
                    onPressed: () async {
                      final utr = utrCtrl.text.trim();
                      if (utr.length < 6)
                        return showToast(ctx, 'Enter a valid UTR', error: true);
                      setSheet(() => utrBusy = true);
                      try {
                        await Api.instance.submitUtr(order.id, utr);
                        poll?.cancel();
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          showToast(
                            context,
                            'UTR submitted. Verification usually takes under 10 minutes.',
                          );
                          await _loadOrders();
                        }
                      } on ApiException catch (e) {
                        if (mounted) showToast(context, e.message, error: true);
                      } finally {
                        setSheet(() => utrBusy = false);
                      }
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    poll?.cancel();
    utrCtrl.dispose();
  }

  void _showSuccess(OrderData order) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Z.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  gradient: Z.brandGradient,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: Z.green.withOpacity(0.45), blurRadius: 34),
                  ],
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 42,
                  color: Color(0xFF04200F),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Pass activated 🎉',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              Text(
                '${PlatformStyle.byId(order.platform).name} ${order.days} day pass is active. Go to Home and switch on Auto Accept.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Z.muted,
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              ZButton(
                label: 'Done',
                block: true,
                onPressed: () => Navigator.pop(ctx),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openCheckout(OrderSummary order) async {
    try {
      final full = await Api.instance.order(order.id);
      final uri = Uri.tryParse(full.checkoutUrl);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (mounted)
          showToast(
            context,
            'Checkout link not available. Pull to refresh.',
            error: true,
          );
      }
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final s = app.strings;
        final config = app.config;
        final account = app.account;
        final plans = config?.plansFor(platform) ?? [];
        final selected = _selectedPlan;
        final passes = account?.subscriptions ?? [];

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 150),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'PASSES',
                          style: TextStyle(
                            fontSize: 9.5,
                            letterSpacing: 1.6,
                            fontFamily: 'monospace',
                            color: Z.muted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          s.mySubscriptions,
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ZPill(
                    label: account?.activePasses != null
                        ? '${account!.activePasses} ACTIVE'
                        : '—',
                    color: Z.green,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              for (final p in PlatformStyle.all) ...[
                _PassCard(
                  platform: p,
                  sub: _subFor(passes, p.id),
                  onBuy: () => _selectPlatform(p.id),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 14),
              GlassCard(
                padding: const EdgeInsets.all(16),
                gradient: const LinearGradient(
                  colors: [Color(0xFF141A2A), Color(0xFF080B12)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.workspace_premium_rounded,
                          color: Z.gold,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          s.choosePlan,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        for (final p in PlatformStyle.all) ...[
                          Expanded(
                            child: GestureDetector(
                              onTap: () => _selectPlatform(p.id),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                margin: const EdgeInsets.only(right: 6),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: platform == p.id
                                      ? Z.green
                                      : Colors.white.withOpacity(0.04),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: platform == p.id
                                        ? Colors.transparent
                                        : Colors.white.withOpacity(0.1),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: p.color,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      p.name,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: platform == p.id
                                            ? Z.ink
                                            : Z.text,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (plans.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: Z.green,
                            strokeWidth: 2,
                          ),
                        ),
                      )
                    else
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 9,
                        crossAxisSpacing: 9,
                        childAspectRatio: 1.75,
                        children: [
                          for (final plan in plans)
                            GestureDetector(
                              onTap: () => setState(() {
                                planCode = plan.code;
                                discount = 0;
                                appliedCoupon = null;
                                _coupon.clear();
                              }),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color:
                                      (planCode ?? selected?.code) == plan.code
                                      ? Z.green.withOpacity(0.14)
                                      : Colors.white.withOpacity(0.03),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color:
                                        (planCode ?? selected?.code) ==
                                            plan.code
                                        ? Z.green.withOpacity(0.65)
                                        : Colors.white.withOpacity(0.09),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          plan.days == 1
                                              ? '1 DAY'
                                              : '${plan.days} DAYS',
                                          style: const TextStyle(
                                            fontSize: 9,
                                            letterSpacing: 0.8,
                                            color: Z.muted,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const Spacer(),
                                        if (plan.badge != null)
                                          Text(
                                            plan.badge!,
                                            style: const TextStyle(
                                              fontSize: 8,
                                              color: Z.gold,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          '₹${plan.price}',
                                          style: const TextStyle(
                                            fontSize: 24,
                                            fontWeight: FontWeight.w900,
                                            height: 1,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        if (plan.mrp > plan.price)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 2,
                                            ),
                                            child: Text(
                                              '₹${plan.mrp}',
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                color: Z.muted,
                                                decoration:
                                                    TextDecoration.lineThrough,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      plan.perDay,
                                      style: const TextStyle(
                                        color: Z.muted,
                                        fontSize: 9.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _coupon,
                            textCapitalization: TextCapitalization.characters,
                            decoration: InputDecoration(
                              labelText: s.coupon,
                              hintText: 'ZUPICK10',
                              isDense: true,
                              suffixIcon: appliedCoupon != null
                                  ? const Icon(
                                      Icons.check_circle_rounded,
                                      color: Z.green,
                                      size: 18,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ZButton(
                          label: s.apply,
                          small: true,
                          kind: ZButtonKind.ghost,
                          loading: applying,
                          onPressed: _applyCoupon,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'TOTAL PAYABLE',
                                style: TextStyle(
                                  fontSize: 9,
                                  letterSpacing: 1.2,
                                  color: Z.muted,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    Fmt.money(
                                      (selected?.price ?? 0) - discount,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 25,
                                      fontWeight: FontWeight.w900,
                                      height: 1.1,
                                    ),
                                  ),
                                  if (discount > 0)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        left: 7,
                                        bottom: 3,
                                      ),
                                      child: Text(
                                        Fmt.money(selected?.price),
                                        style: const TextStyle(
                                          color: Z.muted,
                                          fontSize: 11.5,
                                          decoration:
                                              TextDecoration.lineThrough,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        ZButton(
                          label: s.payNow,
                          icon: Icons.lock_rounded,
                          loading: paying,
                          onPressed: selected == null
                              ? null
                              : () => _pay(selected),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Row(
                      children: [
                        Icon(
                          Icons.verified_user_rounded,
                          size: 12,
                          color: Z.green,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'UPI · Razorpay · Instant activation',
                          style: TextStyle(color: Z.muted, fontSize: 10),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (orders.isNotEmpty) ...[
                const SizedBox(height: 24),
                SectionHeading(
                  title: s.orders,
                  subtitle: 'Latest payment receipts',
                ),
                const SizedBox(height: 10),
                for (final order in orders.take(8)) ...[
                  GlassCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        PlatformBadge(
                          PlatformStyle.byId(order.platform),
                          size: 34,
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${PlatformStyle.byId(order.platform).name} · ${order.days} day pass',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${Fmt.money(order.total)} · ${Fmt.date(order.createdAt)}',
                                style: const TextStyle(
                                  color: Z.muted,
                                  fontSize: 10.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _OrderStatus(status: order.status),
                        if (order.status == 'pending') ...[
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () => _openCheckout(order),
                            child: const Icon(
                              Icons.chevron_right_rounded,
                              color: Z.green,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}

class _PassCard extends StatelessWidget {
  final PlatformStyle platform;
  final SubscriptionInfo? sub;
  final VoidCallback onBuy;
  const _PassCard({
    required this.platform,
    required this.sub,
    required this.onBuy,
  });

  @override
  Widget build(BuildContext context) {
    final active =
        sub?.active == true && (sub?.endsAt?.isAfter(DateTime.now()) ?? false);
    final ms = active
        ? (sub!.endsAt!.difference(DateTime.now()).inMilliseconds)
        : 0;
    return GlassCard(
      padding: const EdgeInsets.all(14),
      borderColor: active ? Z.green.withOpacity(0.35) : null,
      gradient: active
          ? LinearGradient(
              colors: [
                Z.green.withOpacity(0.13),
                Colors.white.withOpacity(0.02),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            )
          : null,
      child: Column(
        children: [
          Row(
            children: [
              PlatformBadge(platform, size: 36),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      platform.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      active
                          ? 'Expires ${Fmt.date(sub?.endsAt, time: true)}'
                          : 'No active pass',
                      style: const TextStyle(color: Z.muted, fontSize: 10),
                    ),
                  ],
                ),
              ),
              if (active)
                ZPill(label: 'ACTIVE', color: Z.green)
              else
                ZButton(label: 'Buy', small: true, onPressed: onBuy),
            ],
          ),
          if (active) ...[const SizedBox(height: 10), TimeCells(msLeft: ms)],
        ],
      ),
    );
  }
}

class _OrderStatus extends StatelessWidget {
  final String status;
  const _OrderStatus({required this.status});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      'paid' => ('PAID', Z.green),
      'pending_review' => ('VERIFYING', Z.gold),
      'rejected' => ('REJECTED', Z.danger),
      _ => ('PENDING', Z.gold),
    };
    return ZPill(label: label, color: color);
  }
}
