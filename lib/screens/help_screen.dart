import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';

class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<SupportMessage> messages = [];
  List<Map<String, dynamic>> faqs = [];
  bool loading = true;
  bool sending = false;
  String? error;

  static const quickPrompts = [
    'My payment was successful but pass is not active',
    'Auto accept is not working',
    'What are the plan prices?',
    'How does referral work?',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await Api.instance.supportMessages();
      final data = await Api.instance.faqs();
      if (!mounted) return;
      setState(() {
        messages
          ..clear()
          ..addAll(list);
        if (list.isEmpty) {
          messages.add(
            SupportMessage(
              role: 'bot',
              body:
                  'Hi ${AppState.instance.account?.user.name.split(' ').first ?? 'Captain'}! '
                  'Main zupick assistant hoon. Payment, pass activation, auto-accept setup ya referral — kuch bhi poochho.',
              createdAt: DateTime.now(),
            ),
          );
        }
        faqs = ((data['faqs'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => e.cast<String, dynamic>())
            .toList();
        loading = false;
      });
      _scrollToEnd();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        error = e.message;
        loading = false;
      });
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send([String? preset]) async {
    final body = (preset ?? _input.text).trim();
    if (body.isEmpty || sending) return;
    FocusScope.of(context).unfocus();
    _input.clear();
    setState(() {
      sending = true;
      messages.add(
        SupportMessage(role: 'user', body: body, createdAt: DateTime.now()),
      );
    });
    _scrollToEnd();
    try {
      final reply = await Api.instance.sendSupport(body);
      if (!mounted) return;
      setState(() {
        messages.removeLast();
        messages.addAll(reply);
        sending = false;
      });
      _scrollToEnd();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => sending = false);
      showToast(context, e.message, error: true);
    }
  }

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final config = AppState.instance.config;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ZBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
                child: Row(
                  children: [
                    const ZBackButton(),
                    const SizedBox(width: 4),
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: Z.brandGradient,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.support_agent_rounded,
                        color: Color(0xFF04200F),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Smart Help',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: Z.green,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              const Text(
                                'Assistant online · replies instantly',
                                style: TextStyle(color: Z.muted, fontSize: 10),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _open(
                        config?.supportTelegram ??
                            'https://t.me/zupick_official',
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.1),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.telegram_rounded,
                              size: 13,
                              color: Z.muted,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Telegram',
                              style: TextStyle(
                                fontSize: 10,
                                color: Z.muted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: loading
                    ? const Center(
                        child: CircularProgressIndicator(color: Z.green),
                      )
                    : error != null
                    ? EmptyState(
                        icon: Icons.wifi_off_rounded,
                        title: 'Chat unavailable',
                        sub: error,
                      )
                    : ListView(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                        children: [
                          for (final m in messages) _Bubble(message: m),
                          if (sending)
                            const Padding(
                              padding: EdgeInsets.only(top: 6, bottom: 4),
                              child: _Typing(),
                            ),
                          if (faqs.isNotEmpty) ...[
                            const SizedBox(height: 18),
                            const Text(
                              'QUICK ANSWERS',
                              style: TextStyle(
                                fontSize: 9,
                                letterSpacing: 1.3,
                                color: Z.muted,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            for (final faq in faqs) _FaqTile(faq: faq),
                          ],
                          const SizedBox(height: 12),
                        ],
                      ),
              ),
              if (!loading && error == null)
                Container(
                  padding: EdgeInsets.fromLTRB(
                    12,
                    9,
                    12,
                    MediaQuery.of(context).padding.bottom + 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF07130D).withOpacity(0.98),
                    border: Border(
                      top: BorderSide(color: Colors.white.withOpacity(0.07)),
                    ),
                  ),
                  child: Column(
                    children: [
                      if (messages.length < 4)
                        SizedBox(
                          height: 32,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: quickPrompts.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 6),
                            itemBuilder: (context, i) => GestureDetector(
                              onTap: () => _send(quickPrompts[i]),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.04),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.1),
                                  ),
                                ),
                                child: Text(
                                  quickPrompts[i],
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Z.muted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (messages.length < 4) const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _input,
                              minLines: 1,
                              maxLines: 4,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => _send(),
                              decoration: const InputDecoration(
                                hintText: 'Type your question…',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: sending ? null : () => _send(),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                gradient: Z.brandGradient,
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: [
                                  BoxShadow(
                                    color: Z.green.withOpacity(0.3),
                                    blurRadius: 18,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: sending
                                  ? const Padding(
                                      padding: EdgeInsets.all(13),
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Color(0xFF04200F),
                                      ),
                                    )
                                  : const Icon(
                                      Icons.arrow_upward_rounded,
                                      color: Color(0xFF04200F),
                                      size: 21,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final SupportMessage message;
  const _Bubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final mine = message.mine;
    final admin = message.role == 'admin';
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(13, 10, 13, 8),
        decoration: BoxDecoration(
          gradient: mine
              ? LinearGradient(
                  colors: [Z.green.withOpacity(0.9), const Color(0xFF0FB961)],
                )
              : null,
          color: mine
              ? null
              : (admin
                    ? Z.gold.withOpacity(0.1)
                    : Colors.white.withOpacity(0.05)),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(mine ? 16 : 5),
            bottomRight: Radius.circular(mine ? 5 : 16),
          ),
          border: mine
              ? null
              : Border.all(
                  color: admin
                      ? Z.gold.withOpacity(0.3)
                      : Colors.white.withOpacity(0.08),
                ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (admin)
              const Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Text(
                  'ZUPICK TEAM',
                  style: TextStyle(
                    fontSize: 8.5,
                    letterSpacing: 1,
                    color: Z.gold,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            Text(
              message.body,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.5,
                color: mine ? const Color(0xFF03220F) : Z.text,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              Fmt.date(message.createdAt, time: true),
              style: TextStyle(
                fontSize: 8,
                color: mine
                    ? const Color(0xFF03220F).withOpacity(0.6)
                    : Z.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FaqTile extends StatelessWidget {
  final Map<String, dynamic> faq;
  const _FaqTile({required this.faq});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 13),
          childrenPadding: const EdgeInsets.fromLTRB(13, 0, 13, 12),
          iconColor: Z.muted,
          collapsedIconColor: Z.muted,
          title: Text(
            '${faq['q']}',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
          ),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${faq['a']}',
                style: const TextStyle(
                  color: Z.muted,
                  fontSize: 11,
                  height: 1.55,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Typing extends StatefulWidget {
  const _Typing();

  @override
  State<_Typing> createState() => _TypingState();
}

class _TypingState extends State<_Typing> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withOpacity(0.08)),
        ),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (i) {
              final t = (_c.value + i * 0.2) % 1;
              return Container(
                width: 5,
                height: 5,
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(
                  color: Z.muted.withOpacity(
                    0.35 + (t < 0.5 ? t : 1 - t) * 0.65,
                  ),
                  shape: BoxShape.circle,
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
