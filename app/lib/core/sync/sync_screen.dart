import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/auth_controller.dart';
import '../l10n/gen/app_localizations.dart';
import '../money/money.dart';
import '../network/api_error.dart';
import '../storage/local_db.dart';
import '../ui/components.dart';
import 'offline.dart';

/// UI 32: shown above the tabs while offline or while operations wait to be sent.
class SyncBanner extends ConsumerWidget {
  const SyncBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final online = ref.watch(connectivityProvider);
    final s = ref.watch(outboxSyncProvider);
    if (s.rejected > 0) {
      return InkWell(
        onTap: () => context.push('/settings/sync'),
        child: StatusNotice(
          kind: NoticeKind.danger,
          message: l.rejectedOps(s.rejected),
        ),
      );
    }
    if (online && s.pending == 0) return const SizedBox.shrink();
    return InkWell(
      onTap: () => context.push('/settings/sync'),
      child: online
          ? StatusNotice(
              kind: NoticeKind.info,
              message: l.pendingOps(s.pending),
            )
          : OfflineBanner(
              pending: s.pending == 0 ? null : l.pendingOps(s.pending),
            ),
    );
  }
}

/// UI 31: what is waiting, what was refused, and a manual retry.
class SyncScreen extends ConsumerWidget {
  const SyncScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(outboxSyncProvider);
    final store = ref.watch(offlineStoreProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.syncTitle)),
      body: store == null
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: StatusNotice(
                kind: NoticeKind.info,
                message: l.webOnlineOnly,
              ),
            )
          : FutureBuilder<List<OutboxData>>(
              // Rebuilt whenever the counters change.
              key: ValueKey('${s.pending}/${s.rejected}/${s.running}'),
              future: store.pending(),
              builder: (context, snap) {
                final ops = snap.data ?? const <OutboxData>[];
                final rejected = ops.where((o) => o.state == 'rejected');
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (s.pending == 0 && s.rejected == 0)
                      StatusNotice(kind: NoticeKind.info, message: l.allSynced)
                    else ...[
                      if (s.pending > 0) Text(l.pendingOps(s.pending)),
                      if (s.rejected > 0) ...[
                        const SizedBox(height: 8),
                        StatusNotice(
                          kind: NoticeKind.danger,
                          message: l.rejectedHelp,
                        ),
                      ],
                    ],
                    for (final o in rejected)
                      Card(
                        child: ListTile(
                          title: Text(
                            o.kind == 'customer'
                                ? (o.name ?? '')
                                : '${o.kind == 'credit' ? l.entryCredit : l.entryPayment} '
                                      '${Money.ofMillimes(o.amount!).format()} ${l.currency}',
                          ),
                          subtitle: Text(
                            '${l.rejectedTag} • ${ApiError(o.errorCode ?? 'UNKNOWN').message(l)}',
                          ),
                          trailing: Wrap(
                            children: [
                              TextButton(
                                onPressed: () => ref
                                    .read(outboxSyncProvider.notifier)
                                    .recreate(o.opId),
                                child: Text(l.recreateOp),
                              ),
                              TextButton(
                                onPressed: () => ref
                                    .read(outboxSyncProvider.notifier)
                                    .dismiss(o.opId),
                                child: Text(l.removeRejected),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    if (s.pending > 0)
                      FilledButton.icon(
                        icon: const Icon(Icons.sync),
                        label: Text(l.syncNow),
                        onPressed: s.running
                            ? null
                            : () =>
                                  ref.read(outboxSyncProvider.notifier).flush(),
                      ),
                  ],
                );
              },
            ),
    );
  }
}

/// Sends the outbox at start-up, when the network comes back and every 30 s while work waits.
class SyncRunner extends ConsumerStatefulWidget {
  const SyncRunner({super.key, required this.child});
  final Widget child;

  static const every = Duration(seconds: 30);

  @override
  ConsumerState<SyncRunner> createState() => _SyncRunnerState();
}

class _SyncRunnerState extends ConsumerState<SyncRunner> {
  Timer? _timer;

  void _flush() {
    if (ref.read(authProvider) is SignedIn &&
        ref.read(outboxSyncProvider).pending > 0) {
      ref.read(outboxSyncProvider.notifier).flush();
    }
  }

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(SyncRunner.every, (_) => _flush());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authProvider, (_, next) {
      if (next is SignedIn) _flush();
    });
    ref.listen(connectivityProvider, (was, now) {
      if (now && was == false) _flush();
    });
    return widget.child;
  }
}
