import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shimmer_ui/shimmer_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/campus_presets.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../hangouts/presentation/providers/hangout_providers.dart';

class UserProfileScreen extends ConsumerWidget {
  const UserProfileScreen({super.key, required this.userId});
  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final profileAsync = ref.watch(userProfileByIdProvider(userId));
    final stats = ref.watch(userHangoutStatsProvider(userId)).valueOrNull;

    return Scaffold(
      backgroundColor: c.bgCanvas,
      appBar: AppBar(
        title: Text(
          'Profile',
          style: AppTypography.cardTitle(c, fontSize: 18),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppConstants.maxContentWidth,
            ),
            child: profileAsync.when(
              loading: () => AutoShimmerItem(
                isLoading: true,
                direction: AutoShimmerDirection.diagonal,
                baseColor: c.bgSurfaceAlt,
                highlightColor: c.bgSurface,
                child: _buildBody(
                  c,
                  name: 'Student Member',
                  masked: 'st***@test.in',
                  avatarUrl: null,
                  hosted: '3',
                  joined: '8',
                ),
              ),
              error: (_, _) => Center(
                child: Text(
                  'Could not load profile.',
                  style: AppTypography.body(c),
                ),
              ),
              data: (profile) {
                final fallbackName = CampusPresets.displayNameFor(
                  userId,
                  fallback: 'Campus member',
                );
                final name = profile?.name ?? fallbackName;
                final avatarUrl = profile?.avatarUrl;
                final masked = profile != null && profile.email.isNotEmpty
                    ? maskEmail(profile.email)
                    : 'Hidden for privacy';

                return _buildBody(
                  c,
                  name: name,
                  masked: masked,
                  avatarUrl: avatarUrl,
                  hosted: stats?.hosted.toString() ?? '—',
                  joined: stats?.joined.toString() ?? '—',
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    AppColors c, {
    required String name,
    required String masked,
    required String? avatarUrl,
    required String hosted,
    required String joined,
  }) {
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      children: [
        Center(
          child: CircleAvatar(
            radius: 56,
            backgroundColor: c.bgSurfaceAlt,
            backgroundImage: avatarUrl != null && avatarUrl.isNotEmpty
                ? NetworkImage(avatarUrl)
                : null,
            child: avatarUrl == null || avatarUrl.isEmpty
                ? Text(
                    initial,
                    style: AppTypography.display(c, fontSize: 36),
                  )
                : null,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          name,
          textAlign: TextAlign.center,
          style: AppTypography.display(c, fontSize: 26),
        ),
        const SizedBox(height: 8),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: c.bgSurfaceAlt,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 13,
                  color: c.textSecondary,
                ),
                const SizedBox(width: 6),
                Text(
                  masked,
                  style: AppTypography.mono(c.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: _MemberStat(
                c: c,
                label: 'HOSTED',
                value: hosted,
                tint: c.accentPrimary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MemberStat(
                c: c,
                label: 'JOINED',
                value: joined,
                tint: c.statusOpen,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: c.bgSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.borderSubtle),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: c.accentVolt,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.verified_user_rounded,
                  size: 18,
                  color: c.accentVoltInk,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Campus member',
                      style: AppTypography.label(c, fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Contact details are masked to protect student privacy.',
                      style: AppTypography.body(c, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MemberStat extends StatelessWidget {
  const _MemberStat({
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
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
      decoration: BoxDecoration(
        color: c.bgSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.borderSubtle),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: AppTypography.display(c, fontSize: 26).copyWith(color: tint),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: AppTypography.mono(c.textSecondary, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}
