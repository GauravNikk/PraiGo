import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shimmer_ui/shimmer_ui.dart';

import '../../../../core/config/app_env.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/hangout_failure.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/result.dart';
import '../../../auth/domain/entities/user_profile.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/hangout.dart';
import '../providers/hangout_providers.dart';
import '../providers/hangouts_controller.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/hangout_card.dart';
import '../widgets/hangout_card_shimmer.dart';
import '../widgets/time_window_filter_bar.dart';

class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  final _scrollCtrl = ScrollController();
  final _secretTaps = <DateTime>[];

  void _handleSecretTap() {
    if (!ref.read(isMainAdminProvider)) return;
    final now = DateTime.now();
    _secretTaps.removeWhere(
      (t) => now.difference(t) > const Duration(seconds: 2),
    );
    _secretTaps.add(now);
    if (_secretTaps.length >= 4) {
      _secretTaps.clear();
      HapticFeedback.mediumImpact();
      context.pushNamed(AppRoutes.adminDeviceLogs);
    }
  }

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (ref.read(hangoutFilterProvider) == HangoutFilter.ended) return;
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 280) {
      _loadMore();
    }
  }

  Future<void> _loadMore() async {
    final res = await ref.read(hangoutsControllerProvider.notifier).loadMore();
    if (!mounted) return;
    if (res case Failure(:final failure)) {
      _toast(context, failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final filteredAsync = ref.watch(filteredHangoutsProvider);
    final all =
        ref.watch(hangoutsControllerProvider).valueOrNull ?? const <Hangout>[];
    final filter = ref.watch(hangoutFilterProvider);
    final userId = ref.watch(currentUserIdProvider);
    final pendingIds = ref.watch(pendingActionIdsProvider);
    final hasMore = ref.watch(hasMoreHangoutsProvider);
    final isLoadingMore = ref.watch(isLoadingMoreHangoutsProvider);
    final now = ref.watch(clockProvider)();
    final profile = ref.watch(authControllerProvider).valueOrNull;

    final joinedCount = all
        .where((h) => !h.isEndedAt(now) && h.isJoinedBy(userId))
        .length;
    final serverActiveCount = ref.watch(activeHangoutCountProvider).valueOrNull;
    final activeCount =
        serverActiveCount ?? all.where((h) => !h.isEndedAt(now)).length;

    return Scaffold(
      backgroundColor: c.bgCanvas,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.pushNamed(AppRoutes.createHangout),
        backgroundColor: c.textPrimary,
        foregroundColor: c.bgCanvas,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        icon: const Icon(Icons.add_rounded, size: 20),
        label: Text(
          'Start hangout',
          style: AppTypography.label(c, fontSize: 14)
              .copyWith(color: c.bgCanvas),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppConstants.maxContentWidth,
            ),
            child: RefreshIndicator(
              color: c.accentPrimary,
              backgroundColor: c.bgSurface,
              onRefresh: () =>
                  ref.read(hangoutsControllerProvider.notifier).refresh(),
              child: CustomScrollView(
                controller: _scrollCtrl,
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  _buildFeedSliverAppBar(
                    c,
                    profile: profile,
                    filter: filter,
                    activeCount: activeCount,
                    joinedCount: joinedCount,
                  ),
                  filteredAsync.when(
                    loading: () => SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                      sliver: SliverToBoxAdapter(
                        child: AutoShimmerScope(
                          isLoading: true,
                          direction: AutoShimmerDirection.diagonal,
                          baseColor: c.bgSurfaceAlt,
                          highlightColor: c.bgSurface,
                          child: const Column(
                            children: [
                              HangoutCardShimmer(),
                              SizedBox(height: 12),
                              HangoutCardShimmer(),
                              SizedBox(height: 12),
                              HangoutCardShimmer(),
                            ],
                          ),
                        ),
                      ),
                    ),
                    error: (err, _) => SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyStateView(
                        icon: Icons.wifi_off_rounded,
                        title: 'Could not load hangouts',
                        subtitle: err is HangoutFailure
                            ? err.message
                            : 'Check your connection and try again.',
                        actionLabel: 'Retry',
                        onAction: () => ref
                            .read(hangoutsControllerProvider.notifier)
                            .refresh(),
                      ),
                    ),
                    data: (hangouts) {
                      if (hangouts.isEmpty) {
                        return SliverFillRemaining(
                          hasScrollBody: false,
                          child: _emptyState(context, ref, filter),
                        );
                      }

                      return SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 104),
                        sliver: SliverList.separated(
                          itemCount: hangouts.length + 1,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, i) {
                            if (i == hangouts.length) {
                              if (filter == HangoutFilter.ended) {
                                return const SizedBox.shrink();
                              }
                              return _buildFooter(
                                c,
                                hasMore: hasMore,
                                isLoadingMore: isLoadingMore,
                                loadedCount: all.length,
                              );
                            }
                            final h = hangouts[i];
                            return HangoutCard(
                              hangout: h,
                              currentUserId: userId,
                              now: now,
                              isPending: pendingIds.contains(h.id),
                              onTap: () => context.pushNamed(
                                AppRoutes.hangoutDetail,
                                pathParameters: {'id': h.id},
                              ),
                              onJoin: () => _join(context, ref, h.id),
                              onLeave: () => _leave(context, ref, h, userId),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  SliverAppBar _buildFeedSliverAppBar(
    AppColors c, {
    required UserProfile? profile,
    required HangoutFilter filter,
    required int activeCount,
    required int joinedCount,
  }) {
    const toolbarHeight = 56.0;
    const bottomHeight = 65.0;
    const expandedHeight = 200.0;
    const minHeight = toolbarHeight + bottomHeight;

    return SliverAppBar(
      pinned: true,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      backgroundColor: c.bgCanvas,
      surfaceTintColor: Colors.transparent,
      toolbarHeight: toolbarHeight,
      expandedHeight: expandedHeight,
      titleSpacing: 16,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: c.accentVolt,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              AppConstants.appName,
              style: AppTypography.mono(
                c.accentVoltInk,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _handleSecretTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  AppEnv.hasValidSupabaseConfig
                      ? 'Live campus feed'
                      : 'Local demo mode',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.mono(c.textSecondary, fontSize: 11),
                ),
              ),
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'My plans & history',
          onPressed: () => context.pushNamed(AppRoutes.history),
          icon: Icon(Icons.history_rounded, color: c.textPrimary),
        ),
        if (profile != null)
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: _ProfileButton(
                profile: profile,
                colors: c,
                onTap: () => context.pushNamed(AppRoutes.profile),
              ),
            ),
          )
        else
          const SizedBox(width: 8),
      ],
      flexibleSpace: LayoutBuilder(
        builder: (context, constraints) {
          final currentH = constraints.biggest.height;
          final collapseT =
              ((expandedHeight - currentH) / (expandedHeight - minHeight))
                  .clamp(0.0, 1.0);
          final titleOpacity = (1.0 - collapseT * 1.65).clamp(0.0, 1.0);

          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                left: 16,
                right: 16,
                bottom: bottomHeight + 8,
                child: Opacity(
                  opacity: titleOpacity,
                  child: IgnorePointer(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Happening now',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.display(c, fontSize: 30),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Spontaneous hangouts in the next few hours.',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.body(c),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (collapseT > 0.85)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Divider(height: 1, color: c.borderSubtle),
                ),
            ],
          );
        },
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(bottomHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 11),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TimeWindowFilterBar(
              selected: filter,
              totalCount: activeCount,
              joinedCount: joinedCount,
              onSelected: (f) =>
                  ref.read(hangoutFilterProvider.notifier).select(f),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(
    AppColors c, {
    required bool hasMore,
    required bool isLoadingMore,
    required int loadedCount,
  }) {
    if (isLoadingMore) {
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: AutoShimmerScope(
          isLoading: true,
          direction: AutoShimmerDirection.diagonal,
          baseColor: c.bgSurfaceAlt,
          highlightColor: c.bgSurface,
          child: const HangoutCardShimmer(),
        ),
      );
    }
    if (hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: TextButton(
            onPressed: _loadMore,
            child: Text(
              'Load more hangouts',
              style: AppTypography.label(c, fontSize: 13.5)
                  .copyWith(color: c.accentPrimary),
            ),
          ),
        ),
      );
    }
    if (loadedCount >= AppConstants.feedPageSize) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Center(
          child: Text(
            "You're all caught up",
            style: AppTypography.mono(c.textSecondary, fontSize: 11.5),
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _emptyState(
    BuildContext context,
    WidgetRef ref,
    HangoutFilter filter,
  ) => switch (filter) {
    HangoutFilter.joined => EmptyStateView(
      icon: Icons.event_available_outlined,
      title: "You haven't joined any hangouts yet.",
      subtitle: 'Tap Join on any upcoming hangout to lock in your spot.',
      actionLabel: 'View all',
      onAction: () =>
          ref.read(hangoutFilterProvider.notifier).select(HangoutFilter.all),
    ),
    HangoutFilter.nextHour => EmptyStateView(
      icon: Icons.schedule_rounded,
      title: 'Quiet in the next hour.',
      subtitle: 'Check all upcoming hangouts or kick off something quick.',
      actionLabel: 'View all',
      onAction: () =>
          ref.read(hangoutFilterProvider.notifier).select(HangoutFilter.all),
    ),
    HangoutFilter.ended => EmptyStateView(
      icon: Icons.history_rounded,
      title: 'No ended hangouts yet.',
      subtitle: 'Past hangouts and their recaps will appear here.',
      actionLabel: 'View live feed',
      onAction: () =>
          ref.read(hangoutFilterProvider.notifier).select(HangoutFilter.all),
    ),
    HangoutFilter.all => EmptyStateView(
      icon: Icons.local_cafe_outlined,
      title: 'No hangouts in the next few hours.',
      subtitle: 'Start a chai run, pickup game, or study sprint?',
      actionLabel: 'Start a hangout',
      onAction: () => context.pushNamed(AppRoutes.createHangout),
    ),
  };

  Future<void> _join(BuildContext context, WidgetRef ref, String id) async {
    final res = await ref.read(hangoutsControllerProvider.notifier).join(id);
    if (!context.mounted) return;
    if (res case Failure(:final failure)) {
      _toast(context, failure.message);
    }
  }

  Future<void> _leave(
    BuildContext context,
    WidgetRef ref,
    Hangout h,
    String userId,
  ) async {
    if (h.isHostedBy(userId) && !await confirmHostLeave(context)) return;
    if (!context.mounted) return;

    final res = await ref.read(hangoutsControllerProvider.notifier).leave(h.id);
    if (!context.mounted) return;
    if (res case Failure(:final failure)) {
      _toast(context, failure.message);
    }
  }

  void _toast(BuildContext context, String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }
}

Future<bool> confirmHostLeave(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Leave your hangout?'),
      content: const Text(
        "You're the host — leaving opens up your spot to others.",
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Stay'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Leave'),
        ),
      ],
    ),
  );
  return result ?? false;
}

class _ProfileButton extends StatelessWidget {
  const _ProfileButton({
    required this.profile,
    required this.colors,
    required this.onTap,
  });

  final UserProfile profile;
  final AppColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final initial = profile.name.isNotEmpty
        ? profile.name[0].toUpperCase()
        : '?';

    return Semantics(
      button: true,
      label: 'Open profile',
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: colors.borderSubtle),
          ),
          child: CircleAvatar(
            radius: 17,
            backgroundColor: colors.bgSurfaceAlt,
            backgroundImage:
                profile.avatarUrl != null && profile.avatarUrl!.isNotEmpty
                ? NetworkImage(profile.avatarUrl!)
                : null,
            child: profile.avatarUrl == null || profile.avatarUrl!.isEmpty
                ? Text(
                    initial,
                    style: AppTypography.label(colors, fontSize: 13),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
