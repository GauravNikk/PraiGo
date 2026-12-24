import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shimmer_ui/shimmer_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/campus_presets.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/result.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../domain/entities/hangout.dart';
import '../providers/hangout_providers.dart';
import '../providers/hangouts_controller.dart';
import '../widgets/empty_state_view.dart';

enum _HistoryTab { all, hosted, joined }

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  _HistoryTab _tab = _HistoryTab.all;

  Future<void> _confirmDelete(Hangout h) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete hangout?'),
        content: Text(
          'Permanently delete "${h.title}" and remove all attendees? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.colors.statusError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final res = await ref
        .read(hangoutsControllerProvider.notifier)
        .deleteHangout(h.id);
    if (!mounted) return;
    if (res case Failure(:final failure)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failure.message)));
    } else {
      ref.invalidate(userHistoryProvider);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Hangout deleted')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final historyAsync = ref.watch(userHistoryProvider);
    final userId = ref.watch(currentUserIdProvider);
    final isMainAdmin = ref.watch(isMainAdminProvider);
    final now = ref.watch(clockProvider)();

    return Scaffold(
      backgroundColor: c.bgCanvas,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isMainAdmin ? 'All Campus Plans' : 'My Plans & History',
              style: AppTypography.cardTitle(c, fontSize: 18),
            ),
            Text(
              isMainAdmin
                  ? 'Main Admin view — manage all events'
                  : 'Events you hosted or participated in',
              style: AppTypography.body(c, fontSize: 11.5),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppConstants.maxContentWidth,
            ),
            child: historyAsync.when(
              loading: () => AutoShimmerScope(
                isLoading: true,
                direction: AutoShimmerDirection.diagonal,
                baseColor: c.bgSurfaceAlt,
                highlightColor: c.bgSurface,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    AutoShimmerItem(
                      child: Row(
                        children: [
                          Expanded(
                            child: _MiniStat(
                              c: c,
                              label: 'HOSTED',
                              value: '12',
                              tint: c.accentPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _MiniStat(
                              c: c,
                              label: 'JOINED',
                              value: '24',
                              tint: c.statusOpen,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _MiniStat(
                              c: c,
                              label: 'ENDED',
                              value: '8',
                              tint: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (var i = 0; i < 4; i++)
                      AutoShimmerItem(
                        child: _HistoryCard(
                          c: c,
                          hangout: Hangout(
                            id: 'sk_$i',
                            title: 'Chai & gossip break at Nescafe',
                            place: 'Nescafe',
                            startTime: now,
                            maxPeople: 4,
                            hostId: 'sk',
                            hostName: 'Host',
                            attendeeIds: const ['sk'],
                          ),
                          now: now,
                          isHost: true,
                          isMainAdmin: false,
                          onOpen: () {},
                          onRunAgain: () {},
                        ),
                      ),
                  ],
                ),
              ),
              error: (_, _) => EmptyStateView(
                icon: Icons.error_outline_rounded,
                title: 'Could not load plans',
                subtitle: 'Pull down or tap retry.',
                actionLabel: 'Retry',
                onAction: () => ref.invalidate(userHistoryProvider),
              ),
              data: (all) {
                final filtered = switch (_tab) {
                  _HistoryTab.all => all,
                  _HistoryTab.hosted =>
                    all.where((h) => h.isHostedBy(userId)).toList(),
                  _HistoryTab.joined =>
                    all
                        .where(
                          (h) => !h.isHostedBy(userId) && h.isJoinedBy(userId),
                        )
                        .toList(),
                };

                final hostedCount = all.where((h) => h.isHostedBy(userId)).length;
                final joinedCount = all.where((h) => h.isJoinedBy(userId)).length;
                final endedCount = all.where((h) => h.isEndedAt(now)).length;

                return RefreshIndicator(
                  color: c.accentPrimary,
                  onRefresh: () async {
                    ref.invalidate(userHistoryProvider);
                    await ref.read(userHistoryProvider.future);
                  },
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    children: [
                      // Role-aware summary strip
                      Row(
                        children: [
                          Expanded(
                            child: _MiniStat(
                              c: c,
                              label: isMainAdmin ? 'TOTAL' : 'HOSTED',
                              value: isMainAdmin
                                  ? '${all.length}'
                                  : '$hostedCount',
                              tint: c.accentPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _MiniStat(
                              c: c,
                              label: isMainAdmin ? 'ACTIVE' : 'JOINED',
                              value: isMainAdmin
                                  ? '${all.length - endedCount}'
                                  : '$joinedCount',
                              tint: c.statusOpen,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _MiniStat(
                              c: c,
                              label: 'ENDED',
                              value: '$endedCount',
                              tint: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Filter pills
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final tab in _HistoryTab.values)
                            ChoiceChip(
                              selected: _tab == tab,
                              onSelected: (_) => setState(() => _tab = tab),
                              label: Text(switch (tab) {
                                _HistoryTab.all =>
                                  isMainAdmin ? 'All Campus' : 'All',
                                _HistoryTab.hosted => 'Hosted',
                                _HistoryTab.joined => 'Participated',
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      if (filtered.isEmpty)
                        EmptyStateView(
                          icon: Icons.history_rounded,
                          title: 'No plans here yet',
                          subtitle: 'Start or join a hangout to build your history.',
                          actionLabel: 'Start hangout',
                          onAction: () =>
                              context.pushNamed(AppRoutes.createHangout),
                        )
                      else
                        for (final h in filtered)
                          _HistoryCard(
                            c: c,
                            hangout: h,
                            now: now,
                            isHost: h.isHostedBy(userId),
                            isMainAdmin: isMainAdmin,
                            onOpen: () => context.pushNamed(
                              AppRoutes.hangoutDetail,
                              pathParameters: {'id': h.id},
                            ),
                            onRunAgain: () => context.pushNamed(
                              AppRoutes.createHangout,
                              extra: h,
                            ),
                            onDelete:
                                h.canManage(userId, isMainAdmin: isMainAdmin)
                                ? () => _confirmDelete(h)
                                : null,
                          ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.c,
    required this.label,
    required this.value,
    required this.tint,
  });

  final AppColors c;
  final String label;
  final String value;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: c.bgSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.borderSubtle),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: AppTypography.display(c, fontSize: 22).copyWith(color: tint),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTypography.mono(c.textSecondary, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.c,
    required this.hangout,
    required this.now,
    required this.isHost,
    required this.isMainAdmin,
    required this.onOpen,
    required this.onRunAgain,
    this.onDelete,
  });

  final AppColors c;
  final Hangout hangout;
  final DateTime now;
  final bool isHost;
  final bool isMainAdmin;
  final VoidCallback onOpen;
  final VoidCallback onRunAgain;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final cat = CampusPresets.categoryFor(hangout.category);
    final isEnded = hangout.isEndedAt(now);
    final roleLabel = isHost
        ? 'Host'
        : isMainAdmin
        ? 'Admin view'
        : 'Participated';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: c.bgSurface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: c.borderSubtle),
        ),
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: cat.tint.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(cat.icon, size: 16, color: cat.tint),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isEnded
                            ? c.bgSurfaceAlt
                            : c.statusOpen.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        isEnded ? 'Ended' : 'Live / Upcoming',
                        style: AppTypography.mono(
                          isEnded ? c.textSecondary : c.statusOpen,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isHost ? c.accentVolt : c.bgSurfaceAlt,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        roleLabel,
                        style: AppTypography.mono(
                          isHost ? c.accentVoltInk : c.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: hangout.isPaid
                            ? c.statusLow.withValues(alpha: 0.14)
                            : c.statusOpen.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        hangout.feeLabel,
                        style: AppTypography.mono(
                          hangout.isPaid ? c.statusLow : c.statusOpen,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (onDelete != null)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Delete plan',
                        onPressed: onDelete,
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 19,
                          color: c.statusError,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  hangout.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.cardTitle(c, fontSize: 15.5),
                ),
                const SizedBox(height: 4),
                Text(
                  '${hangout.place} · ${TimeFormatter.exactLabel(hangout.startTime, now)} · '
                  '${hangout.joinedCount}/${hangout.maxPeople} joined',
                  style: AppTypography.body(c, fontSize: 12.5),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: onRunAgain,
                      icon: const Icon(Icons.replay_rounded, size: 16),
                      label: const Text('Run again'),
                      style: TextButton.styleFrom(
                        foregroundColor: c.accentPrimary,
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      isEnded ? 'View recap →' : 'Open →',
                      style: AppTypography.mono(c.textSecondary, fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
