import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/config/app_env.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/app_media.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/result.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/rules/auth_rules.dart';
import '../providers/auth_providers.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _picker = ImagePicker();

  Uint8List? _photoBytes;
  String _photoExt = 'jpg';
  bool _obscure = true;
  bool _loading = false;

  String? _nameErr;
  String? _emailErr;
  String? _passwordErr;
  String? _formErr;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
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
    final ext = parts.length > 1 ? parts.last : 'jpg';

    if (!mounted) return;
    setState(() {
      _photoBytes = bytes;
      _photoExt = ext;
    });
  }

  Future<void> _submit() async {
    if (_loading) return;
    final nErr = AuthRules.validateName(_nameCtrl.text).failureOrNull?.message;
    final eErr = AuthRules.validateEmail(_emailCtrl.text).failureOrNull?.message;
    final pErr =
        AuthRules.validatePassword(_passwordCtrl.text).failureOrNull?.message;

    setState(() {
      _nameErr = nErr;
      _emailErr = eErr;
      _passwordErr = pErr;
      _formErr = null;
    });
    if (nErr != null || eErr != null || pErr != null) return;

    setState(() => _loading = true);
    final res = await ref
        .read(authControllerProvider.notifier)
        .register(
          name: _nameCtrl.text,
          email: _emailCtrl.text,
          password: _passwordCtrl.text,
          avatar: _photoBytes != null
              ? AvatarUpload(bytes: _photoBytes!, extension: _photoExt)
              : null,
        );

    if (!mounted) return;
    setState(() => _loading = false);

    switch (res) {
      case Success<UserProfile, AuthFailure>():
        context.goNamed(AppRoutes.feed);
      case Failure<UserProfile, AuthFailure>(:final failure):
        setState(() => _formErr = failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Scaffold(
      backgroundColor: c.bgCanvas,
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          children: [
            SizedBox(
              height: 156,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    AppMedia.onboardingCampus,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => Container(
                      color: c.accentPrimary.withValues(alpha: 0.14),
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.35, 1.0],
                        colors: [
                          Colors.black.withValues(alpha: 0.30),
                          c.bgCanvas.withValues(alpha: 0.15),
                          c.bgCanvas,
                        ],
                      ),
                    ),
                  ),
                  SafeArea(
                    bottom: false,
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 5,
                          ),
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
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppConstants.maxContentWidth,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Create your account',
                        style: AppTypography.display(c, fontSize: 28),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Add a photo and name so classmates recognize you.',
                        style: AppTypography.body(c),
                      ),
                      if (!AppEnv.hasValidSupabaseConfig) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: c.statusLow.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: c.statusLow.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            'Supabase keys missing. Launch with '
                            '--dart-define-from-file=dart_defines.local.json',
                            style: AppTypography.body(c, fontSize: 12.5)
                                .copyWith(color: c.textPrimary),
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      Center(
                        child: GestureDetector(
                          onTap: _pickPhoto,
                          child: Stack(
                            children: [
                              Container(
                                width: 92,
                                height: 92,
                                decoration: BoxDecoration(
                                  color: c.bgSurface,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: c.borderSubtle,
                                    width: 1.5,
                                  ),
                                  image: _photoBytes != null
                                      ? DecorationImage(
                                          image: MemoryImage(_photoBytes!),
                                          fit: BoxFit.cover,
                                        )
                                      : null,
                                ),
                                child: _photoBytes == null
                                    ? Icon(
                                        Icons.person_outline_rounded,
                                        size: 38,
                                        color: c.textSecondary,
                                      )
                                    : null,
                              ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: c.accentVolt,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: c.bgCanvas,
                                      width: 2,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.camera_alt_outlined,
                                    size: 15,
                                    color: c.accentVoltInk,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Center(
                        child: TextButton(
                          onPressed: _pickPhoto,
                          child: Text(
                            _photoBytes == null
                                ? 'Add profile photo'
                                : 'Change profile photo',
                            style: AppTypography.label(c, fontSize: 13)
                                .copyWith(color: c.accentPrimary),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Full name',
                        style: AppTypography.label(c, fontSize: 14),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _nameCtrl,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.words,
                        autofillHints: const [AutofillHints.name],
                        onChanged: (_) {
                          if (_nameErr != null) {
                            setState(() => _nameErr = null);
                          }
                        },
                        decoration: InputDecoration(
                          hintText: 'e.g., Ananya Sharma',
                          errorText: _nameErr,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text('Email', style: AppTypography.label(c, fontSize: 14)),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        onChanged: (_) {
                          if (_emailErr != null) {
                            setState(() => _emailErr = null);
                          }
                        },
                        decoration: InputDecoration(
                          hintText: 'you@college.edu',
                          errorText: _emailErr,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Password',
                        style: AppTypography.label(c, fontSize: 14),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _passwordCtrl,
                        obscureText: _obscure,
                        maxLength: AuthRules.maxPasswordLength,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.newPassword],
                        onSubmitted: (_) => _submit(),
                        onChanged: (_) {
                          if (_passwordErr != null) {
                            setState(() => _passwordErr = null);
                          }
                        },
                        decoration: InputDecoration(
                          hintText: '4–8 characters',
                          counterText: '',
                          errorText: _passwordErr,
                          suffixIcon: IconButton(
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                            tooltip: _obscure
                                ? 'Show password'
                                : 'Hide password',
                            icon: Icon(
                              _obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                      ),
                      if (_formErr != null) ...[
                        const SizedBox(height: 14),
                        Text(
                          _formErr!,
                          style: AppTypography.body(c, fontSize: 13)
                              .copyWith(color: c.statusError),
                        ),
                      ],
                      const SizedBox(height: 24),
                      SizedBox(
                        height: 54,
                        child: FilledButton(
                          onPressed: _loading ? null : _submit,
                          style: FilledButton.styleFrom(
                            backgroundColor: c.accentPrimary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          child: _loading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  'Create account',
                                  style: AppTypography.label(c, fontSize: 15.5)
                                      .copyWith(color: Colors.white),
                                ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Center(
                        child: TextButton(
                          onPressed: () => context.goNamed(AppRoutes.login),
                          child: Text(
                            'Already have an account? Log in',
                            style: AppTypography.label(c, fontSize: 13.5)
                                .copyWith(color: c.textPrimary),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
