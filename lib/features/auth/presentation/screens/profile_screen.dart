import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/result.dart';
import '../../../hangouts/presentation/providers/hangout_providers.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/rules/auth_rules.dart';
import '../providers/auth_providers.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _nameCtrl = TextEditingController();
  final _picker = ImagePicker();

  Uint8List? _newPhotoBytes;
  String _newPhotoExt = 'jpg';
  bool _initialized = false;
  bool _saving = false;
  String? _nameErr;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 720,
      maxHeight: 720,
      imageQuality: 82,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final parts = file.name.split('.');
    if (!mounted) return;
    setState(() {
      _newPhotoBytes = bytes;
      _newPhotoExt = parts.length > 1 ? parts.last : 'jpg';
    });
  }

  Future<void> _save(UserProfile profile) async {
    if (_saving) return;
    final err = AuthRules.validateName(_nameCtrl.text).failureOrNull?.message;
    setState(() => _nameErr = err);
    if (err != null) return;

    setState(() => _saving = true);
    final res = await ref
        .read(authControllerProvider.notifier)
        .updateProfile(
          name: _nameCtrl.text,
          avatar: _newPhotoBytes != null
              ? AvatarUpload(bytes: _newPhotoBytes!, extension: _newPhotoExt)
              : null,
        );

    if (!mounted) return;
    setState(() => _saving = false);

    switch (res) {
      case Success<UserProfile, AuthFailure>():
        setState(() => _newPhotoBytes = null);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('Profile updated')));
      case Failure<UserProfile, AuthFailure>(:final failure):
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You can log back in anytime with your email.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await ref.read(authControllerProvider.notifier).signOut();
    if (!mounted) return;
    context.goNamed(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final profile = ref.watch(authControllerProvider).valueOrNull;

    if (profile == null) {
      return Scaffold(
        backgroundColor: c.bgCanvas,
        appBar: AppBar(title: const Text('My profile')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Not signed in',
                  style: AppTypography.cardTitle(c, fontSize: 18),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => context.goNamed(AppRoutes.login),
                  child: const Text('Log in'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!_initialized) {
      _nameCtrl.text = profile.name;
      _initialized = true;
    }

    final stats = ref.watch(userHangoutStatsProvider(profile.id)).valueOrNull;
    final initial = profile.name.isNotEmpty ? profile.name[0].toUpperCase() : '?';
    final hasRemoteAvatar =
        profile.avatarUrl != null && profile.avatarUrl!.isNotEmpty;

    return Scaffold(
      backgroundColor: c.bgCanvas,
      appBar: AppBar(
        title: Text(
          'My profile',
          style: AppTypography.cardTitle(c, fontSize: 18),
        ),
        actions: [
          IconButton(
            onPressed: _logout,
            tooltip: 'Log out',
            icon: Icon(Icons.logout_rounded, color: c.textPrimary),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppConstants.maxContentWidth,
            ),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                // Avatar picker
                Center(
                  child: GestureDetector(
                    onTap: _pickPhoto,
                    child: Stack(
                      children: [
                        CircleAvatar(
                          radius: 52,
                          backgroundColor: c.bgSurfaceAlt,
                          backgroundImage: _newPhotoBytes != null
                              ? MemoryImage(_newPhotoBytes!) as ImageProvider
                              : (hasRemoteAvatar
                                    ? NetworkImage(profile.avatarUrl!)
                                    : null),
                          child: _newPhotoBytes == null && !hasRemoteAvatar
                              ? Text(
                                  initial,
                                  style: AppTypography.display(c, fontSize: 34),
                                )
                              : null,
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: c.accentVolt,
                              shape: BoxShape.circle,
                              border: Border.all(color: c.bgCanvas, width: 2.5),
                            ),
                            child: Icon(
                              Icons.camera_alt_rounded,
                              size: 17,
                              color: c.accentVoltInk,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: _pickPhoto,
                    child: Text(
                      'Change photo',
                      style: AppTypography.label(c, fontSize: 13)
                          .copyWith(color: c.accentPrimary),
                    ),
                  ),
                ),
                const SizedBox(height: 6),

                // Stats row
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        c: c,
                        label: 'HOSTED',
                        value: stats?.hosted.toString() ?? '—',
                        tint: c.accentPrimary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        c: c,
                        label: 'JOINED',
                        value: stats?.joined.toString() ?? '—',
                        tint: c.statusOpen,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),

                Text('Full name', style: AppTypography.label(c, fontSize: 14)),
                const SizedBox(height: 8),
                TextField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) {
                    if (_nameErr != null) setState(() => _nameErr = null);
                  },
                  decoration: InputDecoration(
                    hintText: 'Your name',
                    errorText: _nameErr,
                  ),
                ),
                const SizedBox(height: 16),

                Text('Email', style: AppTypography.label(c, fontSize: 14)),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 15,
                  ),
                  decoration: BoxDecoration(
                    color: c.bgSurfaceAlt,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          profile.email,
                          style: AppTypography.body(c, fontSize: 14.5)
                              .copyWith(color: c.textPrimary),
                        ),
                      ),
                      Text(
                        'Verified',
                        style: AppTypography.mono(c.statusOpen, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 26),

                SizedBox(
                  height: 54,
                  child: FilledButton(
                    onPressed: _saving ? null : () => _save(profile),
                    style: FilledButton.styleFrom(
                      backgroundColor: c.accentPrimary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            'Save changes',
                            style: AppTypography.label(c, fontSize: 15.5)
                                .copyWith(color: Colors.white),
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: () => context.pushNamed(AppRoutes.history),
                    icon: const Icon(Icons.history_rounded, size: 18),
                    label: const Text('My plans & history'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.textPrimary,
                      side: BorderSide(color: c.borderSubtle),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: _logout,
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text('Log out'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.textPrimary,
                      side: BorderSide(color: c.borderSubtle),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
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
