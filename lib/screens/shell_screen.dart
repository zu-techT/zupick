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
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  gradient: Z.brandGradient,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: [
                    BoxShadow(color: Z.green.withOpacity(0.4), blurRadius: 22, offset: const Offset(0, 8)),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.support_agent_rounded, size: 18, color: Color(0xFF04200F)),
                    SizedBox(width: 7),
                    Text('Smart Help',
                        style: TextStyle(color: Color(0xFF04200F), fontWeight: FontWeight.w800, fontSize: 12.5)),
                  ],
                ),
              ),
            ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      bottomNavigationBar: _BottomBar(index: index, onTap: goTo),
    );
  }

  void _openHelp() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HelpScreen()));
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
    return Container(
      padding: EdgeInsets.fromLTRB(8, 8, 8, MediaQuery.of(context).padding.bottom + 8),
      decoration: BoxDecoration(
        color: const Color(0xFF07130D).withOpacity(0.97),
        border: Border(top: BorderSide(color: Colors.white.withOpacity(0.08))),
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: index == i ? Z.green.withOpacity(0.12) : Colors.transparent,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(items[i].$1, size: 21, color: index == i ? Z.green : const Color(0xFF6F8B7C)),
                      const SizedBox(height: 3),
                      Text(
                        items[i].$2,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: index == i ? FontWeight.w800 : FontWeight.w500,
                          color: index == i ? Z.green : const Color(0xFF6F8B7C),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
