import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/native_bridge.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<HistoryEntry> entries = [];
  bool loading = true;
  String? error;
  String filter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _syncLocal() async {
    final pending = await NativeBridge.pendingHistory();
    if (pending.isEmpty) return;
    try {
      await Api.instance.syncHistory(pending);
      await NativeBridge.clearPendingHistory();
    } catch (_) {}
  }

  Future<void> _load() async {
    if (mounted) setState(() => error = null);
    await _syncLocal();
    try {
      final list = await Api.instance.history(limit: 100);
      if (!mounted) return;
      setState(() {
        entries = list;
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

  List<HistoryEntry> get filtered => entries.where((e) {
    if (filter == 'accepted') return e.accepted;
    if (filter == 'rejected') return !e.accepted;
    return true;
  }).toList();

  int get acceptedCount => entries.where((e) => e.accepted).length;

  Future<void> _delete(HistoryEntry entry) async {
    setState(() => entries = entries.where((e) => e.id != entry.id).toList());
    try {
      await Api.instance.deleteHistory(entry.id);
      if (mounted) showToast(context, 'Removed from history');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
      _load();
    }
  }

  void _openEntry(HistoryEntry entry) {
    final meta = PlatformStyle.byId(entry.platform);
    showModalBottomSheet(
      context: context,
      backgroundColor: Z.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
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
            Row(
              children: [
                PlatformBadge(meta, size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${meta.name} ride',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        Fmt.date(entry.createdAt, time: true),
                        style: const TextStyle(color: Z.muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                ZPill(
                  label: entry.accepted ? 'ACCEPTED' : 'SKIPPED',
                  color: entry.accepted ? Z.green : Z.danger,
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (entry.fare != null)
              _detailRow(
                Icons.currency_rupee_rounded,
                'Fare',
                Fmt.money(entry.fare),
              ),
            if ((entry.pickup ?? '').isNotEmpty)
              _detailRow(
                Icons.trip_origin_rounded,
                'Pickup',
                entry.pickup!,
                color: Z.green,
              ),
            if ((entry.dropoff ?? '').isNotEmpty)
              _detailRow(
                Icons.location_on_rounded,
                'Drop',
                entry.dropoff!,
                color: Z.danger,
              ),
            const SizedBox(height: 8),
            const Text(
              'zupick recorded this from the ride offer screen. No passenger contact details are stored.',
              style: TextStyle(color: Z.muted, fontSize: 11, height: 1.5),
            ),
            const SizedBox(height: 16),
            ZButton(
              label: 'Delete this record',
              kind: ZButtonKind.ghost,
              icon: Icons.delete_outline_rounded,
              block: true,
              onPressed: () {
                Navigator.pop(ctx);
                _delete(entry);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(
    IconData icon,
    String label,
    String value, {
    Color color = Z.text,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color == Z.text ? Z.muted : color),
          const SizedBox(width: 9),
          Text(label, style: const TextStyle(color: Z.muted, fontSize: 12)),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: Z.green,
        backgroundColor: Z.surface,
        onRefresh: _load,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'YOUR RIDES',
                              style: TextStyle(
                                fontSize: 9.5,
                                letterSpacing: 1.6,
                                color: Z.muted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            const Text(
                              'History',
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
                        label: '$acceptedCount ACCEPTED',
                        color: acceptedCount > 0 ? Z.green : Z.muted,
                      ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  Row(
                    children: [
                      for (final f in [
                        ('all', 'All'),
                        ('accepted', 'Accepted'),
                        ('rejected', 'Skipped'),
                      ]) ...[
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => filter = f.$1),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              margin: const EdgeInsets.only(right: 6),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: filter == f.$1
                                    ? Z.green
                                    : Colors.white.withOpacity(0.04),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: filter == f.$1
                                      ? Colors.transparent
                                      : Colors.white.withOpacity(0.1),
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                f.$2,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: filter == f.$1
                                      ? const Color(0xFF04200F)
                                      : Z.muted,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),
                ]),
              ),
            ),
            if (loading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator(color: Z.green)),
              )
            else if (error != null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.wifi_off_rounded,
                  title: 'Could not load history',
                  sub: error,
                ),
              )
            else if (filtered.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.route_rounded,
                  title: 'No rides recorded yet',
                  sub: 'Turn on Auto Accept from Home. Accepted and skipped rides will appear here automatically.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 140),
                sliver: SliverList.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final entry = filtered[i];
                    final meta = PlatformStyle.byId(entry.platform);
                    return Dismissible(
                      key: ValueKey(entry.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        decoration: BoxDecoration(
                          color: Z.danger.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Icon(
                          Icons.delete_outline_rounded,
                          color: Z.danger,
                        ),
                      ),
                      confirmDismiss: (_) async {
                        return await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                backgroundColor: Z.surface,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                title: const Text(
                                  'Delete record?',
                                  style: TextStyle(fontSize: 17),
                                ),
                                content: const Text(
                                  'This removes the ride from your history.',
                                  style: TextStyle(
                                    color: Z.muted,
                                    fontSize: 13,
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text(
                                      'Cancel',
                                      style: TextStyle(color: Z.muted),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: const Text(
                                      'Delete',
                                      style: TextStyle(color: Z.danger),
                                    ),
                                  ),
                                ],
                              ),
                            ) ??
                            false;
                      },
                      onDismissed: (_) => _delete(entry),
                      child: GlassCard(
                        padding: EdgeInsets.zero,
                        onTap: () => _openEntry(entry),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              PlatformBadge(meta, size: 38),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          meta.name,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        if (entry.fare != null)
                                          Text(
                                            '· ${Fmt.money(entry.fare)}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Z.text,
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      [entry.pickup, entry.dropoff]
                                          .whereType<String>()
                                          .where((e) => e.isNotEmpty)
                                          .join(' → '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Z.muted,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  ZPill(
                                    label: entry.accepted
                                        ? 'ACCEPTED'
                                        : 'SKIPPED',
                                    color: entry.accepted ? Z.green : Z.danger,
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    Fmt.date(entry.createdAt, time: true),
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
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
