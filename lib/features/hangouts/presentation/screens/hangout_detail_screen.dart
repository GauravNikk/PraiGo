import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shimmer_ui/shimmer_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/campus_presets.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/result.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../../auth/domain/entities/user_profile.dart';
import '../../domain/entities/hangout.dart';
import '../providers/hangout_providers.dart';
import '../providers/hangouts_controller.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/spot_progress_pill.dart';
import 'feed_screen.dart';

class HangoutDetailScreen extends ConsumerStatefulWidget {
  const HangoutDetailScreen({super.key, required this.hangoutId});
  final String hangoutId;

  @override
  ConsumerState<HangoutDetailScreen> createState() =>
      _HangoutDetailScreenState();
}

class _HangoutDetailScreenState extends ConsumerState<HangoutDetailScreen> {
  final _searchCtrl = TextEditingController();
  bool _showSearch = false;
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openMaps(Hangout h) async {
    final query = h.latitude != null && h.longitude != null
        ? '${h.latitude},${h.longitude}'
        : h.place;
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': query,
    });
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      _toast(context, 'Could not open maps on this device.');
    }
  }

  Future<void> _confirmEndHangout(Hangout h) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('End this hangout?'),
        content: const Text(
          'Nobody will be able to join or leave after it ends. Everyone will see the hangout recap.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('End hangout'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final res = await ref
        .read(hangoutsControllerProvider.notifier)
        .endHangout(h.id);
    if (!mounted) return;
    if (res case Failure(:final failure)) {
      _toast(context, failure.message);
    } else {
      await HapticFeedback.mediumImpact();
      if (mounted) _toast(context, 'Hangout ended. Recap is ready!');
    }
  }

  Future<void> _confirmDeleteHangout(Hangout h) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this hangout?'),
        content: const Text(
          'This permanently deletes the event and removes all attendees.',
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
    if (confirmed != true || !mounted) return;

    final res = await ref
        .read(hangoutsControllerProvider.notifier)
        .deleteHangout(h.id);
    if (!mounted) return;
    if (res case Failure(:final failure)) {
      _toast(context, failure.message);
    } else {
      await HapticFeedback.mediumImpact();
      if (!mounted) return;
      _toast(context, 'Hangout deleted');
      context.goNamed(AppRoutes.feed);
    }
  }

  void _runItAgain(Hangout h) {
    context.pushNamed(AppRoutes.createHangout, extra: h);
  }

  void _toast(BuildContext context, String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final feedAsync = ref.watch(hangoutsControllerProvider);
    final hangout = ref.watch(hangoutByIdProvider(widget.hangoutId));
    final userId = ref.watch(currentUserIdProvider);
    final isMainAdmin = ref.watch(isMainAdminProvider);
    final pendingIds = ref.watch(pendingActionIdsProvider);
    final now = ref.watch(clockProvider)();

    if (feedAsync.isLoading && hangout == null) {
      return Scaffold(
        backgroundColor: c.bgCanvas,
        body: AutoShimmerItem(
          isLoading: true,
          direction: AutoShimmerDirection.diagonal,
          baseColor: c.bgSurfaceAlt,
          highlightColor: c.bgSurface,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                height: 240,
                decoration: BoxDecoration(
                  color: c.bgSurfaceAlt,
                  borderRadius: BorderRadius.circular(22),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _InfoTile(
                      c: c,
                      icon: Icons.place_rounded,
                      tint: c.accentPrimary,
                      label: 'WHERE',
                      value: 'Nescafe Campus',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _InfoTile(
                      c: c,
                      icon: Icons.schedule_rounded,
                      tint: c.statusOpen,
                      label: 'WHEN',
                      value: 'Today, 5:30 PM',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              for (var i = 0; i < 3; i++)
                const ListTile(
                  leading: CircleAvatar(radius: 20),
                  title: Text('Campus Student Name'),
                  subtitle: Text('st***@test.in'),
                ),
            ],
          ),
        ),
      );
    }

    if (hangout == null) {
      return Scaffold(
        backgroundColor: c.bgCanvas,
        appBar: AppBar(),
        body: EmptyStateView(
          icon: Icons.search_off_rounded,
          title: "This hangout isn't available anymore.",
          subtitle: 'It may have ended or been removed.',
          actionLabel: 'Back to feed',
          onAction: () => context.goNamed(AppRoutes.feed),
        ),
      );
    }

    final allIds = {
      ...hangout.attendeeIds,
      ...hangout.pendingRequestIds,
    }.toList()
      ..sort();
    final idsKey = allIds.join(',');
    final profilesMap =
        ref.watch(attendeeProfilesProvider(idsKey)).valueOrNull ?? const {};

    final cleanQuery = _query.trim().toLowerCase();
    final filteredAttendees = cleanQuery.isEmpty
        ? hangout.attendeeIds
        : hangout.attendeeIds
              .where((id) {
                final name =
                    profilesMap[id]?.name ??
                    CampusPresets.displayNameFor(
                      id,
                      fallback: id == hangout.hostId
                          ? hangout.hostName
                          : 'Campus member',
                    );
                return name.toLowerCase().contains(cleanQuery);
              })
              .toList(growable: false);

    final category = CampusPresets.categoryFor(hangout.category);
    final isJoined = hangout.isJoinedBy(userId);
    final isHost = hangout.isHostedBy(userId);
    final canManage = hangout.canManage(userId, isMainAdmin: isMainAdmin);
    final isFull = hangout.isFull;
    final isEnded = hangout.isEndedAt(now);
    final isLateClosed = hangout.isLateWindowClosedAt(now);
    final isPending = pendingIds.contains(hangout.id);

    return Scaffold(
      backgroundColor: c.bgCanvas,
      body: Stack(
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppConstants.maxContentWidth,
              ),
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  _HeroSliverAppBar(
                    hangout: hangout,
                    category: category,
                    now: now,
                    isJoined: isJoined,
                    isEnded: isEnded,
                    isLateClosed: isLateClosed,
                    colors: c,
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 126),
                    sliver: SliverList.list(
                      children: [
                        // Distinct ended views for Host / Joined / Late viewer
                        if (isEnded) ...[
                          _EndedRecapBanner(
                            c: c,
                            hangout: hangout,
                            isHostOrAdmin: canManage,
                            isJoined: isJoined,
                            onRunAgain: () => _runItAgain(hangout),
                            onBrowseLive: () => context.goNamed(AppRoutes.feed),
                          ),
                          const SizedBox(height: 14),
                        ] else if (isLateClosed) ...[
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: c.statusLow.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: c.statusLow.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.timer_off_rounded,
                                  color: c.statusLow,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'The 5-minute join/leave window has closed. '
                                    'This plan ends automatically at '
                                    '${TimeFormatter.shortTime(hangout.endTime)}.',
                                    style: AppTypography.body(c, fontSize: 12.5)
                                        .copyWith(color: c.textPrimary),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Admin controls banner (Host or Main Admin)
                        if (canManage) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: c.bgSurface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: c.borderSubtle),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: c.accentVolt,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.shield_rounded,
                                    size: 16,
                                    color: c.accentVoltInk,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isMainAdmin && !isHost
                                            ? 'Main Admin'
                                            : 'Host Admin',
                                        style: AppTypography.label(
                                          c,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      Text(
                                        isEnded
                                            ? 'Delete event anytime'
                                            : 'Manage members, end, or delete',
                                        style: AppTypography.body(
                                          c,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (!isEnded)
                                  TextButton(
                                    onPressed: isPending
                                        ? null
                                        : () => _confirmEndHangout(hangout),
                                    style: TextButton.styleFrom(
                                      foregroundColor: c.statusLow,
                                    ),
                                    child: const Text('End'),
                                  ),
                                IconButton(
                                  tooltip: 'Delete event',
                                  onPressed: isPending
                                      ? null
                                      : () => _confirmDeleteHangout(hangout),
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    color: c.statusError,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Quick info cards: Place (+ Maps) + Time
                        Row(
                          children: [
                            Expanded(
                              child: _InfoTile(
                                c: c,
                                icon: Icons.place_rounded,
                                tint: c.accentPrimary,
                                label: 'WHERE',
                                value: hangout.place,
                                actionLabel: 'Open map',
                                onAction: () => _openMaps(hangout),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _InfoTile(
                                c: c,
                                icon: Icons.schedule_rounded,
                                tint: category.tint,
                                label: 'WHEN',
                                value: TimeFormatter.exactLabel(
                                  hangout.startTime,
                                  now,
                                ),
                                actionLabel:
                                    'Ends ${TimeFormatter.shortTime(hangout.endTime)}',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Capacity progress strip
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: c.bgSurface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: c.borderSubtle),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: SpotProgressPill(
                                  joinedCount: hangout.joinedCount,
                                  maxPeople: hangout.maxPeople,
                                  isJoinedByMe: isJoined,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: c.bgSurfaceAlt,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${hangout.joinedCount} / ${hangout.maxPeople}',
                                  style: AppTypography.mono(
                                    c.textPrimary,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Pending requests queue (Host / Main Admin only)
                        if (canManage &&
                            !isEnded &&
                            hangout.pendingRequestIds.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          Text(
                            'Join requests (${hangout.pendingRequestIds.length})',
                            style: AppTypography.cardTitle(c, fontSize: 16),
                          ),
                          const SizedBox(height: 8),
                          Material(
                            color: c.bgSurface,
                            clipBehavior: Clip.antiAlias,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                              side: BorderSide(color: c.borderSubtle),
                            ),
                            child: Column(
                              children: [
                                for (final reqId
                                    in hangout.pendingRequestIds) ...[
                                  ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor: c.bgSurfaceAlt,
                                      backgroundImage:
                                          profilesMap[reqId]?.avatarUrl !=
                                                  null &&
                                              profilesMap[reqId]!
                                                  .avatarUrl!
                                                  .isNotEmpty
                                          ? NetworkImage(
                                              profilesMap[reqId]!.avatarUrl!,
                                            )
                                          : null,
                                      child:
                                          profilesMap[reqId]?.avatarUrl ==
                                                  null ||
                                              profilesMap[reqId]!
                                                  .avatarUrl!
                                                  .isEmpty
                                          ? Text(
                                              CampusPresets.displayNameFor(
                                                reqId,
                                              )[0].toUpperCase(),
                                            )
                                          : null,
                                    ),
                                    title: Text(
                                      profilesMap[reqId]?.name ??
                                          CampusPresets.displayNameFor(reqId),
                                      style: AppTypography.label(
                                        c,
                                        fontSize: 14,
                                      ),
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          tooltip: 'Decline',
                                          onPressed: () => ref
                                              .read(
                                                hangoutsControllerProvider
                                                    .notifier,
                                              )
                                              .rejectRequest(hangout.id, reqId),
                                          icon: Icon(
                                            Icons.close_rounded,
                                            color: c.statusError,
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Accept',
                                          onPressed: () async {
                                            final res = await ref
                                                .read(
                                                  hangoutsControllerProvider
                                                      .notifier,
                                                )
                                                .acceptRequest(
                                                  hangout.id,
                                                  reqId,
                                                );
                                            if (!context.mounted) return;
                                            if (res case Failure(
                                              :final failure,
                                            )) {
                                              _toast(context, failure.message);
                                            }
                                          },
                                          icon: Icon(
                                            Icons.check_circle_rounded,
                                            color: c.statusOpen,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],

                        // Activities / sub-plans inside the hangout
                        if (hangout.plans.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          Text(
                            'Plans & activities',
                            style: AppTypography.cardTitle(c, fontSize: 17),
                          ),
                          const SizedBox(height: 8),
                          Material(
                            color: c.bgSurface,
                            clipBehavior: Clip.antiAlias,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                              side: BorderSide(color: c.borderSubtle),
                            ),
                            child: Column(
                              children: [
                                for (var i = 0; i < hangout.plans.length; i++) ...[
                                  _PlanActivityTile(
                                    c: c,
                                    plan: hangout.plans[i],
                                    isJoinedActivity: hangout.plans[i]
                                        .isJoinedBy(userId),
                                    isPending: pendingIds.contains(
                                      HangoutsController.planPendingKey(
                                        hangout.id,
                                        hangout.plans[i].id,
                                      ),
                                    ),
                                    canToggle: isJoined && !isEnded,
                                    onToggle: () async {
                                      await HapticFeedback.selectionClick();
                                      final res = await ref
                                          .read(
                                            hangoutsControllerProvider.notifier,
                                          )
                                          .togglePlanItem(
                                            hangout.id,
                                            hangout.plans[i].id,
                                          );
                                      if (!context.mounted) return;
                                      if (res case Failure(:final failure)) {
                                        _toast(context, failure.message);
                                      }
                                    },
                                  ),
                                  if (i != hangout.plans.length - 1)
                                    Divider(
                                      height: 1,
                                      indent: 62,
                                      color: c.borderSubtle,
                                    ),
                                ],
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 22),

                        // Section header + search toggle
                        Row(
                          children: [
                            Text(
                              "Who's going",
                              style: AppTypography.cardTitle(c, fontSize: 17),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: c.accentVolt,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${hangout.joinedCount}',
                                style: AppTypography.mono(
                                  c.accentVoltInk,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: _showSearch
                                  ? 'Close search'
                                  : 'Search attendees by name',
                              onPressed: () {
                                setState(() {
                                  _showSearch = !_showSearch;
                                  if (!_showSearch) {
                                    _searchCtrl.clear();
                                    _query = '';
                                  }
                                });
                              },
                              icon: Icon(
                                _showSearch
                                    ? Icons.close_rounded
                                    : Icons.search_rounded,
                                color: c.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        if (_showSearch) ...[
                          const SizedBox(height: 6),
                          TextField(
                            controller: _searchCtrl,
                            autofocus: true,
                            onChanged: (v) => setState(() => _query = v),
                            decoration: InputDecoration(
                              hintText: 'Search members by name...',
                              prefixIcon: Icon(
                                Icons.search_rounded,
                                size: 20,
                                color: c.textSecondary,
                              ),
                              suffixIcon: _query.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(
                                        Icons.clear_rounded,
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        setState(() => _query = '');
                                      },
                                    )
                                  : null,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),

                        Material(
                          color: c.bgSurface,
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(color: c.borderSubtle),
                          ),
                          child: filteredAttendees.isEmpty
                              ? Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Text(
                                    'No members match "$_query"',
                                    textAlign: TextAlign.center,
                                    style: AppTypography.body(c, fontSize: 13.5),
                                  ),
                                )
                              : Column(
                                  children: [
                                    for (
                                      var i = 0;
                                      i < filteredAttendees.length;
                                      i++
                                    ) ...[
                                      _AttendeeTile(
                                        c: c,
                                        attendeeId: filteredAttendees[i],
                                        profile:
                                            profilesMap[filteredAttendees[i]],
                                        isHost:
                                            filteredAttendees[i] ==
                                            hangout.hostId,
                                        isMe: filteredAttendees[i] == userId,
                                        hostNameFallback: hangout.hostName,
                                        canRemove:
                                            canManage &&
                                            !isEnded &&
                                            filteredAttendees[i] !=
                                                hangout.hostId,
                                        onRemove: () async {
                                          final res = await ref
                                              .read(
                                                hangoutsControllerProvider
                                                    .notifier,
                                              )
                                              .removeAttendee(
                                                hangout.id,
                                                filteredAttendees[i],
                                              );
                                          if (!context.mounted) return;
                                          if (res case Failure(
                                            :final failure,
                                          )) {
                                            _toast(context, failure.message);
                                          }
                                        },
                                        onTap: () {
                                          if (filteredAttendees[i] == userId) {
                                            context.pushNamed(
                                              AppRoutes.profile,
                                            );
                                          } else {
                                            context.pushNamed(
                                              AppRoutes.userProfile,
                                              pathParameters: {
                                                'id': filteredAttendees[i],
                                              },
                                            );
                                          }
                                        },
                                      ),
                                      if (i != filteredAttendees.length - 1)
                                        Divider(
                                          height: 1,
                                          indent: 68,
                                          color: c.borderSubtle,
                                        ),
                                    ],
                                  ],
                                ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Sticky bottom CTA bar (swaps cleanly when ended or late window closed)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.35],
                  colors: [c.bgCanvas.withValues(alpha: 0.0), c.bgCanvas],
                ),
              ),
              child: SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppConstants.maxContentWidth,
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: isEnded
                          ? FilledButton.icon(
                              onPressed: () => _runItAgain(hangout),
                              icon: const Icon(Icons.replay_rounded, size: 19),
                              label: Text(
                                canManage
                                    ? 'Run it again'
                                    : isJoined
                                    ? 'Plan the next one'
                                    : 'Start a similar hangout',
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: c.accentPrimary,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            )
                          : FilledButton(
                              onPressed:
                                  (isLateClosed ||
                                      (!isJoined && isFull) ||
                                      isPending)
                                  ? null
                                  : () => _onPrimary(
                                      context,
                                      ref,
                                      hangout,
                                      userId,
                                      isJoined,
                                    ),
                              style: FilledButton.styleFrom(
                                backgroundColor: isJoined
                                    ? c.bgSurface
                                    : c.accentPrimary,
                                foregroundColor: isJoined
                                    ? c.textPrimary
                                    : Colors.white,
                                disabledBackgroundColor: c.bgSurfaceAlt,
                                disabledForegroundColor: c.statusFull,
                                side: isJoined
                                    ? BorderSide(color: c.borderSubtle)
                                    : BorderSide.none,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              child: isPending
                                  ? SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: isJoined
                                            ? c.textPrimary
                                            : Colors.white,
                                      ),
                                    )
                                  : Text(
                                      isLateClosed
                                          ? 'Join/leave window closed'
                                          : isJoined
                                          ? 'Leave hangout'
                                          : isFull
                                          ? 'Hangout is full'
                                          : 'Join hangout',
                                      style:
                                          AppTypography.label(
                                            c,
                                            fontSize: 15.5,
                                          ).copyWith(
                                            color:
                                                (isLateClosed ||
                                                    (!isJoined && isFull))
                                                ? c.statusFull
                                                : isJoined
                                                ? c.textPrimary
                                                : Colors.white,
                                          ),
                                    ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _onPrimary(
    BuildContext context,
    WidgetRef ref,
    Hangout h,
    String userId,
    bool isJoined,
  ) async {
    await HapticFeedback.lightImpact();
    if (!context.mounted) return;
    if (isJoined && h.isHostedBy(userId) && !await confirmHostLeave(context)) {
      return;
    }
    if (!context.mounted) return;

    final ctrl = ref.read(hangoutsControllerProvider.notifier);
    final res = isJoined ? await ctrl.leave(h.id) : await ctrl.join(h.id);
    if (!context.mounted) return;
    if (res case Failure(:final failure)) {
      _toast(context, failure.message);
    }
  }
}

class _EndedRecapBanner extends StatelessWidget {
  const _EndedRecapBanner({
    required this.c,
    required this.hangout,
    required this.isHostOrAdmin,
    required this.isJoined,
    required this.onRunAgain,
    required this.onBrowseLive,
  });

  final AppColors c;
  final Hangout hangout;
  final bool isHostOrAdmin;
  final bool isJoined;
  final VoidCallback onRunAgain;
  final VoidCallback onBrowseLive;

  @override
  Widget build(BuildContext context) {
    final (badge, headline, subtitle, tint) = isHostOrAdmin
        ? (
            'HOST RECAP',
            'Hangout wrapped!',
            '${hangout.joinedCount} people showed up for ${hangout.plans.length} plan item(s). Ready to run it back?',
            c.accentVolt,
          )
        : isJoined
        ? (
            'MEMORY RECAP · +1 STREAK',
            'Thanks for coming!',
            'You hung out with ${hangout.joinedCount - 1} other classmate(s) at ${hangout.place}. Plan the next one in 1 tap.',
            c.accentVolt,
          )
        : (
            'ENDED',
            'This hangout has ended',
            'Joining and leaving are closed. Start a similar plan or check what is live right now.',
            c.bgSurfaceAlt,
          );

    final badgeInk = tint == c.accentVolt ? c.accentVoltInk : c.textSecondary;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.bgSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: (isHostOrAdmin || isJoined)
              ? c.accentPrimary.withValues(alpha: 0.45)
              : c.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              badge,
              style: AppTypography.mono(
                badgeInk,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(headline, style: AppTypography.cardTitle(c, fontSize: 19)),
          const SizedBox(height: 4),
          Text(subtitle, style: AppTypography.body(c, fontSize: 13.5)),
          if (!isHostOrAdmin && !isJoined) ...[
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: onBrowseLive,
              icon: const Icon(Icons.explore_outlined, size: 17),
              label: const Text('Browse live hangouts'),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                foregroundColor: c.accentPrimary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlanActivityTile extends StatelessWidget {
  const _PlanActivityTile({
    required this.c,
    required this.plan,
    required this.isJoinedActivity,
    required this.isPending,
    required this.canToggle,
    required this.onToggle,
  });

  final AppColors c;
  final HangoutPlanItem plan;
  final bool isJoinedActivity;
  final bool isPending;
  final bool canToggle;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final pillInk = isJoinedActivity ? c.accentVoltInk : c.textPrimary;
    return ListTile(
      onTap: canToggle && !isPending ? onToggle : null,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: isJoinedActivity
              ? c.accentVolt
              : c.accentPrimary.withValues(alpha: 0.12),
          shape: BoxShape.circle,
        ),
        child: Icon(
          CampusPresets.planIcon(plan.type),
          size: 18,
          color: isJoinedActivity ? c.accentVoltInk : c.accentPrimary,
        ),
      ),
      title: Text(plan.title, style: AppTypography.label(c, fontSize: 14)),
      subtitle: Text(
        '${plan.participantIds.length} participating · ${plan.feeLabel}',
        style: AppTypography.mono(
          plan.isPaid ? c.statusLow : c.textSecondary,
          fontSize: 11,
        ),
      ),
      trailing: canToggle
          ? Container(
              constraints: const BoxConstraints(minWidth: 54, minHeight: 28),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: isJoinedActivity ? c.accentVolt : c.bgSurfaceAlt,
                borderRadius: BorderRadius.circular(999),
              ),
              child: isPending
                  ? Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: pillInk,
                        ),
                      ),
                    )
                  : Text(
                      isJoinedActivity ? "I'm in" : 'Join',
                      textAlign: TextAlign.center,
                      style: AppTypography.label(c, fontSize: 12)
                          .copyWith(color: pillInk),
                    ),
            )
          : null,
    );
  }
}

class _HeroSliverAppBar extends StatelessWidget {
  const _HeroSliverAppBar({
    required this.hangout,
    required this.category,
    required this.now,
    required this.isJoined,
    required this.isEnded,
    required this.isLateClosed,
    required this.colors,
  });

  final Hangout hangout;
  final HangoutCategoryPreset category;
  final DateTime now;
  final bool isJoined;
  final bool isEnded;
  final bool isLateClosed;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top;
    const expandedHeight = 300.0;
    final minHeight = kToolbarHeight + topPad;
    final statusLabel = isEnded
        ? 'Ended'
        : isLateClosed
        ? 'Window closed'
        : TimeFormatter.relativeBadge(hangout.startTime, now);

    return SliverAppBar(
      pinned: true,
      stretch: true,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: colors.bgCanvas,
      surfaceTintColor: Colors.transparent,
      expandedHeight: expandedHeight,
      leadingWidth: 64,
      leading: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: Center(
          child: ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: InkWell(
                onTap: () => context.canPop()
                    ? context.pop()
                    : context.goNamed(AppRoutes.feed),
                customBorder: const CircleBorder(),
                child: Container(
                  width: 40,
                  height: 40,
                  color: Colors.black.withValues(alpha: 0.32),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.arrow_back_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      flexibleSpace: LayoutBuilder(
        builder: (context, constraints) {
          final currentH = constraints.biggest.height;
          final collapseT =
              ((expandedHeight + topPad - currentH) /
                      (expandedHeight + topPad - minHeight))
                  .clamp(0.0, 1.0);
          final titleOpacity = ((collapseT - 0.58) / 0.35).clamp(0.0, 1.0);
          final heroContentOpacity = (1.0 - collapseT * 1.55).clamp(0.0, 1.0);

          return Stack(
            fit: StackFit.expand,
            children: [
              Image.network(
                category.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  color: category.tint.withValues(alpha: 0.18),
                  alignment: Alignment.center,
                  child: Icon(category.icon, size: 72, color: category.tint),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.32, 0.72, 1.0],
                    colors: [
                      Colors.black.withValues(alpha: 0.42),
                      Colors.transparent,
                      colors.bgCanvas.withValues(alpha: 0.65),
                      colors.bgCanvas,
                    ],
                  ),
                ),
              ),
              ColoredBox(color: colors.bgCanvas.withValues(alpha: collapseT)),
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Opacity(
                  opacity: heroContentOpacity,
                  child: IgnorePointer(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            Container(
                              padding: const EdgeInsets.fromLTRB(5, 4, 11, 4),
                              decoration: BoxDecoration(
                                color: colors.bgSurface.withValues(alpha: 0.92),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      color: category.tint,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      category.icon,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    category.label,
                                    style: AppTypography.label(
                                      colors,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isEnded || isLateClosed
                                    ? colors.statusFull
                                    : colors.accentPrimary,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                statusLabel,
                                style: AppTypography.mono(
                                  Colors.white,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: hangout.isPaid
                                    ? colors.statusLow
                                    : colors.statusOpen,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                hangout.isPaid
                                    ? '${hangout.feeLabel} entry'
                                    : 'Free',
                                style: AppTypography.mono(
                                  Colors.white,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                            if (isJoined)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.accentVolt,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  isEnded ? 'Attended' : "You're in",
                                  style: AppTypography.label(
                                    colors,
                                    fontSize: 11.5,
                                  ).copyWith(color: colors.accentVoltInk),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          hangout.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.display(colors, fontSize: 27)
                              .copyWith(height: 1.12),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 64,
                right: 16,
                top: topPad,
                height: kToolbarHeight,
                child: Opacity(
                  opacity: titleOpacity,
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: category.tint.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          category.icon,
                          size: 15,
                          color: category.tint,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          hangout.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.cardTitle(colors, fontSize: 16),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (collapseT > 0.92)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Divider(height: 1, color: colors.borderSubtle),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.c,
    required this.icon,
    required this.tint,
    required this.label,
    required this.value,
    this.actionLabel,
    this.onAction,
  });

  final AppColors c;
  final IconData icon;
  final Color tint;
  final String label;
  final String value;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onAction,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.bgSurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 14, color: tint),
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: AppTypography.mono(c.textSecondary, fontSize: 10),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.label(c, fontSize: 14),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onAction != null) ...[
                    Icon(
                      Icons.directions_rounded,
                      size: 13,
                      color: c.accentPrimary,
                    ),
                    const SizedBox(width: 3),
                  ],
                  Flexible(
                    child: Text(
                      actionLabel!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.mono(
                        onAction != null ? c.accentPrimary : c.textSecondary,
                        fontSize: 10.5,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AttendeeTile extends StatelessWidget {
  const _AttendeeTile({
    required this.c,
    required this.attendeeId,
    required this.profile,
    required this.isHost,
    required this.isMe,
    required this.hostNameFallback,
    required this.canRemove,
    required this.onRemove,
    required this.onTap,
  });

  final AppColors c;
  final String attendeeId;
  final UserProfile? profile;
  final bool isHost;
  final bool isMe;
  final String hostNameFallback;
  final bool canRemove;
  final VoidCallback onRemove;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name =
        profile?.name ??
        CampusPresets.displayNameFor(
          attendeeId,
          fallback: isHost ? hostNameFallback : 'Campus member',
        );
    final displayName = _looksLikeUuid(name) ? 'Campus member' : name;
    final initial = displayName.isNotEmpty
        ? displayName[0].toUpperCase()
        : '?';
    final avatarUrl = profile?.avatarUrl;
    final subtitle = profile != null && profile!.email.isNotEmpty
        ? maskEmail(profile!.email)
        : (isHost ? 'Hosting this hangout' : 'Joined');

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: CircleAvatar(
        radius: 21,
        backgroundColor: isMe ? c.accentVolt : c.bgSurfaceAlt,
        backgroundImage: avatarUrl != null && avatarUrl.isNotEmpty
            ? NetworkImage(avatarUrl)
            : null,
        child: avatarUrl == null || avatarUrl.isEmpty
            ? Text(
                initial,
                style: AppTypography.label(c, fontSize: 14)
                    .copyWith(color: isMe ? c.accentVoltInk : c.textPrimary),
              )
            : null,
      ),
      title: Text(
        isMe ? '$displayName (You)' : displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.label(c, fontSize: 14.5),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.body(c, fontSize: 12),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isHost)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: c.accentVolt,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Host',
                style: AppTypography.mono(
                  c.accentVoltInk,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          if (canRemove)
            IconButton(
              tooltip: 'Remove member',
              onPressed: onRemove,
              icon: Icon(
                Icons.person_remove_outlined,
                size: 19,
                color: c.statusError,
              ),
            ),
          Icon(Icons.chevron_right_rounded, size: 18, color: c.textSecondary),
        ],
      ),
    );
  }

  static bool _looksLikeUuid(String s) => RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  ).hasMatch(s.trim());
}
