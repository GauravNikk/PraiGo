import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _obscure = true;
  bool _loading = false;
  String? _emailErr;
  String? _passwordErr;
  String? _formErr;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    final eErr = AuthRules.validateEmail(_emailCtrl.text).failureOrNull?.message;
    final pErr =
        AuthRules.validatePassword(_passwordCtrl.text).failureOrNull?.message;

    setState(() {
      _emailErr = eErr;
      _passwordErr = pErr;
      _formErr = null;
    });
    if (eErr != null || pErr != null) return;

    setState(() => _loading = true);
    final res = await ref
        .read(authControllerProvider.notifier)
        .signIn(email: _emailCtrl.text, password: _passwordCtrl.text);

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
              height: 190,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    AppMedia.loginBanner,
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
                        stops: const [0.0, 0.4, 1.0],
                        colors: [
                          Colors.black.withValues(alpha: 0.30),
                          c.bgCanvas.withValues(alpha: 0.12),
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
                        'Welcome back',
                        style: AppTypography.display(c, fontSize: 30),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Log in to join or host campus hangouts.',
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
                      const SizedBox(height: 22),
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
                        autofillHints: const [AutofillHints.password],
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
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => showDialog<void>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Reset password'),
                              content: const Text(
                                "Password reset isn't available in this build yet. "
                                'For seeded @test.in accounts, use password 1234 — '
                                'or ask the main admin to reset your access.',
                              ),
                              actions: [
                                FilledButton(
                                  onPressed: () => Navigator.of(ctx).pop(),
                                  child: const Text('Got it'),
                                ),
                              ],
                            ),
                          ),
                          child: Text(
                            'Forgot password?',
                            style: AppTypography.label(c, fontSize: 13)
                                .copyWith(color: c.accentPrimary),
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
                                  'Log in',
                                  style: AppTypography.label(c, fontSize: 15.5)
                                      .copyWith(color: Colors.white),
                                ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Center(
                        child: TextButton(
                          onPressed: () => context.goNamed(AppRoutes.register),
                          child: Text(
                            "Don't have an account? Register",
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
