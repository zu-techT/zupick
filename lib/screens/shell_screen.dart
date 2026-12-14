import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';
import 'earnings_screen.dart';
import 'help_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'settings_screen.dart';
import 'subscription_screen.dart';

class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key});

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> with WidgetsBindingObserver {
  int index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (Api.instance.loggedIn) {
      AppState.instance.refreshAccount(silent: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AppState.instance.refreshAccount(silent: true);
    }
  }

  void goTo(int i) => setState(() => index = i);

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onOpenSubscription: () => goTo(1), onOpenHelp: _openHelp),
      const SubscriptionScreen(),
      const HistoryScreen(),
      const EarningsScreen(),
      const SettingsScreen(),
    ];
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: ZBackdrop(
        child: IndexedStack(index: index, children: pages),
      ),
      floatingActionButton: index == 4
          ? null
          : GestureDetector(
              onTap: _openHelp,
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Z.surface2,
                  shape: BoxShape.circle,
                  border: Border.all(color: Z.cyan.withOpacity(0.35)),
                  boxShadow: [
                    BoxShadow(
                      color: Z.cyan.withOpacity(0.18),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                    BoxShadow(
                      color: Colors.black.withOpacity(0.4),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.support_agent_rounded,
                  size: 21,
                  color: Z.cyan,
                ),
              ),
            ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: _BottomBar(index: index, onTap: goTo),
    );
  }

  void _openHelp() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const HelpScreen()));
  }
}

class _BottomBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  const _BottomBar({required this.index, required this.onTap});

  static const items = [
    (Icons.home_rounded, 'Home'),
    (Icons.confirmation_number_rounded, 'Pass'),
    (Icons.history_rounded, 'History'),
    (Icons.account_balance_wallet_rounded, 'Earning'),
    (Icons.settings_rounded, 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        14,
        0,
        14,
        MediaQuery.of(context).padding.bottom + 10,
      ),
      child: Container(
        height: 62,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF0C0F15).withOpacity(0.94),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withOpacity(0.09)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.45),
              blurRadius: 30,
              offset: const Offset(0, 14),
            ),
            BoxShadow(color: Z.cyan.withOpacity(0.04), blurRadius: 40),
          ],
        ),
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(i),
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      padding: EdgeInsets.symmetric(
                        horizontal: index == i ? 12 : 9,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: index == i ? Z.cyan : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                        boxShadow: index == i
                            ? [
                                BoxShadow(
                                  color: Z.cyan.withOpacity(0.30),
                                  blurRadius: 18,
                                  offset: const Offset(0, 6),
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            items[i].$1,
                            size: 19,
                            color: index == i ? Z.ink : Z.muted,
                          ),
                          if (index == i) ...[
                            const SizedBox(width: 5),
                            Text(
                              items[i].$2,
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: Z.ink,
                                letterSpacing: -0.1,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
