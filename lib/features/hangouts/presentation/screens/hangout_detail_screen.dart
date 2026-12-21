import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final feedAsync = ref.watch(hangoutsControllerProvider);
    final hangout = ref.watch(hangoutByIdProvider(widget.hangoutId));
    final userId = ref.watch(currentUserIdProvider);
    final pendingIds = ref.watch(pendingActionIdsProvider);
    final now = ref.watch(clockProvider)();

    if (feedAsync.isLoading && hangout == null) {
      return Scaffold(
        backgroundColor: c.bgCanvas,
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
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

    final idsKey = ([...hangout.attendeeIds]..sort()).join(',');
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
    final isFull = hangout.isFull;
    final isPending = pendingIds.contains(hangout.id);
    final disabled = (!isJoined && isFull) || isPending;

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
                    colors: c,
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 118),
                    sliver: SliverList.list(
                      children: [
                        // Quick info cards: Place + Time
                        Row(
                          children: [
                            Expanded(
                              child: _InfoTile(
                                c: c,
                                icon: Icons.place_rounded,
                                tint: c.accentPrimary,
                                label: 'WHERE',
                                value: hangout.place,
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

                        // Attendees list with real avatars, masked emails & profile tap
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

          // Sticky bottom CTA bar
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
                  colors: [
                    c.bgCanvas.withValues(alpha: 0.0),
                    c.bgCanvas,
                  ],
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
                      child: FilledButton(
                        onPressed: disabled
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
                                isJoined
                                    ? 'Leave hangout'
                                    : isFull
                                    ? 'Hangout is full'
                                    : 'Join hangout',
                                style: AppTypography.label(c, fontSize: 15.5)
                                    .copyWith(
                                      color: disabled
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
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }
}

class _HeroSliverAppBar extends StatelessWidget {
  const _HeroSliverAppBar({
    required this.hangout,
    required this.category,
    required this.now,
    required this.isJoined,
    required this.colors,
  });

  final Hangout hangout;
  final HangoutCategoryPreset category;
  final DateTime now;
  final bool isJoined;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top;
    const expandedHeight = 300.0;
    final minHeight = kToolbarHeight + topPad;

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
                onTap: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.goNamed(AppRoutes.feed);
                  }
                },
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
              // Full-bleed hero image
              Image.network(
                category.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  color: category.tint.withValues(alpha: 0.18),
                  alignment: Alignment.center,
                  child: Icon(category.icon, size: 72, color: category.tint),
                ),
              ),

              // Smooth bottom gradient fade into canvas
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

              // Solid app bar wash when collapsed
              ColoredBox(
                color: colors.bgCanvas.withValues(alpha: collapseT),
              ),

              // Expanded hero metadata + title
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
                                color: colors.accentPrimary,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                TimeFormatter.relativeBadge(
                                  hangout.startTime,
                                  now,
                                ),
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
                                  "You're in",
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

              // Collapsed pinned title bar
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

              // Subtle bottom divider when collapsed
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
  });

  final AppColors c;
  final IconData icon;
  final Color tint;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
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
        ],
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
    required this.onTap,
  });

  final AppColors c;
  final String attendeeId;
  final UserProfile? profile;
  final bool isHost;
  final bool isMe;
  final String hostNameFallback;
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
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: c.textSecondary,
          ),
        ],
      ),
    );
  }

  static bool _looksLikeUuid(String s) => RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  ).hasMatch(s.trim());
}
